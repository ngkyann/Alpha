import 'package:sqflite/sqflite.dart';

import '../core/constants.dart';
import '../models/model_stats.dart';
import 'database_service.dart';
import 'model_discovery_service.dart';

/// Tracks per-model runtime telemetry and ranks models by prompt-aware P/P score.
class ModelStatsService {
  final DatabaseService _databaseService;

  ModelStatsService({DatabaseService? databaseService})
    : _databaseService = databaseService ?? DatabaseService();

  Future<Map<String, ModelStats>> loadAllStats() async {
    final db = await _databaseService.database;
    final rows = await db.query(DatabaseConstants.modelStatsTable);
    final result = <String, ModelStats>{};
    for (final row in rows) {
      final item = ModelStats.fromMap(row);
      if (item.modelId.isNotEmpty) {
        result[item.uniqueKey] = item;
      }
    }
    return result;
  }

  Future<List<ModelStats>> listStatsSorted() async {
    final map = await loadAllStats();
    final items = map.values.toList()
      ..sort((a, b) => b.totalCalls.compareTo(a.totalCalls));
    return items;
  }

  Future<void> recordAttempt({
    required String providerId,
    required String modelId,
    required bool success,
    bool wasRateLimited = false,
    int? firstChunkMs,
    int? totalLatencyMs,
    int inputChars = 0,
    int outputChars = 0,
    PromptIntent? intent,
  }) async {
    final db = await _databaseService.database;
    final key = '$providerId::$modelId';
    final now = DateTime.now().millisecondsSinceEpoch;

    await db.transaction((txn) async {
      final existingRows = await txn.query(
        DatabaseConstants.modelStatsTable,
        where: 'id = ?',
        whereArgs: [key],
        limit: 1,
      );

      final prev = existingRows.isEmpty
          ? ModelStats(providerId: providerId, modelId: modelId)
          : ModelStats.fromMap(existingRows.first);

      final nextCalls = prev.totalCalls + 1;
      final nextSuccess = prev.successCalls + (success ? 1 : 0);
      final nextFailed = prev.failedCalls + (success ? 0 : 1);
      final nextRateLimits = prev.rateLimitHits + (wasRateLimited ? 1 : 0);

      double rollingAvg(double oldAvg, int oldCount, int? sample) {
        if (sample == null || sample <= 0) return oldAvg;
        if (oldCount <= 0 || oldAvg <= 0) return sample.toDouble();
        return ((oldAvg * oldCount) + sample) / (oldCount + 1);
      }

      // Exponential weighting approximation avoids diluting historical averages
      // when earlier calls had null/zero timing samples.
      final updated = prev.copyWith(
        totalCalls: nextCalls,
        successCalls: nextSuccess,
        failedCalls: nextFailed,
        rateLimitHits: nextRateLimits,
        avgFirstChunkMs: success
            ? rollingAvg(prev.avgFirstChunkMs, prev.successCalls, firstChunkMs)
            : prev.avgFirstChunkMs,
        avgLatencyMs: success
            ? rollingAvg(prev.avgLatencyMs, prev.successCalls, totalLatencyMs)
            : prev.avgLatencyMs,
        totalInputChars: prev.totalInputChars + inputChars,
        totalOutputChars: prev.totalOutputChars + outputChars,
        lastUsedAt: now,
        lastIntent: intent?.name ?? prev.lastIntent,
      );

      await txn.insert(
        DatabaseConstants.modelStatsTable,
        updated.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    });
  }

  Future<void> clearAllStats() async {
    final db = await _databaseService.database;
    await db.delete(DatabaseConstants.modelStatsTable);
  }

  /// Evaluates and ranks all usable chat models by prompt-aware P/P score.
  Future<List<ModelPpEvaluation>> rankModelsForPrompt({
    required List<AvailableAiModel> models,
    required PromptIntent intent,
    bool hasImageAttachments = false,
  }) async {
    final statsMap = await loadAllStats();
    final usable = models.where((m) => m.isUsableChatModel).toList();

    final evaluations = usable
        .map(
          (model) => PpScoreCalculator.evaluate(
            model: model,
            intent: intent,
            stats: statsMap[model.uniqueKey],
            hasImageAttachments: hasImageAttachments,
          ),
        )
        .toList();

    evaluations.sort((a, b) {
      final scoreCmp = b.ppScore.compareTo(a.ppScore);
      if (scoreCmp != 0) return scoreCmp;
      return b.performanceScore.compareTo(a.performanceScore);
    });
    return evaluations;
  }
}
