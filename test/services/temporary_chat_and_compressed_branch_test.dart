import 'dart:io';

import 'package:alpha/models/chat_message.dart';
import 'package:alpha/models/conversation.dart';
import 'package:alpha/services/context_compression_service.dart';
import 'package:alpha/services/database_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  late Directory tempDir;
  late DatabaseService db;
  late ContextCompressionService compression;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('alpha_phase5_');
    await DatabaseService.configureForTest(p.join(tempDir.path, 'phase5.db'));
    db = DatabaseService();
    compression = ContextCompressionService(databaseService: db);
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

  test(
    'FR-5.1: createCompressedConversationBranch carries summary of prior turns and only the selected prompt',
    () async {
      final source = await db.createConversation(title: 'Main Topic');
      final m0 = ChatMessage(
        role: ChatRole.user,
        content: 'We are designing Alpha v1.1.0 with SQLite v9.',
      );
      final m1 = ChatMessage(
        role: ChatRole.assistant,
        content: 'Noted. Schema v9 adds expiresAt and versionGroupId.',
      );
      final m2 = ChatMessage(
        role: ChatRole.user,
        content: 'Switch focus to temporary chat retention policy.',
      );
      final m3 = ChatMessage(
        role: ChatRole.assistant,
        content: 'Should not appear inside the new branch.',
      );
      await db.saveMessages([m0, m1, m2, m3], conversationId: source.id);

      final summary = await compression.buildBranchSummary(
        source: source,
        priorMessages: [m0, m1],
        aiSummarizer: (_) async => throw StateError('offline'),
      );
      expect(summary, contains('SQLite v9'));
      expect(summary, contains('expiresAt'));
      expect(summary, isNot(contains('temporary chat retention')));

      final branch = await db.createCompressedConversationBranch(
        source: source,
        selectedMessage: m2,
        contextSummary: summary,
        branchTitle: 'Main Topic • Branch 1',
      );
      expect(branch.parentConversationId, source.id);
      expect(branch.hasCompressedContext, isTrue);
      expect(branch.contextSummary, summary);

      final branchMsgs = await db.getMessages(branch.id);
      expect(branchMsgs.length, 1);
      expect(branchMsgs.single.content, m2.content);
      expect(branchMsgs.single.role, ChatRole.user);
    },
  );

  test(
    'FR-5.2: expiring soon threshold (< 3h) and countdown labels behave accurately',
    () {
      final now = DateTime(2026, 12, 23, 12, 0);
      final safeConv = Conversation(
        id: 'safe',
        title: 'Safe',
        createdAt: now.millisecondsSinceEpoch,
        updatedAt: now.millisecondsSinceEpoch,
        expiresAt: now
            .add(const Duration(hours: 3, minutes: 1))
            .millisecondsSinceEpoch,
      );
      final warnConv = safeConv.copyWith(
        expiresAt: now
            .add(const Duration(hours: 2, minutes: 59))
            .millisecondsSinceEpoch,
      );
      final expiredConv = safeConv.copyWith(
        expiresAt: now
            .subtract(const Duration(minutes: 5))
            .millisecondsSinceEpoch,
      );

      expect(safeConv.isExpiringSoonAt(now), isFalse);
      expect(warnConv.isExpiringSoonAt(now), isTrue);
      expect(expiredConv.isExpiringSoonAt(now), isTrue);
      expect(safeConv.formatRemainingTimeAt(now, isVi: true), '3h 1m');
      expect(warnConv.formatRemainingTimeAt(now, isVi: false), '2h 59m');
      expect(expiredConv.formatRemainingTimeAt(now, isVi: true), 'Hết hạn');
      expect(expiredConv.formatRemainingTimeAt(now, isVi: false), 'Expired');
    },
  );

  test(
    'FR-5.2: extendTemporaryConversation enforces max 1 extension per calendar day and convert clears expiry',
    () async {
      final day1 = DateTime(2026, 12, 23, 10, 0);
      final temp = await db.createConversation(
        title: 'Temp 24h',
        expiresAt: day1.add(Conversation.temporaryLifetime).millisecondsSinceEpoch,
      );

      final firstExtend = await db.extendTemporaryConversation(
        temp.id,
        now: day1,
      );
      expect(firstExtend, isNotNull);
      expect(firstExtend!.extendedDayCount, 1);
      expect(
        firstExtend.expiresAt,
        day1.add(const Duration(hours: 48)).millisecondsSinceEpoch,
      );

      // Second attempt on the same calendar day must be rejected.
      final secondSameDay = await db.extendTemporaryConversation(
        temp.id,
        now: day1.add(const Duration(hours: 5)),
      );
      expect(secondSameDay, isNull);

      // Next calendar day succeeds.
      final day2 = DateTime(2026, 12, 24, 9, 0);
      final nextDayExtend = await db.extendTemporaryConversation(
        temp.id,
        now: day2,
      );
      expect(nextDayExtend, isNotNull);
      expect(nextDayExtend!.extendedDayCount, 2);

      // Convert to permanent clears expiry completely.
      final permanent = await db.convertTemporaryToPermanent(
        temp.id,
        now: day2,
      );
      expect(permanent, isNotNull);
      expect(permanent!.isTemporary, isFalse);
      expect(permanent.expiresAt, isNull);
      expect(permanent.extendedDayCount, 0);
      expect(permanent.lastExtendedAt, isNull);
    },
  );

  test(
    'FR-5.2: deleteExpiredConversations removes only expired temp chats and their messages',
    () async {
      final now = DateTime(2026, 12, 23, 15, 0);
      final expired = await db.createConversation(
        title: 'Expired Temp',
        expiresAt: now
            .subtract(const Duration(seconds: 1))
            .millisecondsSinceEpoch,
      );
      final activeTemp = await db.createConversation(
        title: 'Active Temp',
        expiresAt: now.add(const Duration(hours: 2)).millisecondsSinceEpoch,
      );
      final perm = await db.createConversation(title: 'Permanent Chat');

      await db.saveMessage(
        ChatMessage(role: ChatRole.user, content: 'bye'),
        conversationId: expired.id,
      );
      await db.saveMessage(
        ChatMessage(role: ChatRole.user, content: 'still here'),
        conversationId: activeTemp.id,
      );
      await db.saveMessage(
        ChatMessage(role: ChatRole.user, content: 'forever'),
        conversationId: perm.id,
      );

      final deleted = await db.deleteExpiredConversations(now: now);
      expect(deleted, [expired.id]);
      expect(await db.getConversation(expired.id), isNull);
      expect(await db.getMessages(expired.id), isEmpty);

      expect(await db.getConversation(activeTemp.id), isNotNull);
      expect((await db.getMessages(activeTemp.id)).length, 1);
      expect(await db.getConversation(perm.id), isNotNull);
      expect((await db.getMessages(perm.id)).length, 1);
    },
  );
}
