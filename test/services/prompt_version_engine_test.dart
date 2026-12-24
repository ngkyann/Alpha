import 'dart:io';

import 'package:alpha/models/chat_message.dart';
import 'package:alpha/services/database_service.dart';
import 'package:alpha/services/prompt_version_engine.dart';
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
    tempDir = await Directory.systemTemp.createTemp('alpha_phase4_');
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

  List<ChatMessage> seedConversation() => [
    ChatMessage(id: 'a1', role: ChatRole.user, content: '1+1=?'),
    ChatMessage(
      id: 'ra1',
      parentId: 'a1',
      role: ChatRole.assistant,
      content: '2',
    ),
    ChatMessage(
      id: 'b1',
      parentId: 'ra1',
      role: ChatRole.user,
      content: 'Double the previous result',
    ),
    ChatMessage(
      id: 'rb1',
      parentId: 'b1',
      role: ChatRole.assistant,
      content: '4',
    ),
  ];

  test('FR-4.4: Auto-Branch ON + Auto-Recall OFF versions only prompt A and preserves shared B (=4)', () async {
    final base = seedConversation();
    final fork = PromptVersionEngine.forkPromptVersion(
      allMessages: base,
      targetMessageId: 'a1',
      editedPrompt: ChatMessage(role: ChatRole.user, content: '2+2=?'),
      autoRecall: false,
    );

    expect(fork.newVersionIndex, 2);
    expect(fork.downstreamPromptIdsToRegenerate, isEmpty);
    expect(PromptVersionEngine.hasMultipleVersions(fork.allMessages), isTrue);

    // Active thread (2/2) has A2 ("2+2=?") + shared B1 + RB1 ("4").
    final activeV2 = PromptVersionEngine.resolveActiveThread(fork.allMessages);
    expect(activeV2.map((m) => m.content).toList(), [
      '2+2=?',
      'Double the previous result',
      '4',
    ]);

    // Switching back to 1/2 restores A1 ("1+1=?") + RA1 ("2") + shared B1 + RB1 ("4").
    final switchedBack = PromptVersionEngine.switchGroupVersion(
      fork.allMessages,
      groupId: fork.groupId,
      targetVersionIndex: 1,
    );
    final activeV1 = PromptVersionEngine.resolveActiveThread(switchedBack);
    expect(activeV1.map((m) => m.content).toList(), [
      '1+1=?',
      '2',
      'Double the previous result',
      '4',
    ]);

    // Persist and verify reload via SQLite v9.
    final db = DatabaseService();
    final conv = await db.createConversation(title: 'Branch test');
    await db.persistConversationVersions(conv.id, fork.allMessages);
    final reloaded = await db.getMessages(conv.id);
    expect(PromptVersionEngine.hasMultipleVersions(reloaded), isTrue);
    final meta = PromptVersionEngine.metaForMessage(
      reloaded,
      reloaded.firstWhere((m) => m.id == fork.newPromptMessageId),
    );
    expect(meta, isNotNull);
    expect(meta!.activeVersionIndex, 2);
    expect(meta.totalVersions, 2);
  });

  test('FR-4.4: Auto-Branch ON + Auto-Recall ON forks downstream B into 2/2 while keeping 1/2 intact', () {
    final base = seedConversation();
    final fork = PromptVersionEngine.forkPromptVersion(
      allMessages: base,
      targetMessageId: 'a1',
      editedPrompt: ChatMessage(role: ChatRole.user, content: '2+2=?'),
      autoRecall: true,
    );

    expect(fork.newVersionIndex, 2);
    expect(fork.downstreamPromptIdsToRegenerate, hasLength(1));

    // Active thread 2/2 has A2 ("2+2=?") and cloned B2 awaiting re-run.
    final activeV2 = PromptVersionEngine.resolveActiveThread(fork.allMessages);
    expect(activeV2.map((m) => m.content).toList(), [
      '2+2=?',
      'Double the previous result',
    ]);
    expect(activeV2.last.id, fork.downstreamPromptIdsToRegenerate.single);

    // Original 1/2 thread remains completely untouched (A1 -> 2 -> B1 -> 4).
    final v1Thread = PromptVersionEngine.threadForVersion(
      fork.allMessages,
      groupId: fork.groupId,
      versionIndex: 1,
    );
    expect(v1Thread.map((m) => m.content).toList(), [
      '1+1=?',
      '2',
      'Double the previous result',
      '4',
    ]);
  });

  test('FR-4.5: computeWordDiff highlights added and removed tokens with whitespace intact', () {
    final diff = PromptVersionEngine.computeWordDiff(
      '1+1 equals 2',
      '2+2 equals 4',
    );
    expect(diff.left.any((t) => t.kind == DiffTokenKind.removed && t.text == '1+1'), isTrue);
    expect(diff.left.any((t) => t.kind == DiffTokenKind.removed && t.text == '2'), isTrue);
    expect(diff.right.any((t) => t.kind == DiffTokenKind.added && t.text == '2+2'), isTrue);
    expect(diff.right.any((t) => t.kind == DiffTokenKind.added && t.text == '4'), isTrue);
    expect(diff.left.map((t) => t.text).join(), '1+1 equals 2');
    expect(diff.right.map((t) => t.text).join(), '2+2 equals 4');
  });
}
