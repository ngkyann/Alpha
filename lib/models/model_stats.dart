import '../models/ai_provider_preset.dart';
import '../services/model_discovery_service.dart';

/// Task classification detected by the Local AI Orchestrator.
enum PromptIntent {
  quickChat,
  coding,
  reasoning,
  summarization,
  creative,
  vision,
  longContext,
}

enum ModelCostTier { free, low, medium, high }

enum PpGrade { s, a, b, c }

/// Persisted telemetry for a single `(providerId, modelId)` pair.
class ModelStats {
  final String providerId;
  final String modelId;
  final int totalCalls;
  final int successCalls;
  final int failedCalls;
  final int rateLimitHits;
  final double avgFirstChunkMs;
  final double avgLatencyMs;
  final int totalInputChars;
  final int totalOutputChars;
  final int lastUsedAt;
  final String? lastIntent;

  const ModelStats({
    required this.providerId,
    required this.modelId,
    this.totalCalls = 0,
    this.successCalls = 0,
    this.failedCalls = 0,
    this.rateLimitHits = 0,
    this.avgFirstChunkMs = 0,
    this.avgLatencyMs = 0,
    this.totalInputChars = 0,
    this.totalOutputChars = 0,
    this.lastUsedAt = 0,
    this.lastIntent,
  });

  String get uniqueKey => '$providerId::$modelId';

  double get successRate =>
      totalCalls == 0 ? 1.0 : (successCalls / totalCalls).clamp(0.0, 1.0);

  ModelStats copyWith({
    int? totalCalls,
    int? successCalls,
    int? failedCalls,
    int? rateLimitHits,
    double? avgFirstChunkMs,
    double? avgLatencyMs,
    int? totalInputChars,
    int? totalOutputChars,
    int? lastUsedAt,
    String? lastIntent,
  }) {
    return ModelStats(
      providerId: providerId,
      modelId: modelId,
      totalCalls: totalCalls ?? this.totalCalls,
      successCalls: successCalls ?? this.successCalls,
      failedCalls: failedCalls ?? this.failedCalls,
      rateLimitHits: rateLimitHits ?? this.rateLimitHits,
      avgFirstChunkMs: avgFirstChunkMs ?? this.avgFirstChunkMs,
      avgLatencyMs: avgLatencyMs ?? this.avgLatencyMs,
      totalInputChars: totalInputChars ?? this.totalInputChars,
      totalOutputChars: totalOutputChars ?? this.totalOutputChars,
      lastUsedAt: lastUsedAt ?? this.lastUsedAt,
      lastIntent: lastIntent ?? this.lastIntent,
    );
  }

  Map<String, dynamic> toMap() => {
    'id': uniqueKey,
    'providerId': providerId,
    'modelId': modelId,
    'totalCalls': totalCalls,
    'successCalls': successCalls,
    'failedCalls': failedCalls,
    'rateLimitHits': rateLimitHits,
    'avgFirstChunkMs': avgFirstChunkMs,
    'avgLatencyMs': avgLatencyMs,
    'totalInputChars': totalInputChars,
    'totalOutputChars': totalOutputChars,
    'lastUsedAt': lastUsedAt,
    'lastIntent': lastIntent,
  };

  factory ModelStats.fromMap(Map<String, dynamic> map) {
    return ModelStats(
      providerId: map['providerId'] as String? ?? ProviderRegistry.googleId,
      modelId: map['modelId'] as String? ?? '',
      totalCalls: (map['totalCalls'] as num?)?.toInt() ?? 0,
      successCalls: (map['successCalls'] as num?)?.toInt() ?? 0,
      failedCalls: (map['failedCalls'] as num?)?.toInt() ?? 0,
      rateLimitHits: (map['rateLimitHits'] as num?)?.toInt() ?? 0,
      avgFirstChunkMs: (map['avgFirstChunkMs'] as num?)?.toDouble() ?? 0,
      avgLatencyMs: (map['avgLatencyMs'] as num?)?.toDouble() ?? 0,
      totalInputChars: (map['totalInputChars'] as num?)?.toInt() ?? 0,
      totalOutputChars: (map['totalOutputChars'] as num?)?.toInt() ?? 0,
      lastUsedAt: (map['lastUsedAt'] as num?)?.toInt() ?? 0,
      lastIntent: map['lastIntent'] as String?,
    );
  }
}

/// Prompt-aware Price-to-Performance (P/P) evaluation for a candidate model.
class ModelPpEvaluation {
  final AvailableAiModel model;
  final ModelStats stats;
  final ModelCostTier costTier;
  final double performanceScore;
  final double priceEfficiency;
  final double ppScore;
  final PpGrade grade;
  final String reason;

  const ModelPpEvaluation({
    required this.model,
    required this.stats,
    required this.costTier,
    required this.performanceScore,
    required this.priceEfficiency,
    required this.ppScore,
    required this.grade,
    required this.reason,
  });

  String get gradeLabel => switch (grade) {
    PpGrade.s => 'S',
    PpGrade.a => 'A',
    PpGrade.b => 'B',
    PpGrade.c => 'C',
  };
}

/// Evaluates Price/Performance (P/P) based on prompt intent, capabilities, cost, and telemetry.
abstract final class PpScoreCalculator {
  static bool _hasToken(String lower, String token) {
    final escaped = RegExp.escape(token);
    return RegExp('(^|[-_/:.\\s])$escaped(\$|[-_/:.\\s])').hasMatch(lower);
  }

  static ModelCostTier inferCostTier(AvailableAiModel model) {
    if (model.isFree ||
        model.providerId == ProviderRegistry.ollamaId ||
        model.name.toLowerCase().endsWith(':free')) {
      return ModelCostTier.free;
    }

    final lower = model.name.toLowerCase();
    if (_hasToken(lower, 'flash-lite') ||
        _hasToken(lower, '8b') ||
        _hasToken(lower, 'mini') ||
        _hasToken(lower, 'nano') ||
        _hasToken(lower, 'haiku') ||
        _hasToken(lower, 'small')) {
      return ModelCostTier.low;
    }

    if (_hasToken(lower, 'opus') ||
        _hasToken(lower, 'o1-pro') ||
        _hasToken(lower, 'o3-pro') ||
        _hasToken(lower, 'gpt-4.5') ||
        _hasToken(lower, 'ultra') ||
        (_hasToken(lower, 'pro') && !_hasToken(lower, 'flash'))) {
      return ModelCostTier.high;
    }

    if (model.providerId == ProviderRegistry.googleId ||
        model.providerId == ProviderRegistry.groqId ||
        model.providerId == ProviderRegistry.nvidiaId ||
        model.providerId == ProviderRegistry.cerebrasId ||
        model.providerId == ProviderRegistry.githubId ||
        model.providerId == ProviderRegistry.sambanovaId ||
        model.providerId == ProviderRegistry.deepseekId) {
      return ModelCostTier.low;
    }

    return ModelCostTier.medium;
  }

  static double priceMultiplierForTier(ModelCostTier tier) => switch (tier) {
    ModelCostTier.free => 1.04,
    ModelCostTier.low => 0.88,
    ModelCostTier.medium => 0.68,
    ModelCostTier.high => 0.44,
  };

  /// Normalized initial performance baseline (0-100) anchored to public
  /// Artificial Analysis (`https://artificialanalysis.ai/`) capability tiers.
  /// Subsequent ranking changes come strictly from real user telemetry
  /// (success rate, rate limits, and measured latency).
  static double artificialAnalysisBaselineScore(String modelId) {
    final lower = modelId.toLowerCase();

    // Frontier reasoning & flagship tier (AA top bracket).
    if (_hasToken(lower, 'o3') ||
        _hasToken(lower, 'o4') ||
        _hasToken(lower, 'o3-pro') ||
        lower.contains('gpt-5') ||
        RegExp(r'gemini-(2\.5|3(\.\d+)?)-pro').hasMatch(lower) ||
        lower.contains('claude-opus-4') ||
        lower.contains('claude-4') ||
        lower.contains('claude-sonnet-4') ||
        lower.contains('grok-4') ||
        lower.contains('grok-3') ||
        _hasToken(lower, 'r1') ||
        lower.contains('deepseek-reasoner') ||
        lower.contains('qwen3-235b')) {
      return 90.0;
    }

    // Strong general-purpose & fast flagship tier.
    if (lower.contains('gpt-4.1') ||
        lower.contains('gpt-4o') ||
        lower.contains('claude-3.7') ||
        lower.contains('claude-3.5-sonnet') ||
        RegExp(r'gemini-(2\.5|3(\.\d+)?)-flash(?!-lite)').hasMatch(lower) ||
        lower.contains('deepseek-v3') ||
        lower.contains('deepseek-chat') ||
        lower.contains('llama-4') ||
        lower.contains('llama-3.3-70b') ||
        lower.contains('qwen-2.5-72b') ||
        lower.contains('qwen3-32b') ||
        lower.contains('mistral-large') ||
        lower.contains('command-a')) {
      return 82.0;
    }

    // Lightweight / high-speed / economy tier.
    if (_hasToken(lower, 'flash-lite') ||
        _hasToken(lower, 'mini') ||
        _hasToken(lower, 'nano') ||
        _hasToken(lower, 'haiku') ||
        _hasToken(lower, 'lite') ||
        _hasToken(lower, 'flash') ||
        _hasToken(lower, '8b') ||
        _hasToken(lower, '7b') ||
        _hasToken(lower, 'small') ||
        lower.contains('gemma-3') ||
        lower.contains('distill')) {
      return 72.0;
    }

    return 64.0;
  }

  static ModelPpEvaluation evaluate({
    required AvailableAiModel model,
    required PromptIntent intent,
    ModelStats? stats,
    bool hasImageAttachments = false,
  }) {
    final effectiveStats =
        stats ?? ModelStats(providerId: model.providerId, modelId: model.name);
    final costTier = inferCostTier(model);
    final lower = model.name.toLowerCase();

    var perf = artificialAnalysisBaselineScore(model.name);
    final reasons = <String>[];

    // 1. Vision enforcement if images are attached.
    if (hasImageAttachments) {
      if (model.supportsVision) {
        perf += 18;
        reasons.add('Vision');
      } else {
        perf -= 45;
      }
    }

    // 2. Intent capability match.
    switch (intent) {
      case PromptIntent.coding:
        if (_hasToken(lower, 'coder') ||
            lower.contains('deepseek') ||
            lower.contains('claude') ||
            lower.contains('gpt-4') ||
            lower.contains('gpt-5') ||
            RegExp(r'gemini-(2\.5|3)([.-]|$)').hasMatch(lower) ||
            lower.contains('qwen')) {
          perf += 18;
          reasons.add('Coding');
        }
      case PromptIntent.reasoning:
        if (model.supportsReasoning ||
            _hasToken(lower, 'pro') ||
            lower.contains('sonnet') ||
            _hasToken(lower, 'opus') ||
            _hasToken(lower, 'r1') ||
            lower.contains('reasoner')) {
          perf += 22;
          reasons.add('Reasoning');
        }
      case PromptIntent.longContext:
        final ctx = model.contextLength ?? 0;
        if (ctx >= 500000) {
          perf += 22;
          reasons.add('${(ctx / 1000).round()}K ctx');
        } else if (ctx >= 120000) {
          perf += 14;
          reasons.add('${(ctx / 1000).round()}K ctx');
        } else if (ctx > 0 && ctx < 16000) {
          perf -= 15;
        }
      case PromptIntent.summarization:
        if (_hasToken(lower, 'flash') ||
            _hasToken(lower, 'flash-lite') ||
            _hasToken(lower, 'mini') ||
            _hasToken(lower, 'haiku') ||
            lower.contains('deepseek')) {
          perf += 14;
          reasons.add('Fast summary');
        }
      case PromptIntent.creative:
        if (lower.contains('claude') ||
            lower.contains('gpt-4') ||
            lower.contains('gpt-5') ||
            lower.contains('gemini') ||
            lower.contains('grok')) {
          perf += 14;
          reasons.add('Creative');
        }
      case PromptIntent.vision:
        if (!hasImageAttachments && model.supportsVision) {
          perf += 20;
          reasons.add('Vision');
        }
      case PromptIntent.quickChat:
        if (_hasToken(lower, 'lite') ||
            _hasToken(lower, 'flash') ||
            _hasToken(lower, 'flash-lite') ||
            _hasToken(lower, 'mini') ||
            _hasToken(lower, 'instant') ||
            _hasToken(lower, '8b')) {
          perf += 16;
          reasons.add('Fast');
        }
    }

    // 3. Telemetry reliability & speed bonus/penalty.
    if (effectiveStats.totalCalls > 0) {
      final reliabilityBoost = (effectiveStats.successRate - 0.8) * 35;
      perf += reliabilityBoost.clamp(-30, 10);

      if (effectiveStats.rateLimitHits > 0) {
        final ratePenalty =
            (effectiveStats.rateLimitHits / effectiveStats.totalCalls) * 18;
        perf -= ratePenalty.clamp(0, 15);
      }

      if (effectiveStats.avgFirstChunkMs > 0) {
        if (effectiveStats.avgFirstChunkMs <= 1200) {
          perf += 8;
          reasons.add('${effectiveStats.avgFirstChunkMs.round()}ms');
        } else if (effectiveStats.avgFirstChunkMs >= 4500) {
          perf -= 8;
        }
      }
    }

    if (model.status == ModelStatus.unavailable) {
      perf -= 60;
    }

    perf = perf.clamp(5.0, 100.0);
    final priceFactor = priceMultiplierForTier(costTier);
    final pp = (perf * priceFactor).clamp(0.0, 100.0);

    if (costTier == ModelCostTier.free) {
      reasons.insert(0, 'Free');
    } else if (costTier == ModelCostTier.low) {
      reasons.insert(0, 'Low cost');
    }

    final grade = pp >= 85
        ? PpGrade.s
        : pp >= 72
        ? PpGrade.a
        : pp >= 55
        ? PpGrade.b
        : PpGrade.c;

    return ModelPpEvaluation(
      model: model,
      stats: effectiveStats,
      costTier: costTier,
      performanceScore: perf,
      priceEfficiency: priceFactor,
      ppScore: pp,
      grade: grade,
      reason: reasons.isEmpty ? 'Balanced' : reasons.join(' • '),
    );
  }
}
