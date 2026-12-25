import 'dart:convert';

import 'package:alpha/core/constants.dart';
import 'package:alpha/models/personal_profile.dart';
import 'package:alpha/screens/model_stats_screen.dart';
import 'package:alpha/screens/settings_screen.dart';
import 'package:alpha/services/custom_shortcuts_service.dart';
import 'package:alpha/services/floating_bubble_controller.dart';
import 'package:alpha/services/personal_profile_service.dart';
import 'package:alpha/widgets/composer.dart';
import 'package:alpha/widgets/personal_profile_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/test_app_wrapper.dart';

void main() {
  setUp(() async {
    await resetTestPreferences();
  });

  test('CustomShortcutsService migrates legacy /fix,/spec,/translate to v1.2.1 defaults', () async {
    SharedPreferences.setMockInitialValues({
      PreferenceKeys.customPromptShortcuts: jsonEncode([
        const PromptShortcut(
          id: 'builtin_summary',
          trigger: '/summarize',
          title: 'Summarize',
          template: 'old',
          isBuiltIn: true,
        ).toJson(),
        const PromptShortcut(
          id: 'builtin_fix',
          trigger: '/fix',
          title: 'Fix Code',
          template: 'fix',
          isBuiltIn: true,
        ).toJson(),
        const PromptShortcut(
          id: 'builtin_spec',
          trigger: '/spec',
          title: 'Spec',
          template: 'spec',
          isBuiltIn: true,
        ).toJson(),
        const PromptShortcut(
          id: 'builtin_translate',
          trigger: '/translate',
          title: 'Translate',
          template: 'tr',
          isBuiltIn: true,
        ).toJson(),
      ]),
    });

    final loaded = await CustomShortcutsService().loadShortcuts();
    final triggers = loaded.map((s) => s.trigger).toSet();
    expect(triggers, containsAll(['/summarize', '/plan', '/memory', '/explain']));
    expect(triggers.contains('/fix'), isFalse);
    expect(triggers.contains('/spec'), isFalse);
    expect(triggers.contains('/translate'), isFalse);
  });

  test('FloatingBubbleController enforces Temp Chat on lobby/wake-word and preserves active chat', () {
    final ctrl = FloatingBubbleController();
    addTearDown(ctrl.dispose);

    // Case 1a: lobby -> temp chat.
    ctrl.setConversationContext(
      conversationId: null,
      isTemporaryChat: false,
      title: 'Ignored',
    );
    expect(ctrl.activeConversationId, isNull);
    expect(ctrl.isTemporaryChat, isTrue);

    // Case 2: active non-temp conversation -> keeps conversationId.
    ctrl.setConversationContext(
      conversationId: 'conv_42',
      isTemporaryChat: false,
      title: 'Dart Architecture',
    );
    expect(ctrl.activeConversationId, 'conv_42');
    expect(ctrl.isTemporaryChat, isFalse);
    expect(ctrl.activeTitle, 'Dart Architecture');

    // Case 1b: wake word -> always resets to temp chat.
    ctrl.openFromWakeWord();
    expect(ctrl.activeConversationId, isNull);
    expect(ctrl.isTemporaryChat, isTrue);
    expect(ctrl.state, BubbleVisualState.expanded);
  });

  test('PersonalProfileService.displayText localizes auto-extracted habits cleanly in Vietnamese', () {
    const habit = PersonalProfileItem(
      id: 'h1',
      category: PersonalProfileCategory.habits,
      text: 'Most active around 20:00–21:00',
      isAutoExtracted: true,
      updatedAt: 0,
    );
    expect(
      PersonalProfileService.displayText(habit, isVi: true),
      'Hoạt động nhiều nhất khoảng 20:00–21:00',
    );
    expect(
      PersonalProfileService.displayText(habit, isVi: false),
      'Most active around 20:00–21:00',
    );
  });

  testWidgets('PersonalProfileCard hides explanatory subtitles and fits 360x780 mobile cleanly', (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      buildTestApp(
        locale: const Locale('vi'),
        child: const Scaffold(
          body: SingleChildScrollView(child: PersonalProfileCard()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Hồ sơ cá nhân'), findsOneWidget);
    expect(find.textContaining('Trích xuất 100% cục bộ'), findsNothing);
    expect(find.textContaining('Mặc định tắt'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Composer.setText does not steal focus by default and /memory populates memoryNote', (tester) async {
    ComposerSubmission? submitted;
    final key = GlobalKey<ComposerState>();
    final shortcuts = await CustomShortcutsService().loadShortcuts();

    await tester.pumpWidget(
      buildTestApp(
        locale: const Locale('vi'),
        child: Scaffold(
          body: Column(
            children: [
              const Expanded(child: SizedBox()),
              Composer(
                key: key,
                promptShortcuts: shortcuts,
                onSend: (s) => submitted = s,
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    key.currentState!.setText('/memory I prefer Dart');
    await tester.pumpAndSettle();
    expect(key.currentState!.hasFocus, isFalse);

    await tester.tap(find.byKey(const ValueKey('composer-send-btn')));
    await tester.pumpAndSettle();
    expect(submitted?.memoryNote, 'I prefer Dart');
  });

  testWidgets('ModelStatsScreen switches intents without resetting to full-screen spinner', (tester) async {
    await tester.pumpWidget(
      buildTestApp(
        locale: const Locale('vi'),
        child: const ModelStatsScreen(),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey('model-stats-local-orchestrator-card')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('model-stats-intent-override-dropdown')),
      findsOneWidget,
    );

    await tester.tap(find.text('Lập trình').first);
    await tester.pump();
    // Must keep the card & list visible rather than flashing back to full-screen loading.
    expect(
      find.byKey(const ValueKey('model-stats-local-orchestrator-card')),
      findsOneWidget,
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('SettingsScreen mobile hub preserves scroll position when returning from Theme', (tester) async {
    tester.view.physicalSize = const Size(360, 560);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      buildTestApp(
        locale: const Locale('vi'),
        child: const SettingsScreen(),
      ),
    );
    await tester.pumpAndSettle();

    final hubFinder = find.byKey(const ValueKey('settings-hub-menu'));
    final scrollable = tester.state<ScrollableState>(
      find.descendant(of: hubFinder, matching: find.byType(Scrollable)),
    );
    scrollable.position.jumpTo(scrollable.position.maxScrollExtent);
    await tester.pumpAndSettle();
    final offsetBefore = scrollable.position.pixels;
    expect(offsetBefore, greaterThan(50));

    await tester.tap(find.byKey(const ValueKey('settings-nav-theme')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('settings-cat-appearance')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('settings-back-btn')));
    await tester.pumpAndSettle();

    final restoredScrollable = tester.state<ScrollableState>(
      find.descendant(of: hubFinder, matching: find.byType(Scrollable)),
    );
    expect(restoredScrollable.position.pixels, closeTo(offsetBefore, 4.0));
  });
}
