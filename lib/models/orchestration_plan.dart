import 'api_key_account.dart';
import 'model_stats.dart';

/// Output produced by Alpha's Local AI Orchestrator for a user prompt.
class OrchestrationDecision {
  final PromptIntent intent;
  final List<String> activatedAtlTags;
  final List<String> activatedSkillNames;
  final List<String> recalledMemories;
  final List<ModelPpEvaluation> rankedModels;
  final bool usedLocalAi;
  final bool isSensitivePrompt;
  final List<String> sensitivityReasons;
  final String rationale;

  const OrchestrationDecision({
    required this.intent,
    this.activatedAtlTags = const [],
    this.activatedSkillNames = const [],
    this.recalledMemories = const [],
    this.rankedModels = const [],
    this.usedLocalAi = false,
    this.isSensitivePrompt = false,
    this.sensitivityReasons = const [],
    this.rationale = '',
  });

  KeyTierSlot get recommendedSlot =>
      isSensitivePrompt ? KeyTierSlot.paidOnly : KeyTierSlot.general;

  ModelPpEvaluation? get bestModel =>
      rankedModels.isEmpty ? null : rankedModels.first;

  String get intentLabel => switch (intent) {
    PromptIntent.quickChat => 'Quick Chat',
    PromptIntent.coding => 'Coding',
    PromptIntent.reasoning => 'Reasoning',
    PromptIntent.summarization => 'Summarization',
    PromptIntent.creative => 'Creative',
    PromptIntent.vision => 'Vision',
    PromptIntent.longContext => 'Long Context',
  };
}
