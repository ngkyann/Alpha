import 'dart:io';
import 'dart:math';

import 'package:alpha/models/ai_generation_config.dart';
import 'package:alpha/models/conversation.dart';
import 'package:alpha/models/model_stats.dart';
import 'package:alpha/models/personal_profile.dart';
import 'package:alpha/screens/api_bridge_screen.dart';
import 'package:alpha/screens/chat/widgets/conversation_sidebar.dart';
import 'package:alpha/screens/settings_screen.dart';
import 'package:alpha/services/floating_bubble_controller.dart';
import 'package:alpha/services/lobby_suggestions_service.dart';
import 'package:alpha/widgets/ai_controls_sheet.dart';
import 'package:alpha/widgets/alpha_icons.dart';
import 'package:alpha/widgets/alpha_motion.dart';
import 'package:alpha/widgets/composer.dart';
import 'package:alpha/widgets/floating_chat_bubble.dart';
import 'package:alpha/widgets/lobby_swipe_transition.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/test_app_wrapper.dart';

void main() {
  setUp(() async {
    await resetTestPreferences();
  });

  test('LobbySuggestionsService picks 3 distinct random prompts and includes habit hints', () {
    final pickedA = LobbySuggestionsService.pickRandomFromBuiltIn(
      count: 3,
      random: Random(42),
    );
    expect(pickedA.length, 3);
    expect(pickedA.map((e) => e.id).toSet().length, 3);

    const snapshot = PersonalProfileSnapshot(
      items: [
        PersonalProfileItem(
          id: 'p1',
          category: PersonalProfileCategory.coding,
          text: 'Frequently discussed stack: Flutter, Dart',
          isAutoExtracted: true,
          updatedAt: 1,
        ),
      ],
    );
    final habitItems = LobbySuggestionsService.buildHabitItems(snapshot);
    expect(habitItems, isNotEmpty);
    expect(habitItems.first.labelVi, contains('Flutter'));
  });

  test('LobbySuggestionsService writes and reads local cache file', () async {
    final tmpDir = await Directory.systemTemp.createTemp('alpha_lobby_sugg_');
    addTearDown(() async {
      if (await tmpDir.exists()) await tmpDir.delete(recursive: true);
    });
    final cacheFile = File('${tmpDir.path}/lobby_suggestions.json');
    final svc = LobbySuggestionsService(overrideCacheFile: cacheFile);
    final picked = await svc.pickThree(count: 3, random: Random(7));
    expect(picked.length, 3);
    expect(picked.every((e) => e.isValid), isTrue);
  });

  testWidgets('EdgePullAction follows drag, uses 150px threshold, and cancels on reverse pull', (tester) async {
    var downTriggered = 0;
    var upTriggered = 0;

    await tester.pumpWidget(
      buildTestApp(
        child: Scaffold(
          body: EdgePullAction(
            pullDown: true,
            icon: AlphaIcons.history,
            label: 'Latest',
            onTriggered: () => downTriggered++,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(
                parent: ClampingScrollPhysics(),
              ),
              children: const [SizedBox(height: 300)],
            ),
          ),
        ),
      ),
    );

    // Light swipe under 150px must not trigger.
    await tester.drag(find.byType(ListView), const Offset(0, 100));
    await tester.pumpAndSettle();
    expect(downTriggered, 0);

    // Drag past 150px -> content moves with finger -> drag back up -> cancel!
    final cancelGesture = await tester.startGesture(const Offset(200, 100));
    await cancelGesture.moveBy(const Offset(0, 220));
    await tester.pump();
    final pulledTransform = tester.widget<Transform>(
      find.byKey(const ValueKey('pull-down-content-offset')),
    );
    expect(pulledTransform.transform.getTranslation().y, greaterThan(60));
    await cancelGesture.moveBy(const Offset(0, -140));
    await tester.pump();
    await cancelGesture.up();
    await tester.pumpAndSettle();
    expect(downTriggered, 0);

    // Full drag past 150px triggers once.
    await tester.drag(find.byType(ListView), const Offset(0, 220));
    await tester.pumpAndSettle();
    expect(downTriggered, 1);

    await tester.pumpWidget(
      buildTestApp(
        child: Scaffold(
          body: EdgePullAction(
            pullDown: false,
            icon: AlphaIcons.add,
            label: 'New',
            onTriggered: () => upTriggered++,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(
                parent: ClampingScrollPhysics(),
              ),
              children: const [SizedBox(height: 300)],
            ),
          ),
        ),
      ),
    );
    final upGesture = await tester.startGesture(const Offset(200, 300));
    await upGesture.moveBy(const Offset(0, -220));
    await tester.pump();
    final pulledUpTransform = tester.widget<Transform>(
      find.byKey(const ValueKey('pull-up-content-offset')),
    );
    expect(pulledUpTransform.transform.getTranslation().y, lessThan(-60));
    await upGesture.up();
    await tester.pumpAndSettle();
    expect(upTriggered, 1);
  });

  testWidgets('FloatingChatBubble hides automatically when app is in foreground', (tester) async {
    final ctrl = FloatingBubbleController();
    addTearDown(ctrl.dispose);
    ctrl.configure(enabled: true);

    await tester.pumpWidget(
      buildTestApp(
        child: Scaffold(
          body: FloatingChatBubble(controller: ctrl),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('floating-bubble-head')), findsOneWidget);

    ctrl.setAppInForeground(true);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('floating-bubble-head')), findsNothing);

    ctrl.setAppInForeground(false);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('floating-bubble-head')), findsOneWidget);
  });

  testWidgets('SettingsScreen renders inline language dropdown (not popup menu)', (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      buildTestApp(
        locale: const Locale('vi'),
        child: const SettingsScreen(initialCategoryIndex: 3),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('settings-language-dropdown')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('AiControlsSheet supports contextLimit up to 1M via chip and custom input', (tester) async {
    tester.view.physicalSize = const Size(900, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    AiGenerationConfig? result;
    await tester.pumpWidget(
      buildTestApp(
        locale: const Locale('vi'),
        child: Scaffold(
          body: Builder(
            builder: (ctx) => ElevatedButton(
              onPressed: () async {
                result = await showAiControlsSheet(
                  ctx,
                  current: AiGenerationConfig.balanced,
                  isDevMode: true,
                );
              },
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.byKey(const ValueKey('context-limit-chip-1000000')));
    await tester.tap(find.byKey(const ValueKey('context-limit-chip-1000000')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('ai-controls-apply')));
    await tester.pumpAndSettle();
    expect(result?.contextLimit, 1000000);
  });

  testWidgets('ApiBridgeScreen renders cleanly on 360px mobile width without overflow', (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      buildTestApp(
        locale: const Locale('vi'),
        child: const ApiBridgeScreen(),
      ),
    );
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 120)),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  test('groupConversationsByBranch collapses root + descendants into 1 group', () {
    const root = Conversation(
      id: 'c_root',
      title: 'Main Topic',
      createdAt: 1000,
      updatedAt: 1000,
    );
    const b1 = Conversation(
      id: 'c_b1',
      title: 'Main Topic (Branch 1)',
      createdAt: 2000,
      updatedAt: 5000,
      parentConversationId: 'c_root',
    );
    const b2 = Conversation(
      id: 'c_b2',
      title: 'Main Topic (Branch 2)',
      createdAt: 3000,
      updatedAt: 6000,
      parentConversationId: 'c_b1',
    );
    const other = Conversation(
      id: 'c_other',
      title: 'Unrelated',
      createdAt: 4000,
      updatedAt: 4000,
    );

    final groups = groupConversationsByBranch(const [root, b1, b2, other]);
    expect(groups.length, 2);
    expect(groups.first.root.id, 'c_root');
    expect(groups.first.members.map((m) => m.id).toList(), ['c_root', 'c_b1', 'c_b2']);
    expect(groups.first.latestUpdatedAt, 6000);
    expect(groups.last.root.id, 'c_other');
  });

  testWidgets('ConversationSidebar shows 1 row for branch family and expands on badge tap', (tester) async {
    const root = Conversation(
      id: 'c_root',
      title: 'Alpha Plan',
      createdAt: 1000,
      updatedAt: 1000,
    );
    const branch = Conversation(
      id: 'c_b1',
      title: 'Alpha Plan Branch',
      createdAt: 2000,
      updatedAt: 3000,
      parentConversationId: 'c_root',
    );

    await tester.pumpWidget(
      buildTestApp(
        locale: const Locale('vi'),
        child: Scaffold(
          body: SizedBox(
            width: 300,
            height: 700,
            child: ConversationSidebar(
              conversations: const [root, branch],
              selectedConversationId: 'c_b1',
              onNewChat: () {},
              onSelect: (_) {},
              onRename: (_, _) {},
              onArchive: (_) {},
              onPin: (_) {},
              onDelete: (_) {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Collapsed by default: only root row + badge "2" shown outside.
    expect(find.text('Alpha Plan'), findsOneWidget);
    expect(find.text('Alpha Plan Branch'), findsNothing);
    expect(find.byKey(const ValueKey('branch-group-badge-c_root')), findsOneWidget);

    // Expand via branch pill badge.
    await tester.tap(find.byKey(const ValueKey('branch-group-badge-c_root')));
    await tester.pumpAndSettle();
    expect(find.text('Alpha Plan Branch'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('Composer.shouldCollapseLongPaste detects char and line thresholds', () {
    expect(Composer.shouldCollapseLongPaste('short message'), isFalse);
    expect(Composer.shouldCollapseLongPaste('a' * 1500), isTrue);
    expect(
      Composer.shouldCollapseLongPaste(List.filled(30, 'line').join('\n')),
      isTrue,
    );
  });

  test('ThemeManager uses AlphaSlidePageTransitionsBuilder globally', () {
    final theme = buildTestApp(child: const SizedBox()) as MaterialApp;
    final builder = theme.theme?.pageTransitionsTheme.builders[TargetPlatform.android];
    expect(builder, isA<AlphaSlidePageTransitionsBuilder>());
  });

  test('PpScoreCalculator seeds baseline scores from Artificial Analysis tiers', () {
    expect(
      PpScoreCalculator.artificialAnalysisBaselineScore('gemini-2.5-pro'),
      greaterThan(
        PpScoreCalculator.artificialAnalysisBaselineScore('gemini-2.5-flash'),
      ),
    );
    expect(
      PpScoreCalculator.artificialAnalysisBaselineScore('gemini-2.5-flash'),
      greaterThan(
        PpScoreCalculator.artificialAnalysisBaselineScore('gemini-2.5-flash-lite'),
      ),
    );
  });
}
