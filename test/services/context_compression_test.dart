import 'dart:io';

import 'package:alpha/models/chat_message.dart';
import 'package:alpha/services/context_compression_service.dart';
import 'package:alpha/services/database_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  late Directory tempDir;
  late DatabaseService db;
  late ContextCompressionService service;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('alpha_compress_test_');
    await DatabaseService.configureForTest(p.join(tempDir.path, 'test.db'));
    db = DatabaseService();
    service = ContextCompressionService(databaseService: db);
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

  test('Max kept prompt limit strictly enforces <= 10% cap', () {
    expect(ContextCompressionService.computeMaxKeepPrompts(0), 0);
    expect(ContextCompressionService.computeMaxKeepPrompts(5), 1);
    expect(ContextCompressionService.computeMaxKeepPrompts(19), 1);
    expect(ContextCompressionService.computeMaxKeepPrompts(20), 2);
    expect(ContextCompressionService.computeMaxKeepPrompts(50), 5);
    expect(ContextCompressionService.computeMaxKeepPrompts(100), 10);
  });

  test('Compression summarizes older turns, keeps <=10% prompts, and allows declining', () async {
    final conv = await db.createConversation(title: 'Long Session');
    final messages = <ChatMessage>[];
    for (var i = 1; i <= 20; i++) {
      messages.add(
        ChatMessage(
          role: ChatRole.user,
          content: 'Prompt #$i: ${"long-context-data " * 40}',
        ),
      );
      messages.add(
        ChatMessage(
          role: ChatRole.assistant,
          content: 'Answer #$i: ${"detailed-reply " * 30}',
        ),
      );
    }
    await db.saveMessages(messages, conversationId: conv.id);

    final status = service.evaluateLoad(
      messages: messages,
      conversation: conv,
      modelContextWindow: 6000,
    );
    expect(status.activeUserPrompts, 20);
    expect(status.maxKeepPrompts, 2); // 10% of 20 = 2
    expect(status.needsCompressionPrompt, isTrue);

    // Test compression keeping 2 recent user prompts (4 messages: u19, a19, u20, a20).
    final compressed = await service.compressConversation(
      conversation: conv,
      messages: messages,
      keepLastPrompts: 5, // requested 5, clamped cleanly to max 10% = 2!
      aiSummarizer: (prompt) async => 'Summary of turns 1..18',
    );
    expect(compressed.hasCompressedContext, isTrue);
    expect(compressed.contextSummary, 'Summary of turns 1..18');

    final activePayload = ContextCompressionService.activeMessagesForPayload(
      messages: messages,
      conversation: compressed,
    );
    expect(activePayload.length, 4);
    expect(activePayload.first.content, startsWith('Prompt #19:'));
    expect(activePayload.last.content, startsWith('Answer #20:'));

    // Also verify decline path persists & allows uninterrupted continued chat.
    final declined = await service.declineCompression(conv);
    expect(declined.compressionDeclined, isTrue);
    final statusAfterDecline = service.evaluateLoad(
      messages: messages,
      conversation: declined,
      modelContextWindow: 6000,
    );
    expect(statusAfterDecline.needsCompressionPrompt, isFalse);
  });
}
