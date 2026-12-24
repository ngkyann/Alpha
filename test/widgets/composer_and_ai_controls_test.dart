import 'package:alpha/models/ai_generation_config.dart';
import 'package:alpha/services/custom_shortcuts_service.dart';
import 'package:alpha/widgets/ai_controls_sheet.dart';
import 'package:alpha/widgets/composer.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/test_app_wrapper.dart';

void main() {
  final sampleShortcuts = [
    const PromptShortcut(
      id: 's_fix',
      trigger: '/fix',
      title: 'Fix Code',
      template: 'Fix this:\n{{input}}',
      isBuiltIn: true,
      enabled: true,
      pinnedToBar: true,
    ),
    const PromptShortcut(
      id: 's_sum',
      trigger: '/summarize',
      title: 'Summarize',
      template: 'Summarize:\n{{input}}',
      isBuiltIn: true,
      enabled: true,
      pinnedToBar: true,
    ),
  ];

  testWidgets(
    'FR-3.2: Composer hides default chips, shows / popup on slash and [ ATL popup only in Dev Mode',
    (tester) async {
      String? lastDraft;
      bool? lastFocus;

      // Chat Mode: no default chips, / triggers shortcut popup, [ does NOT trigger ATL popup.
      await tester.pumpWidget(
        buildTestApp(
          child: Scaffold(
            body: Composer(
              onSend: (_) {},
              promptShortcuts: sampleShortcuts,
              availableAtlTags: const ['[code]', '[summary]'],
              isDevMode: false,
              onOpenAiControls: () {},
              onTextChanged: (v) => lastDraft = v,
              onFocusChanged: (f) => lastFocus = f,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Default bar must be clean (no /fix chip, no Auto Key chip, AI Controls button present).
      expect(find.textContaining('/fix ·'), findsNothing);
      expect(find.text('Auto Key'), findsNothing);
      expect(
        find.byKey(const ValueKey('composer-ai-controls-btn')),
        findsOneWidget,
      );

      // Type "/" -> slash suggestion popup appears and filters live.
      final input = find.byKey(const ValueKey('composer-input'));
      await tester.tap(input);
      await tester.pumpAndSettle();
      expect(lastFocus, isTrue);

      await tester.enterText(input, '/f');
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('composer-slash-popup')), findsOneWidget);
      expect(find.text('/fix'), findsOneWidget);
      expect(find.text('/summarize'), findsNothing);
      expect(lastDraft, '/f');

      // Tap /fix suggestion -> inserts "/fix ".
      await tester.tap(find.text('/fix'));
      await tester.pumpAndSettle();
      final tf = tester.widget<TextField>(input);
      expect(tf.controller?.text, '/fix ');

      // Type "[" in Chat Mode -> ATL popup MUST remain hidden.
      await tester.enterText(input, '[');
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('composer-atl-popup')), findsNothing);

      // Rebuild in Dev Mode -> typing "[" triggers ATL popup and closes bracket on selection.
      await tester.pumpWidget(
        buildTestApp(
          child: Scaffold(
            body: Composer(
              onSend: (_) {},
              promptShortcuts: sampleShortcuts,
              availableAtlTags: const ['[code]', '[summary]'],
              isDevMode: true,
              onOpenAiControls: () {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.enterText(input, '[co');
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('composer-atl-popup')), findsOneWidget);
      expect(find.text('[code]'), findsOneWidget);
      expect(find.text('[summary]'), findsNothing);

      await tester.tap(find.text('[code]'));
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(input).controller?.text, '[code] ');
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'FR-3.3: AI Controls sheet shows 3 presets & hides Advanced in Chat Mode, exposes Advanced in Dev Mode',
    (tester) async {
      AiGenerationConfig? result;

      // Mobile viewport (360x780) in Chat Mode.
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        buildTestApp(
          child: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () async {
                  result = await showAiControlsSheet(
                    context,
                    current: AiGenerationConfig.balanced,
                    isDevMode: false,
                  );
                },
                child: const Text('Open Controls'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open Controls'));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('ai-preset-balanced')), findsOneWidget);
      expect(find.byKey(const ValueKey('ai-preset-precise')), findsOneWidget);
      expect(find.byKey(const ValueKey('ai-preset-creative')), findsOneWidget);
      expect(
        find.byKey(const ValueKey('ai-controls-advanced-header')),
        findsNothing,
      );

      await tester.tap(find.byKey(const ValueKey('ai-preset-precise')));
      await tester.tap(find.byKey(const ValueKey('ai-controls-reasoning')));
      await tester.tap(find.byKey(const ValueKey('ai-controls-apply')));
      await tester.pumpAndSettle();

      expect(result, isNotNull);
      expect(result!.preset, AiGenerationPreset.precise);
      expect(result!.temperature, 0.1);
      expect(result!.reasoningMode, isTrue);

      // Desktop viewport (1280x800) in Dev Mode -> Advanced controls visible.
      tester.view.physicalSize = const Size(1280, 800);
      await tester.pumpWidget(
        buildTestApp(
          child: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () async {
                  result = await showAiControlsSheet(
                    context,
                    current: result!,
                    isDevMode: true,
                  );
                },
                child: const Text('Open Dev Controls'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open Dev Controls'));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('ai-controls-advanced-header')),
        findsOneWidget,
      );
      expect(find.text('Temperature (T)'), findsOneWidget);
      expect(find.text('Top-P (P)'), findsOneWidget);
      expect(find.text('Top-K (K)'), findsOneWidget);
      expect(find.text('Max Output Tokens'), findsOneWidget);
      expect(find.text('Context Limit'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'FR-3.4: Attach (+) bottom sheet exposes Camera, Gallery, and Files on Android without overflow',
    (tester) async {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        buildTestApp(
          child: Scaffold(
            body: Composer(
              onSend: (_) {},
              onOpenAiControls: () {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('composer-attach-btn')));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('composer-attach-camera')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('composer-attach-gallery')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('composer-attach-files')),
        findsOneWidget,
      );
      expect(find.text('Take Photo'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'FR-3.2: Per-Chat Draft restore updates Composer text without stealing focus',
    (tester) async {
      final key = GlobalKey<ComposerState>();
      await tester.pumpWidget(
        buildTestApp(
          child: Scaffold(
            body: Composer(
              key: key,
              onSend: (_) {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      key.currentState!.setDraftText('Draft for chat B');
      await tester.pumpAndSettle();
      expect(key.currentState!.currentText, 'Draft for chat B');
      expect(key.currentState!.hasFocus, isFalse);
      expect(tester.takeException(), isNull);
    },
  );
}
