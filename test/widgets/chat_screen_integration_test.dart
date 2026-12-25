import 'dart:io';

import 'package:alpha/models/conversation.dart';
import 'package:alpha/screens/chat/chat_screen.dart';
import 'package:alpha/screens/chat/widgets/conversation_sidebar.dart';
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
    tempDir = await Directory.systemTemp.createTemp('alpha_chat_screen_test_');
    await DatabaseService.configureForTest(p.join(tempDir.path, 'chat.db'));
  });

  tearDown(() async {
    await DatabaseService.resetForTest();
    if (await tempDir.exists()) {
      try {
        await tempDir.delete(recursive: true);
      } on FileSystemException {
        // Ignore transient Windows SQLite isolate lock during test teardown.
      }
    }
  });

  testWidgets('ConversationSidebar groups pinned, today, last 7 days, and older', (
    tester,
  ) async {
    final now = DateTime.now();
    final conversations = [
      Conversation(
        id: '1',
        title: 'Pinned Note',
        createdAt: now.millisecondsSinceEpoch,
        updatedAt: now.millisecondsSinceEpoch,
        isPinned: true,
      ),
      Conversation(
        id: '2',
        title: 'Today Chat',
        createdAt: now.millisecondsSinceEpoch,
        updatedAt: now.millisecondsSinceEpoch,
      ),
      Conversation(
        id: '3',
        title: 'Week Chat',
        createdAt: now.subtract(const Duration(days: 3)).millisecondsSinceEpoch,
        updatedAt: now.subtract(const Duration(days: 3)).millisecondsSinceEpoch,
      ),
      Conversation(
        id: '4',
        title: 'Old Chat',
        createdAt: now.subtract(const Duration(days: 20)).millisecondsSinceEpoch,
        updatedAt: now.subtract(const Duration(days: 20)).millisecondsSinceEpoch,
      ),
    ];

    await tester.pumpWidget(
      buildTestApp(
        child: SizedBox(
          width: 300,
          height: 700,
          child: ConversationSidebar(
            conversations: conversations,
            selectedConversationId: '2',
            onNewChat: () {},
            onSelect: (_) {},
            onRename: (_, _) {},
            onArchive: (_) {},
            onPin: (_) {},
            onDelete: (_) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Pinned'), findsOneWidget);
    expect(find.text('Today'), findsOneWidget);
    expect(find.text('Previous 7 Days'), findsOneWidget);
    expect(find.text('Older'), findsOneWidget);
  });

  testWidgets('ChatScreen mounts cleanly on phone and desktop viewports', (
    tester,
  ) async {
    for (final size in const [Size(390, 844), Size(1440, 900)]) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;

      await tester.pumpWidget(buildTestApp(child: const ChatScreen()));
      await tester.pumpAndSettle();

      final greeting = tester.widget<Text>(
        find.byKey(const ValueKey('lobby-greeting-title')),
      );
      expect((greeting.data ?? '').trim(), isNotEmpty);
      expect(find.text('Add API Key'), findsWidgets);
    }

    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
}
