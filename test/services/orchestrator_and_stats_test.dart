import 'dart:io';

import 'package:alpha/models/ai_provider_preset.dart';
import 'package:alpha/models/model_stats.dart';
import 'package:alpha/services/database_service.dart';
import 'package:alpha/services/local_ai_service.dart';
import 'package:alpha/services/model_discovery_service.dart';
import 'package:alpha/services/model_stats_service.dart';
import 'package:alpha/services/orchestrator.dart';
import 'package:alpha/services/skill_discovery_service.dart';
import 'package:alpha/services/skill_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../helpers/test_app_wrapper.dart';

void main() {
  late Directory tempDir;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    await resetTestPreferences();
    tempDir = await Directory.systemTemp.createTemp('alpha_orchestrator_test_');
    await DatabaseService.configureForTest(p.join(tempDir.path, 'orch.db'));
  });

  tearDown(() async {
    await DatabaseService.resetForTest();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('PpScoreCalculator scores free/fast capability-matched models highest', () {
    const freeCoder = AvailableAiModel(
      name: 'deepseek/deepseek-r1:free',
      displayName: 'DeepSeek R1 Free',
      description: '',
      providerId: ProviderRegistry.openrouterId,
      category: ModelCategory.textOut,
      status: ModelStatus.available,
      methods: ['chat.completions'],
      isFree: true,
      supportsReasoning: true,
    );
    const expensiveModel = AvailableAiModel(
      name: 'gpt-4.5-preview',
      displayName: 'GPT-4.5',
      description: '',
      providerId: ProviderRegistry.openaiId,
      category: ModelCategory.textOut,
      status: ModelStatus.available,
      methods: ['chat.completions'],
      isFree: false,
      supportsVision: true,
    );

    final freeEval = PpScoreCalculator.evaluate(
      model: freeCoder,
      intent: PromptIntent.coding,
    );
    final expensiveEval = PpScoreCalculator.evaluate(
      model: expensiveModel,
      intent: PromptIntent.coding,
    );

    expect(freeEval.ppScore, greaterThan(expensiveEval.ppScore));
    expect(freeEval.grade, PpGrade.s);

    // When image attachment is present, vision-capable model outranks non-vision.
    final visionFree = PpScoreCalculator.evaluate(
      model: freeCoder,
      intent: PromptIntent.vision,
      hasImageAttachments: true,
    );
    final visionSupported = PpScoreCalculator.evaluate(
      model: expensiveModel,
      intent: PromptIntent.vision,
      hasImageAttachments: true,
    );
    expect(visionSupported.ppScore, greaterThan(visionFree.ppScore));
  });

  test('ModelStatsService persists telemetry and Orchestrator picks optimal route + skills', () async {
    final statsService = ModelStatsService();
    await statsService.recordAttempt(
      providerId: ProviderRegistry.googleId,
      modelId: 'gemini-2.5-flash',
      success: true,
      firstChunkMs: 650,
      totalLatencyMs: 1400,
      inputChars: 120,
      outputChars: 400,
      intent: PromptIntent.coding,
    );

    final statsMap = await statsService.loadAllStats();
    final gemStats = statsMap['google::gemini-2.5-flash']!;
    expect(gemStats.totalCalls, 1);
    expect(gemStats.successCalls, 1);
    expect(gemStats.avgFirstChunkMs, 650);

    final orchestrator = Orchestrator(
      LocalAiService(),
      statsService: statsService,
    );
    const models = [
      AvailableAiModel(
        name: 'gemini-2.5-flash',
        displayName: 'Gemini 2.5 Flash',
        description: '',
        providerId: ProviderRegistry.googleId,
        category: ModelCategory.textOut,
        status: ModelStatus.available,
        methods: ['generateContent'],
        isFree: true,
      ),
      AvailableAiModel(
        name: 'o3-pro',
        displayName: 'o3 Pro',
        description: '',
        providerId: ProviderRegistry.openaiId,
        category: ModelCategory.textOut,
        status: ModelStatus.available,
        methods: ['chat.completions'],
        isFree: false,
      ),
    ];

    final specCandidate = SkillDiscoveryService.curatedCatalog.firstWhere(
      (c) => c.slug == 'spec-kit',
    );
    await SkillService().installFromMarkdown(specCandidate.inlineMarkdown!);

    final decision = await orchestrator.orchestrate(
      userInput: 'Please design architecture spec for this Flutter bug fix',
      availableModels: models,
    );

    expect(decision.intent, PromptIntent.coding);
    expect(decision.activatedSkillNames, contains('spec-kit'));
    expect(decision.bestModel?.model.name, 'gemini-2.5-flash');
  });
}
