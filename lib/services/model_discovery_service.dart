import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../core/constants.dart';
import '../models/ai_provider_preset.dart';
import '../models/api_key_account.dart';
import 'ai_exceptions.dart';

enum ModelCategory { textOut, image, video, audio, embedding, other }

enum ModelStatus { available, unavailable, notTested }

/// Detailed outcome of a lightweight 1-token model availability probe.
class ModelProbeResult {
  final ModelStatus status;
  final int? statusCode;
  final int latencyMs;
  final String? errorMessage;

  const ModelProbeResult({
    required this.status,
    this.statusCode,
    required this.latencyMs,
    this.errorMessage,
  });
}

enum ModelVerificationSource {
  metadata,
  runtimeVerified,
  manualTest,
  customConfigured,
  fallbackList,
}

class AvailableAiModel {
  final String name;
  final String displayName;
  final String description;
  final String providerId;
  final List<String> keyIds;
  final ModelCategory category;
  final ModelStatus status;
  final List<String> methods;
  final int? rpd;
  final int? contextLength;
  final bool isFree;
  final bool supportsVision;
  final bool supportsReasoning;
  final ModelVerificationSource verificationSource;

  const AvailableAiModel({
    required this.name,
    required this.displayName,
    required this.description,
    this.providerId = ProviderRegistry.googleId,
    this.keyIds = const [],
    required this.category,
    required this.status,
    required this.methods,
    this.rpd,
    this.contextLength,
    this.isFree = false,
    this.supportsVision = false,
    this.supportsReasoning = false,
    this.verificationSource = ModelVerificationSource.metadata,
  });

  String get uniqueKey => '$providerId::$name';

  String get providerName => ProviderRegistry.byId(providerId).displayName;

  bool get isUsableChatModel =>
      category == ModelCategory.textOut && status != ModelStatus.unavailable;

  String get categoryLabel {
    switch (category) {
      case ModelCategory.textOut:
        return 'Text-out / Chat';
      case ModelCategory.image:
        return 'Image Generation';
      case ModelCategory.video:
        return 'Video Generation';
      case ModelCategory.audio:
        return 'Audio / Live';
      case ModelCategory.embedding:
        return 'Embedding';
      case ModelCategory.other:
        return 'Other / Specialized';
    }
  }

  String get statusLabel {
    switch (status) {
      case ModelStatus.available:
        return 'Available';
      case ModelStatus.unavailable:
        return 'Unavailable';
      case ModelStatus.notTested:
        return 'Unverified';
    }
  }

  Map<String, dynamic> toJson() => {
    'name': name,
    'displayName': displayName,
    'description': description,
    'providerId': providerId,
    'keyIds': keyIds,
    'category': category.name,
    'status': status.name,
    'methods': methods,
    'rpd': rpd,
    'contextLength': contextLength,
    'isFree': isFree,
    'supportsVision': supportsVision,
    'supportsReasoning': supportsReasoning,
    'verificationSource': verificationSource.name,
  };

  factory AvailableAiModel.fromJson(Map<String, dynamic> json) {
    return AvailableAiModel(
      name: json['name'] as String,
      displayName: json['displayName'] as String? ?? json['name'] as String,
      description: json['description'] as String? ?? '',
      providerId: json['providerId'] as String? ?? ProviderRegistry.googleId,
      keyIds: (json['keyIds'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .toList(growable: false),
      category: ModelCategory.values.firstWhere(
        (e) => e.name == json['category'],
        orElse: () => ModelCategory.other,
      ),
      status: ModelStatus.values.firstWhere(
        (e) => e.name == json['status'],
        orElse: () => ModelStatus.notTested,
      ),
      methods: (json['methods'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .toList(growable: false),
      rpd: (json['rpd'] as num?)?.toInt(),
      contextLength: (json['contextLength'] as num?)?.toInt(),
      isFree: json['isFree'] as bool? ?? false,
      supportsVision: json['supportsVision'] as bool? ?? false,
      supportsReasoning: json['supportsReasoning'] as bool? ?? false,
      verificationSource: ModelVerificationSource.values.firstWhere(
        (e) => e.name == json['verificationSource'],
        orElse: () => ModelVerificationSource.metadata,
      ),
    );
  }

  AvailableAiModel copyWith({
    String? displayName,
    String? description,
    String? providerId,
    List<String>? keyIds,
    ModelCategory? category,
    ModelStatus? status,
    int? contextLength,
    bool? isFree,
    bool? supportsVision,
    bool? supportsReasoning,
    ModelVerificationSource? verificationSource,
  }) {
    return AvailableAiModel(
      name: name,
      displayName: displayName ?? this.displayName,
      description: description ?? this.description,
      providerId: providerId ?? this.providerId,
      keyIds: keyIds ?? this.keyIds,
      category: category ?? this.category,
      status: status ?? this.status,
      methods: methods,
      rpd: rpd,
      contextLength: contextLength ?? this.contextLength,
      isFree: isFree ?? this.isFree,
      supportsVision: supportsVision ?? this.supportsVision,
      supportsReasoning: supportsReasoning ?? this.supportsReasoning,
      verificationSource: verificationSource ?? this.verificationSource,
    );
  }
}

class KeyValidationResult {
  final bool ok;
  final int chatModelCount;
  final String? errorMessage;
  final AiErrorKind? errorKind;

  const KeyValidationResult({
    required this.ok,
    this.chatModelCount = 0,
    this.errorMessage,
    this.errorKind,
  });
}

/// Zero-token model discovery & metadata filtering service.
///
/// Never sends automatic completion/generateContent prompts to probe models.
/// Filtering uses free `/models` metadata + deterministic capability classifiers +
/// passive runtime health learned from real user conversations.
class ModelDiscoveryService {
  static const String _cachePrefix = 'discovered_models_cache_v3_';
  static const String _runtimeHealthPrefix = 'model_runtime_health_v1_';
  static const Duration _cacheDuration = AiConstants.modelCacheDuration;

  static const List<String> freeModels = AiConstants.freeModels;

  static const List<String> _imageKeywords = [
    'imagen',
    'dall-e',
    'gpt-image',
    'nano-banana',
    'image-gen',
    '-image',
    'flux',
    'sdxl',
    'stable-diffusion',
    'midjourney',
  ];

  static const List<String> _videoKeywords = ['veo', 'sora', 'video'];

  static const List<String> _audioKeywords = [
    'tts',
    'whisper',
    'transcribe',
    'speech',
    'audio',
    'native-audio',
    'realtime',
    'music',
  ];

  static final RegExp _liveAudioPattern = RegExp(
    r'(^|[-_/])live($|[-_/])|live-audio|live-preview',
  );

  static const List<String> _embeddingKeywords = [
    'embedding',
    'embed',
    'rerank',
    'bge-',
  ];

  static const List<String> _nonChatSpecializedKeywords = [
    'computer-use',
    'computer_use',
    'deep-research',
    'deep_research',
    'robotics',
    'moderation',
    'guard',
    'shield',
    'babbage',
    'davinci',
    'aqa',
    'bison',
    'gecko',
  ];

  final http.Client? _injectedHttpClient;
  final Map<String, Future<List<AvailableAiModel>>> _inFlight = {};
  Future<void> _healthWriteQueue = Future<void>.value();

  ModelDiscoveryService({http.Client? httpClient})
    : _injectedHttpClient = httpClient;

  String _normalizeName(String name) {
    return name.startsWith('models/') ? name.substring(7) : name;
  }

  /// Legacy single-Gemini-key entry point preserved for backwards compatibility.
  Future<List<AvailableAiModel>> getModels(
    String apiKey, {
    bool forceRefresh = false,
  }) {
    final trimmed = apiKey.trim();
    if (trimmed.isEmpty) {
      return Future.error(Exception('Vui lòng nhập Gemini API Key.'));
    }
    final tempAccount = ApiKeyAccount(
      id: 'legacy_google',
      providerId: ProviderRegistry.googleId,
      label: 'Google Gemini',
      apiKey: trimmed,
    );
    return getModelsForAccount(tempAccount, forceRefresh: forceRefresh);
  }

  /// Discovers and filters models for an entire multi-key pool using 0 tokens.
  Future<List<AvailableAiModel>> getModelsForPool(
    List<ApiKeyAccount> accounts, {
    bool forceRefresh = false,
  }) async {
    final enabled = accounts
        .where((a) => a.enabled && a.hasValidConfiguration)
        .toList(growable: false);
    if (enabled.isEmpty) return const [];

    // Deduplicate identical (provider, baseUrl, apiKey) fingerprints when fetching.
    final byFingerprint = <String, List<ApiKeyAccount>>{};
    for (final account in enabled) {
      byFingerprint.putIfAbsent(account.fingerprint, () => []).add(account);
    }

    final merged = <String, AvailableAiModel>{};
    final errors = <Object>[];

    await Future.wait(
      byFingerprint.values.map((group) async {
        final primary = group.first;
        final groupKeyIds = group.map((a) => a.id).toList(growable: false);
        try {
          final discovered = await getModelsForAccount(
            primary,
            forceRefresh: forceRefresh,
          );
          for (final model in discovered) {
            final withKeys = model.copyWith(keyIds: groupKeyIds);
            final existing = merged[withKeys.uniqueKey];
            if (existing == null) {
              merged[withKeys.uniqueKey] = withKeys;
            } else {
              final combinedKeys = {
                ...existing.keyIds,
                ...groupKeyIds,
              }.toList(growable: false);
              merged[withKeys.uniqueKey] = existing.copyWith(
                keyIds: combinedKeys,
                status: _pickBetterStatus(existing.status, withKeys.status),
                contextLength: existing.contextLength ?? withKeys.contextLength,
                isFree: existing.isFree || withKeys.isFree,
                supportsVision:
                    existing.supportsVision || withKeys.supportsVision,
                supportsReasoning:
                    existing.supportsReasoning || withKeys.supportsReasoning,
              );
            }
          }
        } catch (error) {
          errors.add(error);
        }
      }),
    );

    if (merged.isEmpty && errors.isNotEmpty) {
      throw errors.first;
    }

    final list = merged.values.toList();
    _sortModels(list);
    return list;
  }

  /// Zero-token model discovery for a single configured [ApiKeyAccount].
  Future<List<AvailableAiModel>> getModelsForAccount(
    ApiKeyAccount account, {
    bool forceRefresh = false,
  }) async {
    if (!account.hasValidConfiguration) {
      throw Exception('Thiếu thông tin xác thực hoặc URL cho ${account.label}.');
    }

    final fp = account.fingerprint;
    final forceKey = '$fp:force';
    final normalKey = '$fp:normal';
    final requestKey = forceRefresh ? forceKey : normalKey;

    final activeRequest =
        _inFlight[requestKey] ?? (!forceRefresh ? _inFlight[forceKey] : null);
    if (activeRequest != null) {
      final res = await activeRequest;
      final health = await _readRuntimeHealth(fp);
      return _applyRuntimeHealthAndCustom(res, account, health);
    }

    final future = _getModelsInternal(account, forceRefresh: forceRefresh);
    _inFlight[requestKey] = future;
    try {
      final res = await future;
      final health = await _readRuntimeHealth(fp);
      return _applyRuntimeHealthAndCustom(res, account, health);
    } finally {
      if (identical(_inFlight[requestKey], future)) {
        _inFlight.remove(requestKey);
      }
    }
  }

  /// Validates an API key using ONLY `GET /models` (consumes 0 tokens).
  Future<KeyValidationResult> validateAccountZeroToken(
    ApiKeyAccount account,
  ) async {
    try {
      final models = await getModelsForAccount(account, forceRefresh: true);
      final chatCount = models.where((m) => m.isUsableChatModel).length;
      return KeyValidationResult(ok: true, chatModelCount: chatCount);
    } catch (error) {
      final classified = AiErrorClassifier.classify(
        error,
        providerId: account.providerId,
        keyId: account.id,
      );
      return KeyValidationResult(
        ok: false,
        errorMessage: classified.message,
        errorKind: classified.kind,
      );
    }
  }

  /// Opt-in manual test for ONE single model (only invoked on explicit user tap).
  Future<ModelStatus> testSingleModel(
    ApiKeyAccount account,
    String modelName,
  ) async {
    final result = await probeModelDetailed(account, modelName);
    return result.status;
  }

  /// Sends a lightweight 1-token probe and preserves exact HTTP status codes,
  /// latency, and redacted error reasons for Model Analytics feedback.
  Future<ModelProbeResult> probeModelDetailed(
    ApiKeyAccount account,
    String modelName,
  ) async {
    final client = _injectedHttpClient ?? http.Client();
    final ownsClient = _injectedHttpClient == null;
    final sw = Stopwatch()..start();
    try {
      http.Response response;
      if (account.preset.protocol == AiProtocol.geminiNative) {
        final uri = Uri.parse(
          '${account.effectiveBaseUrl}/models/$modelName:generateContent',
        );
        response = await client
            .post(
              uri,
              headers: {
                'Content-Type': 'application/json',
                'x-goog-api-key': account.apiKey.trim(),
              },
              body: jsonEncode({
                'contents': [
                  {
                    'role': 'user',
                    'parts': [
                      {'text': 'OK'},
                    ],
                  },
                ],
                'generationConfig': {'maxOutputTokens': 1},
              }),
            )
            .timeout(AiConstants.modelTestRequestTimeout);
      } else {
        final lowerModel = modelName.toLowerCase();
        final usesCompletionTokens = RegExp(
          r'(?:^|[/_:-])(o1|o3|o4|gpt-5)(?:$|[._:/-])',
        ).hasMatch(lowerModel);
        final uri = Uri.parse('${account.effectiveBaseUrl}/chat/completions');
        response = await client
            .post(
              uri,
              headers: {
                'Content-Type': 'application/json',
                ...account.preset.buildHeaders(apiKey: account.apiKey),
              },
              body: jsonEncode({
                'model': modelName,
                'messages': [
                  {'role': 'user', 'content': 'OK'},
                ],
                if (usesCompletionTokens)
                  'max_completion_tokens': 16
                else
                  'max_tokens': 1,
              }),
            )
            .timeout(AiConstants.modelTestRequestTimeout);
      }

      sw.stop();
      final status = _statusFromProbeResponse(response.statusCode);
      await recordRuntimeStatus(account, modelName, status);
      final ok = status == ModelStatus.available;
      String? errorMessage;
      if (!ok) {
        errorMessage = _extractShortProbeError(response.statusCode, response.body);
      }
      return ModelProbeResult(
        status: status,
        statusCode: response.statusCode,
        latencyMs: sw.elapsedMilliseconds,
        errorMessage: errorMessage,
      );
    } on TimeoutException {
      sw.stop();
      return ModelProbeResult(
        status: ModelStatus.notTested,
        latencyMs: sw.elapsedMilliseconds,
        errorMessage: 'Timeout',
      );
    } catch (e) {
      sw.stop();
      final safe = AiErrorClassifier.redactSecrets(e.toString());
      final compact = safe.length > 90 ? '${safe.substring(0, 90)}...' : safe;
      return ModelProbeResult(
        status: ModelStatus.notTested,
        latencyMs: sw.elapsedMilliseconds,
        errorMessage: compact.isEmpty ? 'Network error' : compact,
      );
    } finally {
      if (ownsClient) client.close();
    }
  }

  String _extractShortProbeError(int statusCode, String body) {
    final trimmed = body.trim();
    if (trimmed.isNotEmpty) {
      try {
        final decoded = jsonDecode(trimmed);
        if (decoded is Map) {
          final err = decoded['error'];
          String? msg;
          if (err is Map && err['message'] is String) {
            msg = err['message'] as String;
          } else if (err is String) {
            msg = err;
          } else if (decoded['message'] is String) {
            msg = decoded['message'] as String;
          }
          if (msg != null && msg.trim().isNotEmpty) {
            final safe = AiErrorClassifier.redactSecrets(
              msg.replaceAll(RegExp(r'\s+'), ' ').trim(),
            );
            final shortMsg = safe.length > 72 ? '${safe.substring(0, 72)}...' : safe;
            return 'HTTP $statusCode • $shortMsg';
          }
        }
      } catch (_) {}
    }
    return switch (statusCode) {
      400 => 'HTTP 400 • Bad request',
      401 => 'HTTP 401 • Invalid API key',
      403 => 'HTTP 403 • Forbidden',
      404 => 'HTTP 404 • Not found',
      429 => 'HTTP 429 • Rate limit',
      >= 500 => 'HTTP $statusCode • Server error',
      _ => 'HTTP $statusCode',
    };
  }

  ModelStatus _statusFromProbeResponse(int statusCode) {
    if (statusCode >= 200 && statusCode < 300) return ModelStatus.available;
    if (statusCode == 400 ||
        statusCode == 401 ||
        statusCode == 403 ||
        statusCode == 404) {
      return ModelStatus.unavailable;
    }
    return ModelStatus.notTested;
  }

  /// Records passive health observed from real chat calls (no wasted probes).
  Future<void> recordRuntimeStatus(
    ApiKeyAccount account,
    String modelName,
    ModelStatus status,
  ) {
    final op = _healthWriteQueue.then((_) async {
      try {
        final prefs = await SharedPreferences.getInstance();
        final healthKey = '$_runtimeHealthPrefix${account.fingerprint}';
        final raw = prefs.getString(healthKey);
        final Map<String, dynamic> map = raw != null && raw.isNotEmpty
            ? Map<String, dynamic>.from(jsonDecode(raw) as Map)
            : <String, dynamic>{};

        final now = DateTime.now().toUtc();
        map.removeWhere((_, val) {
          if (val is! Map) return true;
          final ts = (val['updatedAt'] as num?)?.toInt();
          if (ts == null) return true;
          final age = now.difference(
            DateTime.fromMillisecondsSinceEpoch(ts, isUtc: true),
          );
          return age.isNegative || age >= _cacheDuration;
        });

        map[modelName] = {
          'status': status.name,
          'updatedAt': now.millisecondsSinceEpoch,
        };
        await prefs.setString(healthKey, jsonEncode(map));
      } catch (_) {
        // Cache write errors must never interrupt chat flow.
      }
    });
    _healthWriteQueue = op;
    return op;
  }

  Future<Map<String, ModelStatus>> _readRuntimeHealth(String fingerprint) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString('$_runtimeHealthPrefix$fingerprint');
      if (raw == null || raw.isEmpty) return const {};
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return const {};
      final now = DateTime.now().toUtc();
      final result = <String, ModelStatus>{};
      for (final entry in decoded.entries) {
        if (entry.value is! Map) continue;
        final map = entry.value as Map;
        final updatedAtMs = (map['updatedAt'] as num?)?.toInt();
        if (updatedAtMs == null) continue;
        final age = now.difference(
          DateTime.fromMillisecondsSinceEpoch(updatedAtMs, isUtc: true),
        );
        if (age.isNegative || age >= _cacheDuration) continue;
        final statusName = map['status']?.toString();
        result[entry.key.toString()] = ModelStatus.values.firstWhere(
          (s) => s.name == statusName,
          orElse: () => ModelStatus.notTested,
        );
      }
      return result;
    } catch (_) {
      return const {};
    }
  }

  Future<List<AvailableAiModel>> _getModelsInternal(
    ApiKeyAccount account, {
    required bool forceRefresh,
  }) async {
    if (!forceRefresh) {
      final cached = await _readFreshCache(account.fingerprint);
      if (cached != null) return cached;
    }

    final List<AvailableAiModel> discovered;
    if (account.preset.protocol == AiProtocol.geminiNative) {
      discovered = await _fetchGoogleModels(account);
    } else {
      discovered = await _fetchOpenAiModels(account);
    }

    _sortModels(discovered);
    final hasOnlyFallbacks = discovered.isNotEmpty &&
        discovered.every(
          (m) => m.verificationSource == ModelVerificationSource.fallbackList,
        );
    if (!hasOnlyFallbacks) {
      await _saveCache(account.fingerprint, discovered);
    }
    return discovered;
  }

  List<AvailableAiModel> _applyRuntimeHealthAndCustom(
    List<AvailableAiModel> models,
    ApiKeyAccount account,
    Map<String, ModelStatus> runtimeHealth,
  ) {
    final result = <AvailableAiModel>[];
    final seen = <String>{};

    for (final model in models) {
      final normalized = model.name.toLowerCase();
      seen.add(normalized);
      final learned = runtimeHealth[model.name];
      if (learned != null) {
        result.add(
          model.copyWith(
            keyIds: [account.id],
            status: learned,
            verificationSource: ModelVerificationSource.runtimeVerified,
          ),
        );
      } else {
        result.add(model.copyWith(keyIds: [account.id]));
      }
    }

    for (final customId in account.customModelIds) {
      final trimmed = customId.trim();
      if (trimmed.isEmpty || !seen.add(trimmed.toLowerCase())) continue;
      final learned = runtimeHealth[trimmed];
      result.add(
        AvailableAiModel(
          name: trimmed,
          displayName: trimmed,
          description: 'Custom configured model',
          providerId: account.providerId,
          keyIds: [account.id],
          category: ModelCategory.textOut,
          status: learned ?? ModelStatus.available,
          methods: const ['chat.completions'],
          supportsVision: _inferVisionSupport(trimmed),
          supportsReasoning: _inferReasoningSupport(trimmed),
          verificationSource: ModelVerificationSource.customConfigured,
        ),
      );
    }

    _sortModels(result);
    return result;
  }

  Future<List<AvailableAiModel>> _fetchGoogleModels(
    ApiKeyAccount account,
  ) async {
    final client = _injectedHttpClient ?? http.Client();
    final ownsClient = _injectedHttpClient == null;
    final baseUrl = account.effectiveBaseUrl;
    final models = <AvailableAiModel>[];
    final seen = <String>{};
    String? pageToken;

    try {
      do {
        final uri = Uri.parse('$baseUrl/models').replace(
          queryParameters: {'pageSize': '1000', 'pageToken': ?pageToken},
        );
        final response = await client
            .get(uri, headers: {'x-goog-api-key': account.apiKey.trim()})
            .timeout(AiConstants.modelListRequestTimeout);

        if (response.statusCode != 200) {
          final safeBody = AiErrorClassifier.redactSecrets(response.body);
          throw AiErrorClassifier.fromHttpStatus(
            statusCode: response.statusCode,
            bodyMessage:
                'Không thể tải danh sách model (${response.statusCode}): $safeBody',
            providerId: account.providerId,
            keyId: account.id,
          );
        }

        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final items = data['models'] as List<dynamic>? ?? const [];

        for (final item in items) {
          if (item is! Map<String, dynamic>) continue;
          final rawName = item['name'] as String? ?? '';
          if (rawName.isEmpty) continue;

          final name = _normalizeName(rawName);
          final normalizedName = name.toLowerCase();
          if (!seen.add(normalizedName)) continue;

          final methods =
              (item['supportedGenerationMethods'] as List<dynamic>? ?? const [])
                  .map((e) => e.toString())
                  .toList(growable: false);

          final displayName = item['displayName'] as String? ?? name;
          final category = _classifyGoogle(name, displayName, methods);
          final inputLimit = (item['inputTokenLimit'] as num?)?.toInt();

          models.add(
            AvailableAiModel(
              name: name,
              displayName: displayName,
              description: item['description'] as String? ?? '',
              providerId: account.providerId,
              keyIds: [account.id],
              category: category,
              status: category == ModelCategory.textOut
                  ? ModelStatus.available
                  : ModelStatus.notTested,
              methods: methods,
              contextLength: inputLimit,
              isFree:
                  normalizedName.contains('flash') ||
                  normalizedName.contains('gemma') ||
                  normalizedName.contains('lite'),
              supportsVision:
                  category == ModelCategory.textOut &&
                  _inferGoogleVisionSupport(normalizedName),
              supportsReasoning:
                  _inferReasoningSupport(normalizedName) ||
                  (normalizedName.contains('gemini') &&
                      RegExp(r'gemini-(2\.5|3|4)').hasMatch(normalizedName)),
              verificationSource: ModelVerificationSource.metadata,
            ),
          );
        }

        pageToken = data['nextPageToken'] as String?;
      } while (pageToken != null && pageToken.isNotEmpty);

      // Only add fallback models if Google API returned no usable chat models.
      if (!models.any((m) => m.category == ModelCategory.textOut)) {
        for (final fallback in _buildGoogleFallbackModels(account)) {
          if (seen.add(fallback.name.toLowerCase())) {
            models.add(fallback);
          }
        }
      }

      return models;
    } finally {
      if (ownsClient) client.close();
    }
  }

  List<AvailableAiModel> _buildGoogleFallbackModels(ApiKeyAccount account) {
    final ids = account.customModelIds.isNotEmpty
        ? account.customModelIds
        : account.preset.fallbackModels;
    return ids
        .map((id) {
          final lower = id.toLowerCase();
          return AvailableAiModel(
            name: id,
            displayName: id,
            description: 'Google Gemini chat model',
            providerId: account.providerId,
            keyIds: [account.id],
            category: ModelCategory.textOut,
            status: ModelStatus.notTested,
            methods: const ['generateContent'],
            isFree: lower.contains('flash') || lower.contains('lite'),
            supportsVision: _inferGoogleVisionSupport(lower),
            supportsReasoning:
                _inferReasoningSupport(lower) ||
                (lower.contains('gemini') &&
                    RegExp(r'gemini-(2\.5|3|4)').hasMatch(lower)),
            verificationSource: account.customModelIds.isNotEmpty
                ? ModelVerificationSource.customConfigured
                : ModelVerificationSource.fallbackList,
          );
        })
        .toList(growable: false);
  }

  Future<List<AvailableAiModel>> _fetchOpenAiModels(
    ApiKeyAccount account,
  ) async {
    final client = _injectedHttpClient ?? http.Client();
    final ownsClient = _injectedHttpClient == null;
    final baseUrl = account.effectiveBaseUrl;
    final headers = account.preset.buildHeaders(apiKey: account.apiKey);

    try {
      final uri = Uri.parse('$baseUrl/models');
      final response = await client
          .get(uri, headers: headers)
          .timeout(AiConstants.modelListRequestTimeout);

      if (response.statusCode == 401 ||
          response.statusCode == 402 ||
          response.statusCode == 403) {
        final safeBody = AiErrorClassifier.redactSecrets(response.body);
        throw AiErrorClassifier.fromHttpStatus(
          statusCode: response.statusCode,
          bodyMessage:
              'Xác thực API Key thất bại (${response.statusCode}): $safeBody',
          providerId: account.providerId,
          keyId: account.id,
        );
      }

      if (response.statusCode != 200) {
        final safeBody = AiErrorClassifier.redactSecrets(response.body);
        throw AiErrorClassifier.fromHttpStatus(
          statusCode: response.statusCode,
          bodyMessage:
              'Không thể tải danh sách model (${response.statusCode}): $safeBody',
          providerId: account.providerId,
          keyId: account.id,
        );
      }

      final decoded = jsonDecode(response.body);
      final List<dynamic> items;
      if (decoded is Map<String, dynamic>) {
        items = (decoded['data'] ?? decoded['models'] ?? const [])
            as List<dynamic>;
      } else if (decoded is List) {
        items = decoded;
      } else {
        items = const [];
      }

      final models = <AvailableAiModel>[];
      final seen = <String>{};

      for (final raw in items) {
        if (raw is! Map) continue;
        final item = Map<String, dynamic>.from(raw);
        final id = (item['id'] ?? item['name'] ?? '').toString().trim();
        if (id.isEmpty || !seen.add(id.toLowerCase())) continue;

        final displayName = (item['name'] ?? id).toString().trim();
        final description = (item['description'] ?? '').toString();
        final rawContext = item['context_length'] ?? item['context_window'];
        final contextLength = rawContext is num
            ? rawContext.toInt()
            : num.tryParse(rawContext?.toString().trim() ?? '')?.toInt();

        final arch = item['architecture'] is Map
            ? Map<String, dynamic>.from(item['architecture'] as Map)
            : null;
        final inputModalities =
            (arch?['input_modalities'] as List<dynamic>? ?? const [])
                .map((e) => e.toString().toLowerCase())
                .toSet();
        final outputModalities =
            (arch?['output_modalities'] as List<dynamic>? ?? const [])
                .map((e) => e.toString().toLowerCase())
                .toSet();

        final pricing = item['pricing'] is Map
            ? Map<String, dynamic>.from(item['pricing'] as Map)
            : null;
        final isFree = _inferOpenAiFreeTier(
          account: account,
          modelId: id,
          pricing: pricing,
        );

        final category = _classifyOpenAi(
          id: id,
          displayName: displayName,
          outputModalities: outputModalities,
        );

        final supportsVision = inputModalities.isNotEmpty
            ? inputModalities.contains('image')
            : _inferVisionSupport(id);
        final supportsReasoning = _inferReasoningSupport(id);

        models.add(
          AvailableAiModel(
            name: id,
            displayName: displayName.isEmpty ? id : displayName,
            description: description,
            providerId: account.providerId,
            keyIds: [account.id],
            category: category,
            status: category == ModelCategory.textOut
                ? ModelStatus.available
                : ModelStatus.notTested,
            methods: const ['chat.completions'],
            contextLength: contextLength,
            isFree: isFree,
            supportsVision: supportsVision,
            supportsReasoning: supportsReasoning,
            verificationSource: ModelVerificationSource.metadata,
          ),
        );
      }

      if (models.isEmpty) {
        return _buildFallbackModels(account);
      }
      return models;
    } finally {
      if (ownsClient) client.close();
    }
  }

  List<AvailableAiModel> _buildFallbackModels(ApiKeyAccount account) {
    final ids = account.customModelIds.isNotEmpty
        ? account.customModelIds
        : account.preset.fallbackModels;
    return ids
        .map(
          (id) => AvailableAiModel(
            name: id,
            displayName: id,
            description: '${account.preset.displayName} model',
            providerId: account.providerId,
            keyIds: [account.id],
            category: ModelCategory.textOut,
            status: ModelStatus.available,
            methods: const ['chat.completions'],
            isFree: _inferOpenAiFreeTier(account: account, modelId: id),
            supportsVision: _inferVisionSupport(id),
            supportsReasoning: _inferReasoningSupport(id),
            verificationSource: account.customModelIds.isNotEmpty
                ? ModelVerificationSource.customConfigured
                : ModelVerificationSource.fallbackList,
          ),
        )
        .toList(growable: false);
  }

  bool _isZeroPrice(Object? value) {
    if (value == null) return false;
    final numVal = num.tryParse(value.toString().trim());
    return numVal != null && numVal == 0;
  }

  bool _inferOpenAiFreeTier({
    required ApiKeyAccount account,
    required String modelId,
    Map<String, dynamic>? pricing,
  }) {
    final lower = modelId.toLowerCase();
    if (lower.endsWith(':free')) return true;
    if (account.providerId == ProviderRegistry.ollamaId) return true;
    if (pricing != null) {
      return _isZeroPrice(pricing['prompt']) &&
          _isZeroPrice(pricing['completion']);
    }
    const freeByDefaultProviders = <String>{
      ProviderRegistry.nvidiaId,
      ProviderRegistry.groqId,
      ProviderRegistry.cerebrasId,
      ProviderRegistry.githubId,
      ProviderRegistry.huggingfaceId,
      ProviderRegistry.sambanovaId,
    };
    if (freeByDefaultProviders.contains(account.providerId)) {
      return true;
    }
    if (account.providerId == ProviderRegistry.mistralId &&
        (lower.contains('small') || lower.contains('7b') || lower.contains('nemo'))) {
      return true;
    }
    if (account.providerId == ProviderRegistry.qwenId &&
        (lower.contains('turbo') || lower.contains('flash'))) {
      return true;
    }
    return false;
  }

  ModelCategory _classifyGoogle(
    String name,
    String displayName,
    List<String> methods,
  ) {
    final normalizedName = _normalizeName(name).toLowerCase();
    final value = '$normalizedName ${displayName.toLowerCase()}';

    bool containsKeyword(List<String> keywords) => keywords.any(value.contains);

    if (methods.contains('generateVideos') || containsKeyword(_videoKeywords)) {
      return ModelCategory.video;
    }
    if (containsKeyword(_imageKeywords)) {
      return ModelCategory.image;
    }
    if ((methods.contains('bidiGenerateContent') &&
            !methods.contains('generateContent')) ||
        containsKeyword(_audioKeywords) ||
        _liveAudioPattern.hasMatch(normalizedName)) {
      return ModelCategory.audio;
    }
    if (methods.contains('embedContent') ||
        containsKeyword(_embeddingKeywords)) {
      return ModelCategory.embedding;
    }
    if (containsKeyword(_nonChatSpecializedKeywords)) {
      return ModelCategory.other;
    }
    if (methods.contains('generateContent')) {
      return ModelCategory.textOut;
    }
    return ModelCategory.other;
  }

  ModelCategory _classifyOpenAi({
    required String id,
    required String displayName,
    required Set<String> outputModalities,
  }) {
    final value = '${id.toLowerCase()} ${displayName.toLowerCase()}';

    if (outputModalities.isNotEmpty && !outputModalities.contains('text')) {
      if (outputModalities.contains('image')) return ModelCategory.image;
      if (outputModalities.contains('audio')) return ModelCategory.audio;
      if (outputModalities.contains('video')) return ModelCategory.video;
      return ModelCategory.other;
    }

    if (_embeddingKeywords.any(value.contains)) return ModelCategory.embedding;
    if (_videoKeywords.any(value.contains)) return ModelCategory.video;
    if (_imageKeywords.any(value.contains)) return ModelCategory.image;
    if (_audioKeywords.any(value.contains) ||
        _liveAudioPattern.hasMatch(id.toLowerCase())) {
      return ModelCategory.audio;
    }
    if (_nonChatSpecializedKeywords.any(value.contains)) {
      return ModelCategory.other;
    }
    return ModelCategory.textOut;
  }

  bool _inferGoogleVisionSupport(String lowerName) {
    if (lowerName.contains('helium') ||
        lowerName.contains('embedding') ||
        lowerName.contains('tts') ||
        lowerName.contains('aqa') ||
        lowerName.contains('1.0')) {
      return false;
    }
    return lowerName.contains('vision') ||
        lowerName.contains('-vl') ||
        RegExp(r'gemini-(1\.5|2\.0|2\.5|3|4)').hasMatch(lowerName);
  }

  bool _inferVisionSupport(String id) {
    final lower = id.toLowerCase();
    if (lower.contains('helium') || lower.contains('text-only')) {
      return false;
    }
    return lower.contains('vision') ||
        lower.contains('-vl') ||
        lower.contains('gpt-4o') ||
        lower.contains('gpt-4.1') ||
        lower.contains('gpt-4.5') ||
        lower.contains('gpt-5') ||
        lower.contains('claude-3') ||
        lower.contains('claude-4') ||
        lower.contains('claude-sonnet-4') ||
        lower.contains('claude-opus-4') ||
        lower.contains('pixtral') ||
        lower.contains('grok-2-vision') ||
        lower.contains('llama-4') ||
        RegExp(r'gemini-(1\.5|2\.0|2\.5|3|4)').hasMatch(lower);
  }

  bool _inferReasoningSupport(String id) {
    final lower = id.toLowerCase();
    return lower.contains('reasoner') ||
        lower.contains('-r1') ||
        lower.contains('/r1') ||
        lower.contains('qwq') ||
        lower.contains('thinking') ||
        RegExp(r'(^|[-/])o[134]($|[-.])').hasMatch(lower);
  }

  ModelStatus _pickBetterStatus(ModelStatus a, ModelStatus b) {
    if (a == ModelStatus.available || b == ModelStatus.available) {
      return ModelStatus.available;
    }
    if (a == ModelStatus.notTested || b == ModelStatus.notTested) {
      return ModelStatus.notTested;
    }
    return ModelStatus.unavailable;
  }

  Future<List<AvailableAiModel>?> _readFreshCache(String fingerprint) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('$_cachePrefix$fingerprint');
    if (raw == null || raw.isEmpty) return null;

    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return null;
      final checkedAtMs = decoded['checkedAt'] as int?;
      final rawModels = decoded['models'] as List<dynamic>?;
      if (checkedAtMs == null || rawModels == null) return null;

      final checkedAt = DateTime.fromMillisecondsSinceEpoch(
        checkedAtMs,
        isUtc: true,
      );
      final age = DateTime.now().toUtc().difference(checkedAt);
      if (age.isNegative || age >= _cacheDuration) return null;

      return rawModels
          .map(
            (item) => AvailableAiModel.fromJson(
              Map<String, dynamic>.from(item as Map),
            ),
          )
          .toList();
    } catch (_) {
      return null;
    }
  }

  Future<void> _saveCache(
    String fingerprint,
    List<AvailableAiModel> models,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      '$_cachePrefix$fingerprint',
      jsonEncode({
        'checkedAt': DateTime.now().toUtc().millisecondsSinceEpoch,
        'models': models.map((e) => e.toJson()).toList(),
      }),
    );
  }

  void _sortModels(List<AvailableAiModel> models) {
    const order = {
      ModelCategory.textOut: 0,
      ModelCategory.image: 1,
      ModelCategory.video: 2,
      ModelCategory.audio: 3,
      ModelCategory.embedding: 4,
      ModelCategory.other: 5,
    };

    models.sort((a, b) {
      final groupComparison = order[a.category]!.compareTo(order[b.category]!);
      if (groupComparison != 0) return groupComparison;

      final freeCmp = (b.isFree ? 1 : 0).compareTo(a.isFree ? 1 : 0);
      if (freeCmp != 0) return freeCmp;

      final providerCmp = a.providerId.compareTo(b.providerId);
      if (providerCmp != 0) return providerCmp;

      return a.displayName.toLowerCase().compareTo(b.displayName.toLowerCase());
    });
  }
}
