import 'dart:io';

import 'package:alpha/screens/api_bridge_screen.dart';
import 'package:alpha/screens/model_stats_screen.dart';
import 'package:alpha/screens/settings_screen.dart';
import 'package:alpha/screens/skills_hub_screen.dart';
import 'package:alpha/services/database_service.dart';
import 'package:flutter/material.dart';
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
    tempDir = await Directory.systemTemp.createTemp('alpha_m2_ui_test_');
    await DatabaseService.configureForTest(p.join(tempDir.path, 'ui.db'));
  });

  tearDown(() async {
    await DatabaseService.resetForTest();
    await Future<void>.delayed(const Duration(milliseconds: 50));
    if (await tempDir.exists()) {
      try {
        await tempDir.delete(recursive: true);
      } on FileSystemException {
        // Ignore transient Windows SQLite FFI file lock during test cleanup.
      }
    }
  });

  testWidgets('Settings hides onboarding guide for providers that already have an API key and opens Policies', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(buildTestApp(child: const SettingsScreen()));
    await tester.pumpAndSettle();

    // Stage 1 Hub opens first; tap API Keys to enter Stage 2 split detail view.
    expect(find.byKey(const ValueKey('settings-hub-menu')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('settings-nav-keys')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('settings-split-detail')), findsOneWidget);

    // Google Gemini missing guide entry is visible initially in vertical list.
    expect(find.text('Google Gemini'), findsOneWidget);

    // Add a Google Gemini key.
    await tester.tap(find.text('Add API Key'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'API Key'),
      'AIzaSyDemoKey123456',
    );
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    // Google Gemini now renders as configured provider group card while OpenRouter remains in missing list.
    expect(find.text('OpenRouter'), findsOneWidget);
    expect(find.text('Slot 1 • General'), findsOneWidget);

    // Open Policies tab in vertical drill-down Settings.
    await tester.tap(find.byKey(const ValueKey('settings-nav-policies')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Source-Available'), findsWidgets);
    expect(find.text('https://github.com/ngkyann/Alpha'), findsOneWidget);
    await tester.tap(find.text('Privacy Policy'));
    await tester.pumpAndSettle();
    expect(find.textContaining('100% Local-First Storage Architecture'), findsOneWidget);
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
  });

  Future<void> pumpUntilLoaded(WidgetTester tester) async {
    for (var i = 0; i < 40; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump();
      if (find.byType(CircularProgressIndicator).evaluate().isEmpty) {
        break;
      }
    }
    await tester.pumpAndSettle();
  }

  testWidgets('ModelStatsScreen, SkillsHubScreen, and ApiBridgeScreen render cleanly', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(buildTestApp(child: const ModelStatsScreen()));
    await pumpUntilLoaded(tester);
    expect(find.text('Model Analytics'), findsOneWidget);

    await tester.pumpWidget(buildTestApp(child: const SkillsHubScreen()));
    await pumpUntilLoaded(tester);
    expect(find.text('find-skills'), findsOneWidget);
    expect(find.byKey(const ValueKey('skills-import-btn')), findsOneWidget);
    expect(find.byKey(const ValueKey('skills-export-btn')), findsOneWidget);

    await tester.tap(find.text('Find Skills'));
    await tester.pumpAndSettle();
    expect(find.text('spec-kit'), findsOneWidget);
    expect(find.text('ai-memory'), findsOneWidget);
    expect(find.text('graphify'), findsOneWidget);

    await tester.pumpWidget(buildTestApp(child: const ApiBridgeScreen()));
    await pumpUntilLoaded(tester);
    expect(find.text('Local API Gateway & Web Bridge'), findsOneWidget);
    expect(find.text('Integration Snippets'), findsOneWidget);

    // Unmount active screens before tearDown closes SQLite handles.
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
  });
}
