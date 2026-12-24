import 'dart:io';

import 'package:alpha/app.dart';
import 'package:alpha/core/locale_manager.dart';
import 'package:alpha/core/theme_manager.dart';
import 'package:alpha/screens/settings_screen.dart';
import 'package:alpha/services/database_service.dart';
import 'package:alpha/services/keyboard_shortcuts_service.dart';
import 'package:alpha/services/settings_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../helpers/test_app_wrapper.dart';

Future<void> _sendCtrlCombo(WidgetTester tester, LogicalKeyboardKey key) async {
  await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
  await tester.sendKeyDownEvent(key);
  await tester.sendKeyUpEvent(key);
  await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
  await tester.pumpAndSettle();
}

Future<void> _sendEsc(WidgetTester tester) async {
  await tester.sendKeyDownEvent(LogicalKeyboardKey.escape);
  await tester.sendKeyUpEvent(LogicalKeyboardKey.escape);
  await tester.pumpAndSettle();
}

void main() {
  late Directory tempDir;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    await resetTestPreferences();
    await LocaleManager().setLocale(const Locale('en'));
    await ThemeManager().setTheme(AppThemeMode.light);
    tempDir = await Directory.systemTemp.createTemp('alpha_palette_');
    await DatabaseService.configureForTest(p.join(tempDir.path, 'test.db'));
  });

  tearDown(() async {
    await DatabaseService.resetForTest();
    if (await tempDir.exists()) {
      try {
        await tempDir.delete(recursive: true);
      } on FileSystemException {
        // Ignore transient Windows SQLite lock.
      }
    }
  });

  testWidgets(
    'Ctrl+K opens palette globally, toggles Auto-Recall live, shows Help, and Esc prioritizes closing pages before sidebar',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.runAsync(() => DatabaseService().database);
      await tester.pumpWidget(const Alpha());
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 250)),
      );
      await tester.pumpAndSettle();

      // Open Command Palette via Ctrl+K on main chat screen.
      await _sendCtrlCombo(tester, LogicalKeyboardKey.keyK);
      expect(
        find.byKey(const ValueKey('command-palette-dialog')),
        findsOneWidget,
      );

      // Search "auto-recall" and toggle the inline Switch directly.
      await tester.enterText(
        find.byKey(const ValueKey('command-palette-input')),
        'auto-recall',
      );
      await tester.pumpAndSettle();
      final recallSwitch = find.byKey(
        const ValueKey('palette-switch-auto-recall'),
      );
      expect(recallSwitch, findsOneWidget);
      expect(await SettingsService().getAutoRecallEnabled(), isTrue);

      await tester.tap(recallSwitch);
      await tester.pumpAndSettle();
      expect(await SettingsService().getAutoRecallEnabled(), isFalse);

      // Open Help directory inside the palette.
      await tester.tap(find.byKey(const ValueKey('command-palette-help-btn')));
      await tester.pumpAndSettle();
      expect(find.text('PAGES'), findsOneWidget);
      expect(find.text('QUICK SETTINGS'), findsOneWidget);
      expect(find.text('ACTIONS'), findsOneWidget);
      expect(find.text('ACTIVE KEYBOARD SHORTCUTS'), findsOneWidget);

      // Esc closes the Command Palette first (does not break ChatScreen).
      await _sendEsc(tester);
      expect(
        find.byKey(const ValueKey('command-palette-dialog')),
        findsNothing,
      );

      // Navigate into Settings via Command Palette (Ctrl+K -> "Settings").
      await _sendCtrlCombo(tester, LogicalKeyboardKey.keyK);
      await tester.enterText(
        find.byKey(const ValueKey('command-palette-input')),
        'settings ai',
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Settings → AI & Memory'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 150)),
      );
      await tester.pumpAndSettle();
      expect(find.byType(SettingsScreen), findsOneWidget);

      // Verify Ctrl+K ALSO works globally while inside SettingsScreen.
      await _sendCtrlCombo(tester, LogicalKeyboardKey.keyK);
      expect(
        find.byKey(const ValueKey('command-palette-dialog')),
        findsOneWidget,
      );
      // Esc #1 closes palette, keeping SettingsScreen open.
      await _sendEsc(tester);
      expect(
        find.byKey(const ValueKey('command-palette-dialog')),
        findsNothing,
      );
      expect(find.byType(SettingsScreen), findsOneWidget);

      // Esc #2 closes SettingsScreen and returns to ChatScreen.
      await _sendEsc(tester);
      expect(find.byType(SettingsScreen), findsNothing);

      // Rebinding sidebar away from Esc must NOT affect Esc closing inner pages.
      final shortcuts = KeyboardShortcutsService.defaultMap();
      shortcuts['sidebar'] = 'Ctrl + Shift + S';
      await KeyboardShortcutsService().save(shortcuts);
      await tester.pumpAndSettle();

      await _sendCtrlCombo(tester, LogicalKeyboardKey.keyK);
      await tester.enterText(
        find.byKey(const ValueKey('command-palette-input')),
        'settings shortcuts',
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Settings → Shortcuts'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 150)),
      );
      await tester.pumpAndSettle();
      expect(find.byType(SettingsScreen), findsOneWidget);

      await _sendEsc(tester);
      expect(find.byType(SettingsScreen), findsNothing);
      expect(tester.takeException(), isNull);

      // Flush sqflite_common_ffi's 10s FakeAsync lock-warning watchdog timer.
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 200)),
      );
      await tester.pump(const Duration(seconds: 11));
    },
  );

  testWidgets('Command Palette renders without overflow on 360x780 phone', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.runAsync(() => DatabaseService().database);
    await tester.pumpWidget(const Alpha());
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 250)),
    );
    await tester.pumpAndSettle();

    await _sendCtrlCombo(tester, LogicalKeyboardKey.keyK);
    expect(
      find.byKey(const ValueKey('command-palette-dialog')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);

    await _sendEsc(tester);
    expect(find.byKey(const ValueKey('command-palette-dialog')), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
