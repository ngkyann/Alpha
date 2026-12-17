import 'dart:io';

import 'package:alpha/models/chat_message.dart';
import 'package:alpha/services/database_service.dart';
import 'package:alpha/services/settings_service.dart';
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
    tempDir = await Directory.systemTemp.createTemp('alpha_auto_branch_');
    await DatabaseService.configureForTest(
      p.join(tempDir.path, 'auto_branch.db'),
    );
  });

  tearDown(() async {
    await DatabaseService.resetForTest();
    if (await tempDir.exists()) {
      try {
        await tempDir.delete(recursive: true);
      } on FileSystemException {
        // Ignore transient Windows file lock.
      }
    }
  });

  test('Auto-Branch and Auto-Recall toggle independently across all 4 combinations', () async {
    final settings = SettingsService();

    // Defaults: Auto-Recall ON, Auto-Branch OFF.
    expect(await settings.getAutoRecallEnabled(), isTrue);
    expect(await settings.getAutoBranchEnabled(), isFalse);

    // Mode 2: Version Branching (Auto-Branch ON, Auto-Recall OFF).
    await settings.saveAutoBranchEnabled(true);
    await settings.saveAutoRecallEnabled(false);
    expect(await settings.getAutoBranchEnabled(), isTrue);
    expect(await settings.getAutoRecallEnabled(), isFalse);

    // Mode 3: A/B Testing (Auto-Branch ON, Auto-Recall ON).
    await settings.saveAutoRecallEnabled(true);
    expect(await settings.getAutoBranchEnabled(), isTrue);
    expect(await settings.getAutoRecallEnabled(), isTrue);

    // Both OFF.
    await settings.saveAutoBranchEnabled(false);
    await settings.saveAutoRecallEnabled(false);
    expect(await settings.getAutoBranchEnabled(), isFalse);
    expect(await settings.getAutoRecallEnabled(), isFalse);
  });

  test('Manual extract-from-here branching coexists with sibling Auto-Branch A/B forks', () async {
    final db = DatabaseService();
    final main = await db.createConversation(title: 'Coexistence Thread');
    final u1 = ChatMessage(role: ChatRole.user, content: 'Initial prompt');
    final a1 = ChatMessage(role: ChatRole.assistant, content: 'Initial answer');
    final u2 = ChatMessage(role: ChatRole.user, content: 'Second prompt');
    final a2 = ChatMessage(role: ChatRole.assistant, content: 'Second answer');
    await db.saveMessage(u1, conversationId: main.id);
    await db.saveMessage(a1, conversationId: main.id);
    await db.saveMessage(u2, conversationId: main.id);
    await db.saveMessage(a2, conversationId: main.id);

    final msgs = await db.getMessages(main.id);

    // Manual "extract from message" at a2.
    final manualBranch = await db.createConversationBranch(
      source: main,
      upToMessageId: a2.id,
      sourceMessages: msgs,
      branchTitle: 'Coexistence Thread • Branch 1',
    );
    expect((await db.getMessages(manualBranch.id)).length, 4);

    // Prompt revision Auto-Branch at u1 -> sibling Branch 2 with replaced prompt.
    final promptBranch = await db.createConversationBranch(
      source: main,
      upToMessageId: u1.id,
      sourceMessages: msgs,
      branchTitle: 'Coexistence Thread • Branch 2',
      replaceCutoffMessage: u1.copyWith(content: 'Revised prompt A/B'),
      parentConversationIdOverride: main.id,
    );
    final promptMsgs = await db.getMessages(promptBranch.id);
    expect(promptMsgs.map((m) => m.content), ['Revised prompt A/B']);

    final family = await db.getRelatedBranches(promptBranch);
    expect(family.map((c) => c.id), [main.id, manualBranch.id, promptBranch.id]);
  });
}
