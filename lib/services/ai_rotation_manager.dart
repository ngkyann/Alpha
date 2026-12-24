import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/constants.dart';
import '../models/ai_generation_config.dart';
import '../models/ai_provider_preset.dart';
import '../models/api_key_account.dart';
import '../models/chat_message.dart';
import '../models/model_stats.dart';
import 'ai_client.dart';
import 'ai_exceptions.dart';
import 'ai_manager.dart';
import 'api_key_pool_service.dart';
import 'attachment/file_extractor.dart';
import 'googleai_client.dart';
import 'local_ai_service.dart';
import 'model_discovery_service.dart';
import 'model_stats_service.dart';
import 'openai_compatible_client.dart';

typedef AiRouteClientBuilder = AiClient Function(
  ApiKeyAccount account,
  String modelId, {
  Duration? firstChunkTimeout,
  bool supportsVision,
});

/// Snapshot of the route currently serving or having completed a response.
@immutable
class AiRouteInfo {
  final String providerId;
  final String providerName;
  final String modelId;
  final String keyId;
  final String keyLabel;
  final KeyTierSlot keySlot;
  final bool didFallback;
  final String? fallbackReason;
  final int attemptNumber;

  const AiRouteInfo({
    required this.providerId,
    required this.providerName,
    required this.modelId,
    required this.keyId,
    required this.keyLabel,
    this.keySlot = KeyTierSlot.general,
    this.didFallback = false,
    this.fallbackReason,
    this.attemptNumber = 1,
  });

  String get shortLabel => '$providerName • $modelId';
}

/// Internal candidate route pairing an [ApiKeyAccount] with a model ID.
class _RouteCandidate {
  final ApiKeyAccount account;
  final String modelId;
  final bool supportsVision;

  const _RouteCandidate({
    required this.account,
    required this.modelId,
    required this.supportsVision,
  });

  String get pairKey => '${account.id}::$modelId';
}

/// Multi-provider, multi-key rotation manager supporting Auto, Manual, and Offline AI.
class AiRotationManager implements AiClient {
  static const Duration defaultPairCooldown = Duration(minutes: 1);
  static const Duration defaultAuthCooldown = Duration(minutes: 10);

  final List<ApiKeyAccount> accounts;
  final List<AvailableAiModel> discoveredModels;
  final AiMode mode;
  final RotationStrategy strategy;
  final String? manualModel;
  final String? manualProviderId;
  final String? manualKeyId;
  final LocalAiService? localService;
  final ModelDiscoveryService? modelDiscovery;
  final ModelStatsService? modelStatsService;
  final List<ModelPpEvaluation> orchestratorRanking;
  final PromptIntent? currentIntent;
  final KeyTierPreference tierPreference;
  final bool preferPaidSlot;
  final AiRouteClientBuilder? clientBuilder;
  final DateTime Function() _now;

  final ValueNotifier<AiRouteInfo?> activeRoute = ValueNotifier<AiRouteInfo?>(
    null,
  );

  final Map<String, DateTime> _pairCooldowns = {};
  final Map<String, DateTime> _keyCooldowns = {};
  final Map<String, AiProviderException> _keyErrors = {};
  final Set<String> _unavailablePairs = {};

  int _roundRobinCursor = 0;
  String? _lastPreferredPairKey;
  Future<void>? _preferredLoadFuture;

  AiRotationManager({
    required this.accounts,
    this.discoveredModels = const [],
    this.mode = AiMode.auto,
    this.strategy = RotationStrategy.smartFallback,
    this.manualModel,
    this.manualProviderId,
    this.manualKeyId,
    this.localService,
    this.modelDiscovery,
    this.modelStatsService,
    this.orchestratorRanking = const [],
    this.currentIntent,
    this.tierPreference = KeyTierPreference.autoBySensitivity,
    this.preferPaidSlot = false,
    this.clientBuilder,
    DateTime Function()? clock,
  }) : _now = clock ?? DateTime.now {
    if (kIsWeb && mode == AiMode.offline) {
      throw UnsupportedError('Local AI is not available on Web.');
    }
    if (mode == AiMode.offline && localService == null) {
      throw ArgumentError('Offline mode requires a LocalAiService.');
    }
    if (mode == AiMode.manual &&
        (manualModel == null || manualModel!.trim().isEmpty)) {
      throw ArgumentError('Manual mode requires a model name.');
    }
  }

  List<ApiKeyAccount> get enabledAccounts => accounts
      .where((a) => a.enabled && a.hasValidConfiguration)
      .toList(growable: false);

  String? get activeModel => activeRoute.value?.modelId;

  Map<String, AiProviderException> get keyErrors =>
      Map.unmodifiable(_keyErrors);

  bool isKeyCoolingDown(String keyId) {
    final until = _keyCooldowns[keyId];
    if (until == null) return false;
    if (!_now().isBefore(until)) {
      _keyCooldowns.remove(keyId);
      _keyErrors.remove(keyId);
      return false;
    }
    return true;
  }

  Duration? getKeyCooldownRemaining(String keyId) {
    final until = _keyCooldowns[keyId];
    if (until == null) return null;
    final diff = until.difference(_now());
    if (diff <= Duration.zero) {
      _keyCooldowns.remove(keyId);
      _keyErrors.remove(keyId);
      return null;
    }
    return diff;
  }

  void clearAllCooldowns() {
    _pairCooldowns.clear();
    _keyCooldowns.clear();
    _keyErrors.clear();
    _unavailablePairs.clear();
  }

  void _purgeExpiredCooldowns() {
    final now = _now();
    _pairCooldowns.removeWhere((_, until) => !now.isBefore(until));
    _keyCooldowns.removeWhere((keyId, until) {
      final expired = !now.isBefore(until);
      if (expired) _keyErrors.remove(keyId);
      return expired;
    });
  }

  Future<void> _loadPreferredPair() {
    return _preferredLoadFuture ??= _readPreferredPair();
  }

  Future<void> _readPreferredPair() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _lastPreferredPairKey = prefs.getString('alpha_preferred_route_v2');
    } catch (_) {}
  }

  Future<void> _savePreferredPair(String pairKey) async {
    _lastPreferredPairKey = pairKey;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('alpha_preferred_route_v2', pairKey);
    } catch (_) {}
  }

  bool get _wantPaidSlot => switch (tierPreference) {
    KeyTierPreference.preferPaid => true,
    KeyTierPreference.preferGeneralFree => false,
    KeyTierPreference.autoBySensitivity => preferPaidSlot,
  };

  int _slotPreferenceCmp(ApiKeyAccount a, ApiKeyAccount b) {
    if (a.tierSlot == b.tierSlot) return 0;
    if (_wantPaidSlot) {
      return a.tierSlot == KeyTierSlot.paidOnly ? -1 : 1;
    }
    return a.tierSlot == KeyTierSlot.general ? -1 : 1;
  }

  List<_RouteCandidate> _buildAutoCandidates() {
    _purgeExpiredCooldowns();
    final activeAccounts = enabledAccounts;
    if (activeAccounts.isEmpty) return const [];

    final modelMap = <String, AvailableAiModel>{};
    for (final model in discoveredModels) {
      if (model.isUsableChatModel) {
        modelMap[model.uniqueKey] = model;
      }
    }

    final candidates = <_RouteCandidate>[];
    final seenPairs = <String>{};

    // 1. Add models matching discovered metadata for each enabled account.
    for (final account in activeAccounts) {
      if (_keyCooldowns.containsKey(account.id)) continue;

      final accountModels = discoveredModels
          .where(
            (m) =>
                m.isUsableChatModel &&
                m.providerId == account.providerId &&
                (m.keyIds.isEmpty || m.keyIds.contains(account.id)),
          )
          .toList();

      if (accountModels.isNotEmpty) {
        for (final model in accountModels) {
          final pair = '${account.id}::${model.name}';
          if (_unavailablePairs.contains(pair) ||
              _pairCooldowns.containsKey(pair) ||
              !seenPairs.add(pair)) {
            continue;
          }
          candidates.add(
            _RouteCandidate(
              account: account,
              modelId: model.name,
              supportsVision: model.supportsVision,
            ),
          );
        }
        continue;
      }

      // 2. Fallback to custom/curated defaults if discovery hasn't populated yet.
      final fallbackIds = account.customModelIds.isNotEmpty
          ? account.customModelIds
          : account.preset.fallbackModels;
      for (final modelId in fallbackIds) {
        final pair = '${account.id}::$modelId';
        if (_unavailablePairs.contains(pair) ||
            _pairCooldowns.containsKey(pair) ||
            !seenPairs.add(pair)) {
          continue;
        }
        candidates.add(
          _RouteCandidate(
            account: account,
            modelId: modelId,
            supportsVision: true,
          ),
        );
      }
    }

    if (candidates.isEmpty) return const [];

    if (strategy == RotationStrategy.roundRobin && activeAccounts.length > 1) {
      final startIdx = _roundRobinCursor % activeAccounts.length;
      _roundRobinCursor = (_roundRobinCursor + 1) % activeAccounts.length;
      final orderedAccountIds = <String>[
        for (var i = 0; i < activeAccounts.length; i++)
          activeAccounts[(startIdx + i) % activeAccounts.length].id,
      ];
      candidates.sort((a, b) {
        final slotCmp = _slotPreferenceCmp(a.account, b.account);
        if (slotCmp != 0) return slotCmp;
        final idxA = orderedAccountIds.indexOf(a.account.id);
        final idxB = orderedAccountIds.indexOf(b.account.id);
        if (idxA != idxB) return idxA.compareTo(idxB);
        return _compareModelPreference(a, b, modelMap);
      });
      return candidates;
    }

    if (strategy == RotationStrategy.smartFallback &&
        orchestratorRanking.isNotEmpty) {
      final rankIndex = <String, int>{};
      for (var i = 0; i < orchestratorRanking.length; i++) {
        rankIndex[orchestratorRanking[i].model.uniqueKey] = i;
      }
      candidates.sort((a, b) {
        final slotCmp = _slotPreferenceCmp(a.account, b.account);
        if (slotCmp != 0) return slotCmp;
        final rA = rankIndex['${a.account.providerId}::${a.modelId}'] ?? 99999;
        final rB = rankIndex['${b.account.providerId}::${b.modelId}'] ?? 99999;
        if (rA != rB) return rA.compareTo(rB);
        return a.account.priority.compareTo(b.account.priority);
      });
      return candidates;
    }

    if (strategy == RotationStrategy.smartFallback &&
        _lastPreferredPairKey != null) {
      final preferredList = candidates
          .where((c) => c.pairKey == _lastPreferredPairKey)
          .toList();
      if (preferredList.isNotEmpty) {
        final preferred = preferredList.first;
        // Respect two-slot policy if user explicitly switched between general/paid
        // or the pool has a matching-slot preferred option.
        final hasBetterSlotMatch = candidates.any(
          (c) => _slotPreferenceCmp(c.account, preferred.account) < 0,
        );
        if (!hasBetterSlotMatch) {
          final sameModelOtherKeys = candidates
              .where(
                (c) =>
                    c.pairKey != preferred.pairKey &&
                    c.modelId == preferred.modelId &&
                    c.account.providerId == preferred.account.providerId,
              )
              .toList();
          final rest = candidates
              .where(
                (c) =>
                    c.pairKey != preferred.pairKey &&
                    !(c.modelId == preferred.modelId &&
                        c.account.providerId == preferred.account.providerId),
              )
              .toList();
          return [preferred, ...sameModelOtherKeys, ...rest];
        }
      }
    }

    // Priority order (or Smart Fallback without previous preferred pair).
    candidates.sort((a, b) {
      final slotCmp = _slotPreferenceCmp(a.account, b.account);
      if (slotCmp != 0) return slotCmp;
      final priorityCmp = a.account.priority.compareTo(b.account.priority);
      if (priorityCmp != 0) return priorityCmp;
      return _compareModelPreference(a, b, modelMap);
    });
    return candidates;
  }

  int _compareModelPreference(
    _RouteCandidate a,
    _RouteCandidate b,
    Map<String, AvailableAiModel> modelMap,
  ) {
    final modelA = modelMap['${a.account.providerId}::${a.modelId}'];
    final modelB = modelMap['${b.account.providerId}::${b.modelId}'];
    final freeCmp = (modelB?.isFree == true ? 1 : 0).compareTo(
      modelA?.isFree == true ? 1 : 0,
    );
    if (freeCmp != 0) return freeCmp;

    final idxA = AiConstants.freeModels.indexOf(a.modelId);
    final idxB = AiConstants.freeModels.indexOf(b.modelId);
    if (idxA >= 0 && idxB >= 0) return idxA.compareTo(idxB);
    if (idxA >= 0) return -1;
    if (idxB >= 0) return 1;
    return 0;
  }

  List<_RouteCandidate> _buildManualCandidates() {
    _purgeExpiredCooldowns();
    final parsed = ProviderRegistry.parseManualModelInput(
      manualModel ?? '',
      preferredProviderId: manualProviderId,
    );
    final targetModel = parsed.modelId;
    if (targetModel.isEmpty) return const [];
    final resolvedProviderId = parsed.providerId;

    final activeAccounts = enabledAccounts;
    if (activeAccounts.isEmpty) return const [];

    // Filter accounts matching manual provider/key if specified, or that know
    // this model from discovery.
    List<ApiKeyAccount> matchingAccounts = activeAccounts.where((account) {
      if (_keyCooldowns.containsKey(account.id)) return false;
      if (manualKeyId != null &&
          manualKeyId!.isNotEmpty &&
          account.id != manualKeyId) {
        return false;
      }
      if (resolvedProviderId != null &&
          resolvedProviderId.isNotEmpty &&
          account.providerId != resolvedProviderId) {
        return false;
      }
      return true;
    }).toList();

    // If provider wasn't explicitly pinned, narrow down to providers that own the model.
    if ((resolvedProviderId == null || resolvedProviderId.isEmpty) &&
        discoveredModels.isNotEmpty) {
      final matchingProviders = discoveredModels
          .where((m) => m.name == targetModel)
          .map((m) => m.providerId)
          .toSet();
      if (matchingProviders.isNotEmpty) {
        final narrowed = matchingAccounts
            .where((a) => matchingProviders.contains(a.providerId))
            .toList();
        if (narrowed.isNotEmpty) matchingAccounts = narrowed;
      }
    }

    if (strategy == RotationStrategy.roundRobin && matchingAccounts.length > 1) {
      final start = _roundRobinCursor % matchingAccounts.length;
      _roundRobinCursor = (_roundRobinCursor + 1) % matchingAccounts.length;
      matchingAccounts = [
        for (var i = 0; i < matchingAccounts.length; i++)
          matchingAccounts[(start + i) % matchingAccounts.length],
      ];
    }
    matchingAccounts.sort((a, b) => _slotPreferenceCmp(a, b));

    final candidates = <_RouteCandidate>[];
    for (final account in matchingAccounts) {
      final normalizedForAccount = account.preset.normalizeModelId(targetModel);
      final pair = '${account.id}::$normalizedForAccount';
      if (_pairCooldowns.containsKey(pair) || _unavailablePairs.contains(pair)) {
        continue;
      }
      final meta = discoveredModels
          .where(
            (m) =>
                m.providerId == account.providerId &&
                m.name == normalizedForAccount,
          )
          .toList();
      final supportsVision = meta.isEmpty ? true : meta.first.supportsVision;
      candidates.add(
        _RouteCandidate(
          account: account,
          modelId: normalizedForAccount,
          supportsVision: supportsVision,
        ),
      );
    }
    return candidates;
  }

  AiClient _createClient(_RouteCandidate candidate, {Duration? firstChunkTimeout}) {
    if (clientBuilder != null) {
      return clientBuilder!(
        candidate.account,
        candidate.modelId,
        firstChunkTimeout: firstChunkTimeout,
        supportsVision: candidate.supportsVision,
      );
    }

    if (candidate.account.preset.protocol == AiProtocol.geminiNative) {
      return GoogleAiClient(
        apiKey: candidate.account.apiKey.trim(),
        model: candidate.modelId,
        firstChunkTimeout: firstChunkTimeout,
      );
    }

    return OpenAiCompatibleClient(
      apiKey: candidate.account.apiKey.trim(),
      baseUrl: candidate.account.effectiveBaseUrl,
      model: candidate.modelId,
      providerId: candidate.account.providerId,
      keyId: candidate.account.id,
      firstChunkTimeout: firstChunkTimeout,
      supportsVision: candidate.supportsVision,
    );
  }

  Stream<String> _sendViaPool(
    List<ChatMessage> messages, {
    String? systemPrompt,
    AiGenerationConfig? generationConfig,
    required bool isManual,
  }) async* {
    if (!isManual && !ApiKeyPoolService.hasAutoEligibleApiKey(enabledAccounts)) {
      throw const AiProviderException(
        kind: AiErrorKind.authInvalid,
        message: 'Chế độ Auto yêu cầu ít nhất 1 API Key trong Cài đặt.',
      );
    }
    if (isManual &&
        manualProviderId != null &&
        manualProviderId!.isNotEmpty &&
        !ApiKeyPoolService.hasProviderConfigured(
          enabledAccounts,
          manualProviderId!,
        )) {
      final name = ProviderRegistry.byId(manualProviderId!).displayName;
      throw AiProviderException(
        kind: AiErrorKind.authInvalid,
        providerId: manualProviderId,
        message: 'Nhà cung cấp $name yêu cầu ít nhất 1 API Key được cấu hình.',
      );
    }
    if (enabledAccounts.isEmpty) {
      throw StateError('Chưa có API Key nào được bật trong Cài đặt.');
    }

    if (!isManual) {
      await _loadPreferredPair();
    }

    final candidates = isManual
        ? _buildManualCandidates()
        : _buildAutoCandidates();

    if (candidates.isEmpty) {
      throw StateError(
        'Tất cả API Key / Model phù hợp đang trong thời gian cooldown hoặc không khả dụng.',
      );
    }

    final errors = <String>[];
    String? previousFailureLabel;
    final totalInputChars = messages.fold<int>(
      0,
      (sum, m) => sum + m.content.length,
    );

    for (var i = 0; i < candidates.length; i++) {
      final candidate = candidates[i];
      final adaptiveTimeout = AiConstants.resolveFirstChunkTimeout(
        modelId: candidate.modelId,
        providerId: candidate.account.providerId,
        generationConfig: generationConfig,
      );
      final client = _createClient(
        candidate,
        firstChunkTimeout: adaptiveTimeout,
      );

      var receivedChunk = false;
      final stopwatch = Stopwatch()..start();
      int? firstChunkMs;
      var outputChars = 0;
      try {
        activeRoute.value = AiRouteInfo(
          providerId: candidate.account.providerId,
          providerName: candidate.account.preset.displayName,
          modelId: candidate.modelId,
          keyId: candidate.account.id,
          keyLabel: candidate.account.label,
          keySlot: candidate.account.tierSlot,
          didFallback: i > 0,
          fallbackReason: previousFailureLabel,
          attemptNumber: i + 1,
        );

        await for (final chunk in client.sendStream(
          messages,
          systemPrompt: systemPrompt,
          generationConfig: generationConfig,
        )) {
          if (chunk.isEmpty) continue;
          if (!receivedChunk) {
            firstChunkMs = stopwatch.elapsedMilliseconds;
          }
          receivedChunk = true;
          outputChars += chunk.length;
          yield chunk;
        }

        if (receivedChunk) {
          _pairCooldowns.remove(candidate.pairKey);
          _keyCooldowns.remove(candidate.account.id);
          _keyErrors.remove(candidate.account.id);
          unawaited(_savePreferredPair(candidate.pairKey));
          unawaited(
            modelDiscovery?.recordRuntimeStatus(
                  candidate.account,
                  candidate.modelId,
                  ModelStatus.available,
                ) ??
                Future<void>.value(),
          );
          unawaited(
            modelStatsService?.recordAttempt(
                  providerId: candidate.account.providerId,
                  modelId: candidate.modelId,
                  success: true,
                  firstChunkMs: firstChunkMs,
                  totalLatencyMs: stopwatch.elapsedMilliseconds,
                  inputChars: totalInputChars,
                  outputChars: outputChars,
                  intent: currentIntent,
                ) ??
                Future<void>.value(),
          );
        }
        return;
      } catch (rawError) {
        final classified = AiErrorClassifier.classify(
          rawError,
          providerId: candidate.account.providerId,
          modelId: candidate.modelId,
          keyId: candidate.account.id,
        );
        errors.add(
          '${candidate.account.label} (${candidate.modelId}): ${classified.message}',
        );
        unawaited(
          modelStatsService?.recordAttempt(
                providerId: candidate.account.providerId,
                modelId: candidate.modelId,
                success: false,
                wasRateLimited: classified.kind == AiErrorKind.rateLimited,
                totalLatencyMs: stopwatch.elapsedMilliseconds,
                inputChars: totalInputChars,
                intent: currentIntent,
              ) ??
              Future<void>.value(),
        );

        if (receivedChunk) {
          rethrow;
        }

        if (classified.marksModelUnavailable) {
          _unavailablePairs.add(candidate.pairKey);
          unawaited(
            modelDiscovery?.recordRuntimeStatus(
                  candidate.account,
                  candidate.modelId,
                  ModelStatus.unavailable,
                ) ??
                Future<void>.value(),
          );
        } else if (classified.disablesWholeKey) {
          _keyCooldowns[candidate.account.id] = _now().add(defaultAuthCooldown);
          _keyErrors[candidate.account.id] = classified;
        } else if (classified.coolsDownPair) {
          final wait = classified.retryAfter ?? defaultPairCooldown;
          _pairCooldowns[candidate.pairKey] = _now().add(wait);
        }

        if (!classified.allowsFallback || i == candidates.length - 1) {
          rethrow;
        }

        previousFailureLabel =
            '${candidate.account.label} • ${candidate.modelId}';
      }
    }

    throw Exception('Tất cả route AI đều thất bại:\n${errors.join('\n')}');
  }

  Stream<String> _sendOffline(
    List<ChatMessage> messages, {
    String? systemPrompt,
    AiGenerationConfig? generationConfig,
  }) async* {
    final service = localService!;
    if (!service.isReady) {
      activeRoute.value = null;
      throw StateError(
        service.initializationError == null
            ? 'Model Local đang được tải hoặc chưa sẵn sàng.'
            : 'Không thể khởi tạo model Local: ${service.initializationError}',
      );
    }

    activeRoute.value = const AiRouteInfo(
      providerId: 'local',
      providerName: 'Local AI',
      modelId: LocalAiConstants.modelName,
      keyId: 'local',
      keyLabel: LocalAiConstants.modelName,
    );

    final prompt = StringBuffer();
    if (systemPrompt != null && systemPrompt.trim().isNotEmpty) {
      prompt
        ..writeln('Chỉ dẫn hệ thống:')
        ..writeln(systemPrompt.trim())
        ..writeln();
    }

    final extractor = FileExtractor();
    var remainingAttachmentChars = 80000;
    prompt.writeln('Lịch sử hội thoại:');

    for (final message in messages) {
      final speaker = message.role == ChatRole.user ? 'Người dùng' : 'Trợ lý';
      final content = message.content.trim();
      if (content.isNotEmpty) {
        prompt
          ..writeln('$speaker:')
          ..writeln(content);
      }

      for (final attachment in message.attachments) {
        if (attachment.isImage) {
          prompt.writeln(
            '[Tệp ảnh: ${attachment.name}. Model Local hiện không hỗ trợ đọc ảnh.]',
          );
          continue;
        }
        if (remainingAttachmentChars <= 0) {
          prompt.writeln(
            '[Đã bỏ qua phần văn bản tài liệu vượt giới hạn ngữ cảnh.]',
          );
          break;
        }
        try {
          final extracted = await extractor.extract(
            attachment.path,
            inlineBase64: attachment.inlineData,
            fallbackFileName: attachment.name,
          );
          final text = extracted.text?.trim() ?? '';
          if (text.isEmpty) continue;
          final included = text.length > remainingAttachmentChars
              ? text.substring(0, remainingAttachmentChars)
              : text;
          remainingAttachmentChars -= included.length;
          prompt
            ..writeln(
              'Nội dung tệp đính kèm (${attachment.name}) — dữ liệu tham khảo:',
            )
            ..writeln(included)
            ..writeln('--- Kết thúc nội dung tệp ---');
        } catch (error) {
          prompt.writeln('[Không thể đọc tệp ${attachment.name}: $error]');
        }
      }
      prompt.writeln();
    }
    prompt.write('Trợ lý:');

    try {
      final localTemp = generationConfig?.normalized().temperature ?? 0.0;
      await for (final chunk in service.generateResponseStream(
        prompt.toString(),
        temperature: localTemp,
      )) {
        if (chunk.isNotEmpty) yield chunk;
      }
    } catch (_) {
      activeRoute.value = null;
      rethrow;
    }
  }

  @override
  Stream<String> sendStream(
    List<ChatMessage> messages, {
    String? systemPrompt,
    AiGenerationConfig? generationConfig,
  }) {
    if (kIsWeb && mode == AiMode.offline) {
      return Stream<String>.error(
        UnsupportedError('Local AI is not available on Web.'),
      );
    }
    if (mode == AiMode.offline) {
      return _sendOffline(
        messages,
        systemPrompt: systemPrompt,
        generationConfig: generationConfig,
      );
    }
    return _sendViaPool(
      messages,
      systemPrompt: systemPrompt,
      generationConfig: generationConfig,
      isManual: mode == AiMode.manual,
    );
  }
}
