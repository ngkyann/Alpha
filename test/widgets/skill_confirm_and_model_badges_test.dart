import 'package:alpha/models/ai_provider_preset.dart';
import 'package:alpha/models/api_key_account.dart';
import 'package:alpha/services/agent_tool_service.dart';
import 'package:alpha/services/ai_manager.dart';
import 'package:alpha/services/model_discovery_service.dart';
import 'package:alpha/widgets/model_selector_sheet.dart';
import 'package:alpha/widgets/skill_install_confirm_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/test_app_wrapper.dart';

void main() {
  testWidgets(
    'FR-6.2b: SkillInstallConfirmDialog returns false on cancel and true on confirm',
    (tester) async {
      bool? lastResult;
      const pending = PendingSkillInstall(
        slug: 'graphify',
        name: 'graphify',
        description: 'Knowledge graph mapper',
        sourceUrl: 'https://github.com/safishamsi/graphify',
        rawMarkdown: '---\nname: graphify\n---\n# Graphify',
      );

      await tester.pumpWidget(
        buildTestApp(
          locale: const Locale('vi'),
          child: Scaffold(
            body: Builder(
              builder: (ctx) => Center(
                child: ElevatedButton(
                  onPressed: () async {
                    lastResult = await showSkillInstallConfirmDialog(
                      ctx,
                      pending: pending,
                    );
                  },
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      expect(find.text('Xác nhận cài đặt skill'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('skill-confirm-cancel')));
      await tester.pumpAndSettle();
      expect(lastResult, isFalse);

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('skill-confirm-install')));
      await tester.pumpAndSettle();
      expect(lastResult, isTrue);
    },
  );

  testWidgets(
    'FR-6.4: ModelSelectorSheet shows at most 2 concise badges (Free/Paid + 1 capability)',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      const accounts = [
        ApiKeyAccount(
          id: 'g1',
          providerId: ProviderRegistry.googleId,
          label: 'Gemini Key',
          apiKey: 'AIza-demo',
        ),
      ];
      const models = [
        AvailableAiModel(
          name: 'gemini-helium-free',
          displayName: 'Gemini Helium',
          description: 'Fast chat',
          providerId: ProviderRegistry.googleId,
          keyIds: ['g1', 'g2'],
          category: ModelCategory.textOut,
          status: ModelStatus.available,
          methods: ['generateContent'],
          isFree: true,
          supportsVision: false,
          supportsReasoning: false,
        ),
        AvailableAiModel(
          name: 'o3-pro',
          displayName: 'o3 Pro',
          description: 'Reasoning model',
          providerId: ProviderRegistry.googleId,
          keyIds: ['g1'],
          category: ModelCategory.textOut,
          status: ModelStatus.available,
          methods: ['generateContent'],
          isFree: false,
          supportsVision: true,
          supportsReasoning: true,
        ),
      ];

      await tester.pumpWidget(
        buildTestApp(
          child: Scaffold(
            body: Builder(
              builder: (ctx) => ElevatedButton(
                onPressed: () {
                  showModelSelectorHub(
                    ctx,
                    currentMode: AiMode.manual,
                    currentStrategy: RotationStrategy.smartFallback,
                    currentManualModel: null,
                    currentManualProviderId: null,
                    accounts: accounts,
                    initialModels: models,
                    isLocalReady: false,
                    localInitError: null,
                    onRefreshModels: ({forceRefresh = false}) async => models,
                    onTestSingleModel: (_, _) async => ModelStatus.available,
                  );
                },
                child: const Text('Select'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Select'));
      await tester.pumpAndSettle();

      final selectorList = find.byType(ListView).first;
      await tester.dragUntilVisible(
        find.text('Gemini Helium'),
        selectorList,
        const Offset(0, -180),
      );
      await tester.pumpAndSettle();
      expect(find.text('Free'), findsWidgets);
      expect(find.text('Chat'), findsOneWidget);
      expect(find.text('2 keys'), findsNothing);

      await tester.dragUntilVisible(
        find.text('o3 Pro'),
        selectorList,
        const Offset(0, -180),
      );
      await tester.pumpAndSettle();
      expect(find.text('Paid'), findsOneWidget);
      expect(find.text('Reasoning'), findsWidgets);
    },
  );
}
