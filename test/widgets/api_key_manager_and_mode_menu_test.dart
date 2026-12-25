import 'dart:io';

import 'package:alpha/models/ai_provider_preset.dart';
import 'package:alpha/models/api_key_account.dart';
import 'package:alpha/screens/chat/chat_screen.dart';
import 'package:alpha/services/api_key_pool_service.dart';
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
    tempDir = await Directory.systemTemp.createTemp('alpha_key_mgr_');
    await DatabaseService.configureForTest(p.join(tempDir.path, 'km.db'));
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

  testWidgets('Lobby Add API Key opens editor directly; top-left pill opens API Key Manager; more menu merges modes into Select Mode', (
    tester,
  ) async {
    final pool = ApiKeyPoolService();
    await pool.saveAccounts(const [
      ApiKeyAccount(
        id: 'k1',
        providerId: ProviderRegistry.googleId,
        label: 'Primary Gemini',
        apiKey: 'AIzaSyTestKey123456',
        enabled: true,
        priority: 0,
      ),
      ApiKeyAccount(
        id: 'k2',
        providerId: ProviderRegistry.openrouterId,
        label: 'Backup OR',
        apiKey: 'sk-or-v1-test-abcdef',
        enabled: false,
        priority: 1,
      ),
    ]);

    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(buildTestApp(child: const ChatScreen()));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 150)),
    );
    await tester.pumpAndSettle();

    // 1. Top-left pill reads API Key Manager (1/2) and toggles keys individually.
    expect(find.text('API Key Manager (1/2)'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('topbar-api-key-manager-btn')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('api-key-manager-dialog')), findsOneWidget);
    expect(find.textContaining('Primary Gemini'), findsOneWidget);
    expect(find.textContaining('Backup OR'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('key-manager-switch-k2')));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 80)),
    );
    await tester.pumpAndSettle();
    final updated = await pool.loadAccounts();
    expect(updated.firstWhere((a) => a.id == 'k2').enabled, isTrue);

    // Close manager and verify pill count updated to (2/2).
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    expect(find.text('API Key Manager (2/2)'), findsOneWidget);

    // 2. More menu merges Auto/Manual/Local into single Select Mode item.
    await tester.tap(find.byKey(const ValueKey('chat-more-menu')));
    await tester.pumpAndSettle();
    expect(find.text('Auto Mode'), findsNothing);
    expect(find.text('Manual Mode'), findsNothing);
    expect(find.byKey(const ValueKey('menu-select-mode')), findsOneWidget);
    expect(find.text('Select Mode'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('menu-select-mode')));
    await tester.pumpAndSettle();
    expect(find.text('Select AI Model'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
  });

  testWidgets('Lobby Add API Key button opens API Key Editor directly without opening Settings', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(buildTestApp(child: const ChatScreen()));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 150)),
    );
    await tester.pumpAndSettle();

    expect(find.text('API Key Manager'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('lobby-add-api-key-btn')));
    await tester.pumpAndSettle();

    // Opens editor dialog directly (NOT embedded Settings pane).
    expect(find.byKey(const ValueKey('embedded-settings-pane')), findsNothing);
    expect(find.text('Add API Key'), findsWidgets);
    expect(find.byType(AlertDialog), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
  });
}
