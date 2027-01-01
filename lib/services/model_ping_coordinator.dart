import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/api_key_account.dart';
import '../models/model_stats.dart';
import 'ai_exceptions.dart';
import 'model_discovery_service.dart';
import 'model_stats_service.dart';

/// Outcome of a single lightweight model ping check.
@immutable
class ModelPingResult {
  final bool ok;
  final int latencyMs;
  final int? statusCode;
  final String? errorMessage;
  final DateTime completedAt;

  const ModelPingResult({
    required this.ok,
    required this.latencyMs,
    this.statusCode,
    this.errorMessage,
    required this.completedAt,
  });
}

/// App-lifetime singleton that runs parallel model response checks independently
/// of [ModelStatsScreen] so checks continue even when the user navigates away,
/// and publishes each model's result or error immediately on completion.
class ModelPingCoordinator {
  ModelPingCoordinator._();

  static final ModelPingCoordinator instance = ModelPingCoordinator._();

  final ModelDiscoveryService _discovery = ModelDiscoveryService();
  final ModelStatsService _statsService = ModelStatsService();

  /// Incremented whenever any ping starts or finishes.
  final ValueNotifier<int> revision = ValueNotifier<int>(0);

  /// Incrementally updated counter whenever a completed ping finishes persisting.
  final ValueNotifier<int> statsRevision = ValueNotifier<int>(0);

  final Set<String> _inFlightKeys = <String>{};
  final Map<String, ModelPingResult> _lastResults = <String, ModelPingResult>{};

  Set<String> get inFlightKeys => Set<String>.unmodifiable(_inFlightKeys);
  Map<String, ModelPingResult> get lastResults =>
      Map<String, ModelPingResult>.unmodifiable(_lastResults);

  bool isPinging(String modelKey) => _inFlightKeys.contains(modelKey);
  ModelPingResult? resultFor(String modelKey) => _lastResults[modelKey];
  int get activeCount => _inFlightKeys.length;

  /// Launches a single ping in the background (no-op if that exact model is
  /// already in flight). Multiple different models can run simultaneously.
  Future<ModelPingResult?> pingOne({
    required AvailableAiModel model,
    required ApiKeyAccount? account,
    required PromptIntent intent,
  }) async {
    final key = model.uniqueKey;
    if (_inFlightKeys.contains(key)) return null;

    if (account == null) {
      final err = ModelPingResult(
        ok: false,
        latencyMs: 0,
        errorMessage: 'No active API key',
        completedAt: DateTime.now(),
      );
      _lastResults[key] = err;
      revision.value++;
      return err;
    }

    _inFlightKeys.add(key);
    revision.value++;

    try {
      final probe = await _discovery.probeModelDetailed(account, model.name);
      final ok = probe.status == ModelStatus.available;
      final res = ModelPingResult(
        ok: ok,
        latencyMs: probe.latencyMs,
        statusCode: probe.statusCode,
        errorMessage: ok ? null : (probe.errorMessage ?? 'No response'),
        completedAt: DateTime.now(),
      );
      _lastResults[key] = res;
      _inFlightKeys.remove(key);
      revision.value++;

      await _statsService.recordAttempt(
        providerId: model.providerId,
        modelId: model.name,
        success: ok,
        firstChunkMs: ok ? probe.latencyMs : null,
        totalLatencyMs: ok ? probe.latencyMs : null,
        intent: intent,
      );
      statsRevision.value++;
      return res;
    } catch (e) {
      final res = ModelPingResult(
        ok: false,
        latencyMs: 0,
        errorMessage: AiErrorClassifier.redactSecrets(e.toString()),
        completedAt: DateTime.now(),
      );
      _lastResults[key] = res;
      _inFlightKeys.remove(key);
      revision.value++;
      return res;
    }
  }

  /// Fires multiple pings **in parallel** and returns immediately while each
  /// result streams live into [lastResults] and [revision] (survives page exit).
  void pingManyParallel({
    required List<AvailableAiModel> models,
    required List<ApiKeyAccount> accounts,
    required PromptIntent intent,
  }) {
    for (final model in models) {
      if (_inFlightKeys.contains(model.uniqueKey)) continue;
      ApiKeyAccount? account;
      for (final acc in accounts) {
        if (acc.providerId == model.providerId) {
          account = acc;
          break;
        }
      }
      unawaited(pingOne(model: model, account: account, intent: intent));
    }
  }

  void clearResults() {
    _lastResults.clear();
    revision.value++;
  }
}
