import 'dart:io';

import 'package:alpha/models/chat_message.dart';
import 'package:alpha/services/conversation_json_service.dart';
import 'package:alpha/services/database_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  late Directory tempDir;
  late DatabaseService db;
  late ConversationJsonService jsonService;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('alpha_branch_json_test_');
    await DatabaseService.configureForTest(p.join(tempDir.path, 'test.db'));
    db = DatabaseService();
    jsonService = ConversationJsonService(databaseService: db);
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

  test('DeepSeek-style branching copies history up to cutoff and links siblings', () async {
    final root = await db.createConversation(title: 'Root Thread');
    final u1 = ChatMessage(role: ChatRole.user, content: 'Approach A vs B?');
    final a1 = ChatMessage(
      role: ChatRole.assistant,
      content: 'Here is A and B.',
      parentId: u1.id,
      modelLabel: 'Gemini • gemini-2.5-flash',
    );
    final u2 = ChatMessage(
      role: ChatRole.user,
      content: 'Let us explore A',
      parentId: a1.id,
    );
    final a2 = ChatMessage(
      role: ChatRole.assistant,
      content: 'Details of A...',
      parentId: u2.id,
    );
    await db.saveMessages([u1, a1, u2, a2], conversationId: root.id);

    // Branch right from assistant turn a1 (excludes u2/a2).
    final branch = await db.createConversationBranch(
      source: root,
      upToMessageId: a1.id,
      sourceMessages: [u1, a1, u2, a2],
      branchTitle: 'Root Thread • Branch 1',
    );

    expect(branch.isBranch, isTrue);
    expect(branch.parentConversationId, root.id);

    final branchMsgs = await db.getMessages(branch.id);
    expect(branchMsgs.length, 2);
    expect(branchMsgs[0].content, 'Approach A vs B?');
    expect(branchMsgs[1].content, 'Here is A and B.');
    expect(branchMsgs[1].modelLabel, 'Gemini • gemini-2.5-flash');

    final related = await db.getRelatedBranches(branch);
    expect(related.map((c) => c.id), containsAll([root.id, branch.id]));
  });

  test('ConversationJsonService exports and re-imports single/branched JSON cleanly', () async {
    final root = await db.createConversation(title: 'Architecture Notes');
    final m1 = ChatMessage(role: ChatRole.user, content: 'Draft spec');
    final m2 = ChatMessage(
      role: ChatRole.assistant,
      content: 'Spec draft ready',
      parentId: m1.id,
    );
    await db.saveMessages([m1, m2], conversationId: root.id);

    final branch = await db.createConversationBranch(
      source: root,
      upToMessageId: m2.id,
      sourceMessages: [m1, m2],
      branchTitle: 'Architecture Notes • Alt',
    );

    final rawBundle = await jsonService.exportAllJson();
    expect(rawBundle, contains(ConversationJsonService.schemaVersion));

    // Import into same DB -> assigns non-colliding IDs & preserves parent/branch link!
    final imported = await jsonService.importFromJsonString(rawBundle);
    expect(imported.importedCount, 2);

    final importedRoot = imported.conversations.firstWhere(
      (c) => c.title == 'Architecture Notes',
    );
    final importedBranch = imported.conversations.firstWhere(
      (c) => c.title == 'Architecture Notes • Alt',
    );
    expect(importedRoot.id, isNot(root.id));
    expect(importedBranch.id, isNot(branch.id));
    expect(importedBranch.parentConversationId, importedRoot.id);

    final importedMsgs = await db.getMessages(importedRoot.id);
    expect(importedMsgs.map((m) => m.content), ['Draft spec', 'Spec draft ready']);
  });

  test('Prompt-edit Auto-Branch replaces cutoff prompt on new branch and preserves main + multi-hop family', () async {
    final db = DatabaseService();
    final root = await db.createConversation(title: 'DeepSeek Style Fork');
    final u1 = ChatMessage(role: ChatRole.user, content: 'Draft v1');
    final a1 = ChatMessage(
      role: ChatRole.assistant,
      content: 'Response v1',
      modelLabel: 'Gemini Flash',
    );
    final u2 = ChatMessage(role: ChatRole.user, content: 'Follow up v1');
    await db.saveMessage(u1, conversationId: root.id);
    await db.saveMessage(a1, conversationId: root.id);
    await db.saveMessage(u2, conversationId: root.id);

    final snapshot = await db.getMessages(root.id);
    final editedU1 = u1.copyWith(content: 'Draft v2 (edited)');
    final branch1 = await db.createConversationBranch(
      source: root,
      upToMessageId: u1.id,
      sourceMessages: snapshot,
      branchTitle: 'DeepSeek Style Fork • Branch 1',
      replaceCutoffMessage: editedU1,
      parentConversationIdOverride: root.id,
    );

    final mainMsgs = await db.getMessages(root.id);
    expect(mainMsgs.map((m) => m.content), [
      'Draft v1',
      'Response v1',
      'Follow up v1',
    ]);

    final b1Msgs = await db.getMessages(branch1.id);
    expect(b1Msgs.map((m) => m.content), ['Draft v2 (edited)']);

    final a2 = ChatMessage(
      role: ChatRole.assistant,
      content: 'Response v2',
      modelLabel: 'Local Qwen',
    );
    await db.saveMessage(a2, conversationId: branch1.id);

    // Fork a third sibling from branch1 without nesting title or losing family links.
    final b1Snapshot = await db.getMessages(branch1.id);
    final branch2 = await db.createConversationBranch(
      source: branch1,
      upToMessageId: b1Snapshot.first.id,
      sourceMessages: b1Snapshot,
      branchTitle: 'DeepSeek Style Fork • Branch 2',
      replaceCutoffMessage: b1Snapshot.first.copyWith(content: 'Draft v3'),
      parentConversationIdOverride: branch1.id,
    );

    final familyFromLeaf = await db.getRelatedBranches(branch2);
    expect(familyFromLeaf.map((c) => c.id), [root.id, branch1.id, branch2.id]);
  });
}
