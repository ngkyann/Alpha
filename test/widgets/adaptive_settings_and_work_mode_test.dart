import 'dart:io';

import 'package:alpha/screens/chat/chat_screen.dart';
import 'package:alpha/screens/settings_screen.dart';
import 'package:alpha/services/database_service.dart';
import 'package:alpha/widgets/alpha_icons.dart';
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
    tempDir = await Directory.systemTemp.createTemp('alpha_phase7_');
    await DatabaseService.configureForTest(p.join(tempDir.path, 'phase7.db'));
  });

  tearDown(() async {
    await DatabaseService.resetForTest();
    if (await tempDir.exists()) {
      try {
        await tempDir.delete(recursive: true);
      } on FileSystemException {
        // Ignore transient Windows lock.
      }
    }
  });

  testWidgets(
    'FR-7.1 & FR-7.2: Phone TopBar hides Settings & theme toggle; Sidebar hosts Settings at bottom without Stats/API Bridge',
    (tester) async {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(buildTestApp(child: const ChatScreen()));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 120)),
      );
      await tester.pumpAndSettle();

      // TopBar on compact phone must NOT contain Settings icon or quick theme icon.
      expect(
        find.descendant(
          of: find.byType(AppBar),
          matching: find.byWidgetPredicate(
            (w) => w is AlphaIcon && w.glyph == AlphaIcons.settings,
          ),
        ),
        findsNothing,
      );
      expect(
        find.descendant(
          of: find.byType(AppBar),
          matching: find.byWidgetPredicate(
            (w) => w is AlphaIcon && w.glyph == AlphaIcons.themeSystem,
          ),
        ),
        findsNothing,
      );

      // Open drawer -> Settings at bottom; Stats & Local API Gateway removed.
      await tester.tap(
        find.byWidgetPredicate(
          (w) => w is AlphaIcon && w.glyph == AlphaIcons.menu,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('sidebar-settings-btn')), findsOneWidget);
      expect(find.text('Model Analytics'), findsNothing);
      expect(find.text('Local API Gateway'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'FR-7.0 & FR-7.3: Settings vertical drill-down gates Dev-only sections and reveals them in Dev Mode',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(buildTestApp(child: const SettingsScreen()));
      await tester.pumpAndSettle();

      // Chat Mode default hides Model Analytics & Local API Gateway.
      expect(find.byKey(const ValueKey('settings-nav-workmode')), findsOneWidget);
      expect(find.byKey(const ValueKey('settings-nav-account')), findsOneWidget);
      expect(find.byKey(const ValueKey('settings-nav-shortcuts')), findsOneWidget);
      expect(find.text('Shortcuts'), findsOneWidget);
      expect(find.byKey(const ValueKey('settings-nav-stats')), findsNothing);
      expect(find.byKey(const ValueKey('settings-nav-api-bridge')), findsNothing);

      // Switch to Advance Mode -> both Advance-only entries appear immediately.
      await tester.tap(find.byKey(const ValueKey('settings-nav-workmode')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Advance').first);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('settings-nav-stats')), findsOneWidget);
      expect(find.byKey(const ValueKey('settings-nav-api-bridge')), findsOneWidget);

      // AI & Memory shows Dev-only Key Tier Routing & Rotation Strategy.
      await tester.tap(find.byKey(const ValueKey('settings-nav-ai')));
      await tester.pumpAndSettle();
      expect(find.text('Key Tier Routing'), findsOneWidget);
      expect(find.text('Key & Model Rotation Strategy'), findsOneWidget);
      expect(find.byKey(const ValueKey('local-ai-model-card')), findsOneWidget);

      // Policies exposes Source-Available GitHub link.
      await tester.tap(find.byKey(const ValueKey('settings-nav-policies')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('settings-source-repo-tile')), findsOneWidget);
      expect(find.text('https://github.com/ngkyann/Alpha'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
