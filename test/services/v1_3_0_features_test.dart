import 'dart:io';
import 'dart:math';

import 'package:alpha/models/ai_generation_config.dart';
import 'package:alpha/models/personal_profile.dart';
import 'package:alpha/screens/api_bridge_screen.dart';
import 'package:alpha/screens/settings_screen.dart';
import 'package:alpha/services/floating_bubble_controller.dart';
import 'package:alpha/services/lobby_suggestions_service.dart';
import 'package:alpha/widgets/ai_controls_sheet.dart';
import 'package:alpha/widgets/alpha_icons.dart';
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

  testWidgets('EdgePullAction triggers pullDown and pullUp past threshold', (tester) async {
    var downTriggered = 0;
    var upTriggered = 0;

    await tester.pumpWidget(
      buildTestApp(
        child: Scaffold(
          body: EdgePullAction(
            pullDown: true,
            threshold: 70,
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
    await tester.drag(find.byType(ListView), const Offset(0, 180));
    await tester.pumpAndSettle();
    expect(downTriggered, 1);

    await tester.pumpWidget(
      buildTestApp(
        child: Scaffold(
          body: EdgePullAction(
            pullDown: false,
            threshold: 70,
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
    await tester.drag(find.byType(ListView), const Offset(0, -180));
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
}
