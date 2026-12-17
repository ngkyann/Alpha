import 'dart:io';

import 'package:alpha/models/attachment.dart';
import 'package:alpha/models/chat_message.dart';
import 'package:alpha/services/database_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  late Directory tempDir;
  late DatabaseService db;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('alpha_db_test_');
    await DatabaseService.configureForTest(p.join(tempDir.path, 'test.db'));
    db = DatabaseService();
  });

  tearDown(() async {
    await DatabaseService.resetForTest();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('Conversation CRUD, pin, archive, and cascade delete work', () async {
    final conv = await db.createConversation(title: 'First Chat');
    expect(conv.title, 'First Chat');

    await db.renameConversation(conv.id, 'Renamed Chat');
    await db.setConversationPinned(conv.id, true);
    var list = await db.getConversations();
    expect(list.length, 1);
    expect(list.first.title, 'Renamed Chat');
    expect(list.first.isPinned, isTrue);

    await db.setConversationArchived(conv.id, true);
    expect(await db.getConversations(), isEmpty);
    expect((await db.getConversations(includeArchived: true)).length, 1);

    await db.deleteConversation(conv.id);
    expect(await db.getConversations(includeArchived: true), isEmpty);
  });

  test('Messages save, update, attach, and deleteAssistantMessagesAfter', () async {
    final conv = await db.createConversation(title: 'Message Flow');
    final u1 = ChatMessage(
      id: 'u1',
      role: ChatRole.user,
      content: 'Hello',
      attachments: const [
        Attachment(
          id: 'att1',
          name: 'doc.txt',
          path: '/tmp/doc.txt',
          type: AttachmentType.document,
          size: 42,
        ),
      ],
    );
    final a1 = ChatMessage(
      id: 'a1',
      parentId: 'u1',
      role: ChatRole.assistant,
      content: 'Hi there',
      modelLabel: 'OpenRouter • deepseek-r1:free',
    );
    final u2 = ChatMessage(
      id: 'u2',
      parentId: 'a1',
      role: ChatRole.user,
      content: 'Follow up',
    );
    final a2 = ChatMessage(
      id: 'a2',
      parentId: 'u2',
      role: ChatRole.assistant,
      content: 'Second answer',
    );

    await db.saveMessage(u1, conversationId: conv.id);
    await db.saveMessage(a1, conversationId: conv.id);
    await db.saveMessage(u2, conversationId: conv.id);
    await db.saveMessage(a2, conversationId: conv.id);

    await db.deleteAssistantMessagesAfter(conv.id, u1.id);
    await db.updateMessage(
      u1.copyWith(content: 'Edited Hello'),
      conversationId: conv.id,
    );

    final messages = await db.getMessages(conv.id);
    expect(messages.map((m) => m.id), ['u1', 'u2']);
    expect(messages.first.content, 'Edited Hello');
    expect(messages.first.attachments.single.name, 'doc.txt');
  });

  test('normalizeMessageOrder repairs grouped user-then-assistant corruption and syncConversationMessageOrder preserves mid-thread edits', () async {
    final conv = await db.createConversation(title: 'Mid-Thread Edit Order');
    final u1 = ChatMessage(id: 'u1', role: ChatRole.user, content: 'test n+n, n = 1');
    final a1 = ChatMessage(
      id: 'a1',
      parentId: 'u1',
      role: ChatRole.assistant,
      content: 'Ket qua la 2.',
      modelLabel: 'Google Gemini • gemini-2.5-flash',
    );
    final u2 = ChatMessage(id: 'u2', parentId: 'a1', role: ChatRole.user, content: 'test 2');
    final a2 = ChatMessage(
      id: 'a2',
      parentId: 'u2',
      role: ChatRole.assistant,
      content: 'Response 2',
      modelLabel: 'Google Gemini • gemini-2.5-flash',
    );
    final u3 = ChatMessage(id: 'u3', parentId: 'a2', role: ChatRole.user, content: 'test 3');
    final a3 = ChatMessage(
      id: 'a3',
      parentId: 'u3',
      role: ChatRole.assistant,
      content: 'Response 3',
      modelLabel: 'Google Gemini • gemini-2.5-flash',
    );

    // Simulate broken DB timestamps where users u1..u3 sit before assistant replies a1..a3.
    await db.saveMessage(u1, conversationId: conv.id);
    await db.saveMessage(u2, conversationId: conv.id);
    await db.saveMessage(u3, conversationId: conv.id);
    await Future<void>.delayed(const Duration(milliseconds: 5));
    await db.saveMessage(a1, conversationId: conv.id);
    await db.saveMessage(a2, conversationId: conv.id);
    await db.saveMessage(a3, conversationId: conv.id);

    final healed = await db.getMessages(conv.id);
    expect(healed.map((m) => m.id), ['u1', 'a1', 'u2', 'a2', 'u3', 'a3']);

    // Now persist explicit UI order and verify direct DB rows match sequentially.
    await db.syncConversationMessageOrder(conv.id, healed);
    final persisted = await db.getMessages(conv.id);
    expect(persisted.map((m) => m.id), ['u1', 'a1', 'u2', 'a2', 'u3', 'a3']);
  });
}
