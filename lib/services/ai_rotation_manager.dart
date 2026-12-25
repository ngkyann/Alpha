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
  final bool isFree;

  const _RouteCandidate({
    required this.account,
    required this.modelId,
    required this.supportsVision,
    this.isFree = false,
  });

  String get pairKey => '${account.id}::$modelId';
}

/// Internal mutable outcome shared between [_raceFreeCandidates] and [_sendViaPool].
class _FreeRaceState {
  bool wonOrEmptyCompleted = false;
  int failedPreChunk = 0;
  bool anyAllowsFallback = false;
  String? lastFailureLabel;
  Object? lastRawError;
}

/// Multi-provider, multi-key rotation manager supporting Auto, Manual, and Offline AI.
class AiRotationManager implements AiClient {
  static const Duration defaultPairCooldown = Duration(minutes: 1);
  static const Duration defaultAuthCooldown = Duration(minutes: 10);
  static const int maxParallelFreeRace = 3;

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
  final bool enableParallelFreeRace;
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
    this.enableParallelFreeRace = true,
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
              isFree: model.isFree,
            ),
          );
        }
        continue;
      }

      // 2. Fallback to custom/curated defaults if discovery hasn't populated yet.
      // Treat unknown pricing as non-free so Slot 1 Paid keys never race.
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
            isFree: false,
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

    // Respect Manual key-tier restriction strictly so Slot 1/2 cannot bleed across.
    if (tierPreference == KeyTierPreference.preferPaid) {
      matchingAccounts = matchingAccounts.where((a) => a.isPaidSlot).toList();
    } else if (tierPreference == KeyTierPreference.preferGeneralFree) {
      matchingAccounts =
          matchingAccounts.where((a) => a.isGeneralSlot).toList();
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
      final isFree = meta.isEmpty ? false : meta.first.isFree;
      candidates.add(
        _RouteCandidate(
          account: account,
          modelId: normalizedForAccount,
          supportsVision: supportsVision,
          isFree: isFree,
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
      activeRoute.value = null;
      throw const AiProviderException(
        kind: AiErrorKind.authInvalid,
        message: 'Chế độ Auto yêu cầu ít nhất 1 API Key trong Cài đặt.',
      );
    }
    final parsedManual = isManual
        ? ProviderRegistry.parseManualModelInput(
            manualModel ?? '',
            preferredProviderId: manualProviderId,
          )
        : null;
    final effectiveManualProviderId = parsedManual?.providerId;
    if (isManual &&
        effectiveManualProviderId != null &&
        effectiveManualProviderId.isNotEmpty &&
        !ApiKeyPoolService.hasProviderConfigured(
          enabledAccounts,
          effectiveManualProviderId,
        )) {
      activeRoute.value = null;
      final name = ProviderRegistry.byId(effectiveManualProviderId).displayName;
      throw AiProviderException(
        kind: AiErrorKind.authInvalid,
        providerId: effectiveManualProviderId,
        message: 'Nhà cung cấp $name yêu cầu ít nhất 1 API Key được cấu hình.',
      );
    }
    if (enabledAccounts.isEmpty) {
      activeRoute.value = null;
      throw StateError('Chưa có API Key nào được bật trong Cài đặt.');
    }

    if (!isManual) {
      await _loadPreferredPair();
    }

    final candidates = isManual
        ? _buildManualCandidates()
        : _buildAutoCandidates();

    if (candidates.isEmpty) {
      activeRoute.value = null;
      if (isManual && tierPreference == KeyTierPreference.preferPaid) {
        throw const AiProviderException(
          kind: AiErrorKind.authInvalid,
          message:
              'Chưa có API Key trả phí trong Ngăn 2 (Paid Only) cho nhà cung cấp này. Hãy thêm key vào Ngăn 2 hoặc chuyển sang Auto.',
        );
      }
      if (isManual && tierPreference == KeyTierPreference.preferGeneralFree) {
        throw const AiProviderException(
          kind: AiErrorKind.authInvalid,
          message:
              'Chưa có API Key trong Ngăn 1 (Free/General) cho nhà cung cấp này. Hãy thêm key vào Ngăn 1 hoặc chuyển sang Auto.',
        );
      }
      throw StateError(
        'Tất cả API Key / Model phù hợp đang trong thời gian cooldown hoặc không khả dụng.',
      );
    }

    final errors = <String>[];
    String? previousFailureLabel;
    Object? lastRawError;
    final totalInputChars =
        (systemPrompt?.length ?? 0) +
        messages.fold<int>(0, (sum, m) {
          final attChars = m.attachments.fold<int>(
            0,
            (aSum, a) => aSum + (a.isImage ? 1024 : ((a.size ?? 0) ~/ 4).clamp(0, 80000)),
          );
          return sum + m.content.length + attChars;
        });

    // Hedged parallel racing strictly for verified-Free models on distinct
    // General (Slot 1) accounts in Auto mode. Never races Paid keys (Slot 1
    // Paid or Slot 2), unknown-price models, duplicate accounts, or Manual mode.
    final racedPairs = <String>{};
    if (!isManual &&
        !_wantPaidSlot &&
        enableParallelFreeRace &&
        candidates.length >= 2 &&
        candidates.first.account.isGeneralSlot &&
        candidates.first.isFree) {
      final racers = <_RouteCandidate>[];
      final seenRacerAccounts = <String>{};
      for (final candidate in candidates) {
        if (!candidate.account.isGeneralSlot || !candidate.isFree) continue;
        if (!seenRacerAccounts.add(candidate.account.id)) continue;
        racers.add(candidate);
        if (racers.length >= maxParallelFreeRace) break;
      }
      if (racers.length >= 2) {
        racedPairs.addAll(racers.map((r) => r.pairKey));
        final raceState = _FreeRaceState();
        yield* _raceFreeCandidates(
          racers,
          messages,
          systemPrompt: systemPrompt,
          generationConfig: generationConfig,
          totalInputChars: totalInputChars,
          errors: errors,
          state: raceState,
        );
        if (raceState.wonOrEmptyCompleted) return;
        previousFailureLabel = raceState.lastFailureLabel;
        lastRawError = raceState.lastRawError;
        final hasRemaining = candidates.any(
          (c) => !racedPairs.contains(c.pairKey),
        );
        if ((raceState.failedPreChunk > 0 && !raceState.anyAllowsFallback) ||
            !hasRemaining) {
          activeRoute.value = null;
          if (lastRawError != null) throw lastRawError;
          throw Exception('Tất cả route AI đều thất bại:\n${errors.join('\n')}');
        }
      }
    }

    var attemptCount = racedPairs.length;
    for (var i = 0; i < candidates.length; i++) {
      final candidate = candidates[i];
      if (racedPairs.contains(candidate.pairKey)) continue;
      attemptCount++;
      final isLastAttempt = !candidates
          .skip(i + 1)
          .any((c) => !racedPairs.contains(c.pairKey));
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
          didFallback: attemptCount > 1,
          fallbackReason: previousFailureLabel,
          attemptNumber: attemptCount,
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
        lastRawError = rawError;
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

        if (!classified.allowsFallback || isLastAttempt) {
          activeRoute.value = null;
          rethrow;
        }

        previousFailureLabel =
            '${candidate.account.label} • ${candidate.modelId}';
      }
    }

    activeRoute.value = null;
    if (lastRawError != null) {
      throw lastRawError;
    }
    throw Exception('Tất cả route AI đều thất bại:\n${errors.join('\n')}');
  }

  Stream<String> _raceFreeCandidates(
    List<_RouteCandidate> racers,
    List<ChatMessage> messages, {
    String? systemPrompt,
    AiGenerationConfig? generationConfig,
    required int totalInputChars,
    required List<String> errors,
    required _FreeRaceState state,
  }) {
    final controller = StreamController<String>();
    final subscriptions = List<StreamSubscription<String>?>.filled(
      racers.length,
      null,
    );
    final stopwatches = List<Stopwatch>.generate(
      racers.length,
      (_) => Stopwatch()..start(),
    );

    int? winnerIndex;
    int? winnerFirstChunkMs;
    var winnerOutputChars = 0;
    var finishedPreChunk = 0;
    var emptySuccessCount = 0;
    var allCancelled = false;
    final preChunkSettled = List<bool>.filled(racers.length, false);

    final detachedCancels = <Future<void>>[];

    void cancelOtherRacers(int keepIndex) {
      for (var j = 0; j < subscriptions.length; j++) {
        if (j == keepIndex) continue;
        final sub = subscriptions[j];
        subscriptions[j] = null;
        if (sub != null) {
          detachedCancels.add(sub.cancel());
        }
      }
    }

    Future<void> cancelAllRacers() async {
      allCancelled = true;
      final pending = <Future<void>>[...detachedCancels];
      detachedCancels.clear();
      for (var j = 0; j < subscriptions.length; j++) {
        final sub = subscriptions[j];
        subscriptions[j] = null;
        if (sub != null) {
          pending.add(sub.cancel());
        }
      }
      if (pending.isNotEmpty) {
        await Future.wait(pending);
      }
    }

    void finishIfAllPreChunkDone() {
      if (winnerIndex != null || finishedPreChunk < racers.length) return;
      if (emptySuccessCount > 0 && errors.isEmpty) {
        state.wonOrEmptyCompleted = true;
      }
      if (!controller.isClosed) {
        unawaited(controller.close());
      }
    }

    controller.onCancel = cancelAllRacers;

    for (var idx = 0; idx < racers.length; idx++) {
      final racerIdx = idx;
      final candidate = racers[racerIdx];
      final adaptiveTimeout = AiConstants.resolveFirstChunkTimeout(
        modelId: candidate.modelId,
        providerId: candidate.account.providerId,
        generationConfig: generationConfig,
      );
      final client = _createClient(
        candidate,
        firstChunkTimeout: adaptiveTimeout,
      );

      if (racerIdx == 0) {
        activeRoute.value = AiRouteInfo(
          providerId: candidate.account.providerId,
          providerName: candidate.account.preset.displayName,
          modelId: candidate.modelId,
          keyId: candidate.account.id,
          keyLabel: candidate.account.label,
          keySlot: candidate.account.tierSlot,
          didFallback: false,
          attemptNumber: 1,
        );
      }

      Stream<String> stream;
      try {
        stream = client.sendStream(
          messages,
          systemPrompt: systemPrompt,
          generationConfig: generationConfig,
        );
      } catch (rawError) {
        final classified = AiErrorClassifier.classify(
          rawError,
          providerId: candidate.account.providerId,
          modelId: candidate.modelId,
          keyId: candidate.account.id,
        );
        _recordFailedCandidate(
          candidate: candidate,
          classified: classified,
          totalLatencyMs: stopwatches[racerIdx].elapsedMilliseconds,
          totalInputChars: totalInputChars,
          errors: errors,
        );
        state.lastRawError = rawError;
        state.lastFailureLabel =
            '${candidate.account.label} • ${candidate.modelId}';
        if (classified.allowsFallback) state.anyAllowsFallback = true;
        if (!preChunkSettled[racerIdx]) {
          preChunkSettled[racerIdx] = true;
          finishedPreChunk++;
          state.failedPreChunk++;
        }
        continue;
      }

      subscriptions[racerIdx] = stream.listen(
        (chunk) {
          if (allCancelled || chunk.isEmpty) return;
          if (winnerIndex == null) {
            winnerIndex = racerIdx;
            preChunkSettled[racerIdx] = true;
            state.wonOrEmptyCompleted = true;
            winnerFirstChunkMs = stopwatches[racerIdx].elapsedMilliseconds;
            winnerOutputChars = chunk.length;
            activeRoute.value = AiRouteInfo(
              providerId: candidate.account.providerId,
              providerName: candidate.account.preset.displayName,
              modelId: candidate.modelId,
              keyId: candidate.account.id,
              keyLabel: candidate.account.label,
              keySlot: candidate.account.tierSlot,
              didFallback: state.failedPreChunk > 0,
              fallbackReason: state.failedPreChunk > 0
                  ? state.lastFailureLabel
                  : null,
              attemptNumber: state.failedPreChunk + 1,
            );
            cancelOtherRacers(racerIdx);
            if (!controller.isClosed) {
              controller.add(chunk);
            }
            return;
          }
          if (winnerIndex == racerIdx && !controller.isClosed) {
            winnerOutputChars += chunk.length;
            controller.add(chunk);
          }
        },
        onError: (Object rawError, StackTrace stackTrace) {
          subscriptions[racerIdx] = null;
          if (allCancelled) return;
          if (winnerIndex == racerIdx) {
            final classified = AiErrorClassifier.classify(
              rawError,
              providerId: candidate.account.providerId,
              modelId: candidate.modelId,
              keyId: candidate.account.id,
            );
            unawaited(
              modelStatsService?.recordAttempt(
                    providerId: candidate.account.providerId,
                    modelId: candidate.modelId,
                    success: false,
                    wasRateLimited: classified.kind == AiErrorKind.rateLimited,
                    totalLatencyMs: stopwatches[racerIdx].elapsedMilliseconds,
                    inputChars: totalInputChars,
                    intent: currentIntent,
                  ) ??
                  Future<void>.value(),
            );
            if (!controller.isClosed) {
              controller.addError(rawError, stackTrace);
              unawaited(controller.close());
            }
            return;
          }
          if (winnerIndex != null || preChunkSettled[racerIdx]) return;
          preChunkSettled[racerIdx] = true;

          final classified = AiErrorClassifier.classify(
            rawError,
            providerId: candidate.account.providerId,
            modelId: candidate.modelId,
            keyId: candidate.account.id,
          );
          _recordFailedCandidate(
            candidate: candidate,
            classified: classified,
            totalLatencyMs: stopwatches[racerIdx].elapsedMilliseconds,
            totalInputChars: totalInputChars,
            errors: errors,
          );
          state.lastRawError = rawError;
          state.lastFailureLabel =
              '${candidate.account.label} • ${candidate.modelId}';
          if (classified.allowsFallback) state.anyAllowsFallback = true;
          finishedPreChunk++;
          state.failedPreChunk++;
          finishIfAllPreChunkDone();
        },
        onDone: () {
          subscriptions[racerIdx] = null;
          if (allCancelled) return;
          if (winnerIndex == racerIdx) {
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
                    firstChunkMs: winnerFirstChunkMs,
                    totalLatencyMs: stopwatches[racerIdx].elapsedMilliseconds,
                    inputChars: totalInputChars,
                    outputChars: winnerOutputChars,
                    intent: currentIntent,
                  ) ??
                  Future<void>.value(),
            );
            if (!controller.isClosed) {
              unawaited(controller.close());
            }
            return;
          }
          if (winnerIndex != null || preChunkSettled[racerIdx]) return;
          preChunkSettled[racerIdx] = true;
          emptySuccessCount++;
          finishedPreChunk++;
          finishIfAllPreChunkDone();
        },
        cancelOnError: true,
      );
    }

    finishIfAllPreChunkDone();
    return controller.stream;
  }

  void _recordFailedCandidate({
    required _RouteCandidate candidate,
    required AiProviderException classified,
    required int totalLatencyMs,
    required int totalInputChars,
    required List<String> errors,
  }) {
    errors.add(
      '${candidate.account.label} (${candidate.modelId}): ${classified.message}',
    );
    unawaited(
      modelStatsService?.recordAttempt(
            providerId: candidate.account.providerId,
            modelId: candidate.modelId,
            success: false,
            wasRateLimited: classified.kind == AiErrorKind.rateLimited,
            totalLatencyMs: totalLatencyMs,
            inputChars: totalInputChars,
            intent: currentIntent,
          ) ??
          Future<void>.value(),
    );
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

    activeRoute.value = AiRouteInfo(
      providerId: 'local',
      providerName: 'Local AI',
      modelId: service.activeModelName,
      keyId: 'local',
      keyLabel: service.activeModelName,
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
