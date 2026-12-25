import 'package:alpha/models/ai_provider_preset.dart';
import 'package:alpha/models/api_key_account.dart';
import 'package:alpha/services/ai_manager.dart';
import 'package:alpha/services/model_discovery_service.dart';
import 'package:alpha/widgets/model_selector_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/test_app_wrapper.dart';

void main() {
  const accounts = [
    ApiKeyAccount(
      id: 'k1',
      providerId: ProviderRegistry.openrouterId,
      label: 'OpenRouter 1',
      apiKey: 'sk-or-v1-111',
    ),
    ApiKeyAccount(
      id: 'k2',
      providerId: ProviderRegistry.openaiId,
      label: 'OpenAI 1',
      apiKey: 'sk-proj-222',
    ),
  ];

  const models = [
    AvailableAiModel(
      name: 'deepseek/deepseek-r1:free',
      displayName: 'DeepSeek R1 Free',
      description: '',
      providerId: ProviderRegistry.openrouterId,
      keyIds: ['k1'],
      category: ModelCategory.textOut,
      status: ModelStatus.available,
      methods: ['chat.completions'],
      isFree: true,
      supportsReasoning: true,
    ),
    AvailableAiModel(
      name: 'gpt-4o',
      displayName: 'GPT-4o',
      description: '',
      providerId: ProviderRegistry.openaiId,
      keyIds: ['k2'],
      category: ModelCategory.textOut,
      status: ModelStatus.available,
      methods: ['chat.completions'],
      isFree: false,
      supportsVision: true,
    ),
  ];

  testWidgets('ModelSelectorHub filters Free/Vision/Search and returns selection', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    ModelSelectionResult? result;

    await tester.pumpWidget(
      buildTestApp(
        child: Builder(
          builder: (context) => ElevatedButton(
            onPressed: () async {
              result = await showModelSelectorHub(
                context,
                currentMode: AiMode.auto,
                currentStrategy: RotationStrategy.smartFallback,
                currentManualModel: null,
                currentManualProviderId: null,
                accounts: accounts,
                initialModels: models,
                isLocalReady: false,
                localInitError: null,
                onRefreshModels: ({bool forceRefresh = false}) async => models,
                onTestSingleModel: (_, _) async => ModelStatus.available,
              );
            },
            child: const Text('Open Hub'),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open Hub'));
    await tester.pumpAndSettle();

    // Switch to Manual mode and verify both models (scrolling if below fold).
    await tester.tap(find.text('Manual'));
    await tester.pumpAndSettle();

    final selectorList = find.byType(ListView).first;
    await tester.dragUntilVisible(
      find.text('DeepSeek R1 Free'),
      selectorList,
      const Offset(0, -180),
    );
    await tester.pumpAndSettle();
    expect(find.text('DeepSeek R1 Free'), findsOneWidget);
    await tester.dragUntilVisible(
      find.text('GPT-4o'),
      selectorList,
      const Offset(0, -180),
    );
    await tester.pumpAndSettle();
    expect(find.text('GPT-4o'), findsOneWidget);

    await tester.dragUntilVisible(
      find.widgetWithText(FilterChip, 'Free'),
      selectorList,
      const Offset(0, 180),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilterChip, 'Free'));
    await tester.pumpAndSettle();

    await tester.dragUntilVisible(
      find.text('DeepSeek R1 Free'),
      selectorList,
      const Offset(0, -180),
    );
    await tester.pumpAndSettle();
    expect(find.text('DeepSeek R1 Free'), findsOneWidget);
    expect(find.text('GPT-4o'), findsNothing);

    await tester.tap(find.text('DeepSeek R1 Free'));
    await tester.dragUntilVisible(
      find.text('Round-Robin'),
      selectorList,
      const Offset(0, 220),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Round-Robin'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Apply'));
    await tester.pumpAndSettle();

    expect(result, isNotNull);
    expect(result!.mode, AiMode.manual);
    expect(result!.strategy, RotationStrategy.roundRobin);
    expect(result!.manualModel, 'deepseek/deepseek-r1:free');
    expect(result!.manualProviderId, ProviderRegistry.openrouterId);
  });

  testWidgets('ModelSelectorHub shows Local mode and supports manual Gemini syntax entry', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1000, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    ModelSelectionResult? result;
    const googleAccount = [
      ApiKeyAccount(
        id: 'g1',
        providerId: ProviderRegistry.googleId,
        label: 'Google Gemini',
        apiKey: 'AQ.Ab8RNTestKey5Ufg',
      ),
    ];

    await tester.pumpWidget(
      buildTestApp(
        child: Builder(
          builder: (context) => ElevatedButton(
            onPressed: () async {
              result = await showModelSelectorHub(
                context,
                currentMode: AiMode.auto,
                currentStrategy: RotationStrategy.smartFallback,
                currentManualModel: null,
                currentManualProviderId: null,
                accounts: googleAccount,
                initialModels: const [],
                isLocalReady: true,
                localInitError: null,
                onRefreshModels: ({bool forceRefresh = false}) async => const [],
                onTestSingleModel: (_, _) async => ModelStatus.available,
              );
            },
            child: const Text('Open Hub'),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open Hub'));
    await tester.pumpAndSettle();

    // Verify all 3 modes (Auto, Manual, Local) render cleanly.
    expect(find.text('Auto'), findsOneWidget);
    expect(find.text('Manual'), findsOneWidget);
    expect(find.text('Local'), findsOneWidget);

    await tester.tap(find.text('Local'));
    await tester.pumpAndSettle();
    expect(find.text('Alpha AI • Ready on this device'), findsOneWidget);

    await tester.tap(find.text('Manual'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Google Gemini'),
      'models/gemini-3.5-flash-lite',
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Apply'));
    await tester.pumpAndSettle();

    expect(result, isNotNull);
    expect(result!.mode, AiMode.manual);
    expect(result!.manualModel, 'gemini-3.5-flash-lite');
    expect(result!.manualProviderId, ProviderRegistry.googleId);
  });
}
