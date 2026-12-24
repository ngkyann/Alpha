import 'dart:convert';

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import 'package:uuid/uuid.dart';

import '../core/constants.dart';
import '../models/chat_message.dart';
import '../models/attachment.dart';
import '../models/conversation.dart';

class DatabaseService {
  static Database? _db;
  static Future<Database>? _dbFuture;
  static String? _databasePathOverride;

  @visibleForTesting
  static Future<void> configureForTest(String databasePath) async {
    await resetForTest();
    _databasePathOverride = databasePath;
  }

  @visibleForTesting
  static Future<void> resetForTest() async {
    final db = _db;
    _db = null;
    _dbFuture = null;
    _databasePathOverride = null;
    if (db != null && db.isOpen) {
      await db.close();
    }
  }

  static const String conversationsTable = 'conversations';

  static const String legacyConversationId = 'legacy_default';

  static const Uuid _uuid = Uuid();

  Future<Database> get database async {
    if (_db != null) return _db!;

    _dbFuture ??= _initDb();

    try {
      _db = await _dbFuture!;
      return _db!;
    } catch (_) {
      _dbFuture = null;
      rethrow;
    }
  }

  // ============================================================
  // DATABASE INITIALIZATION
  // ============================================================

  Future<Database> _initDb() async {
    final path = _databasePathOverride ??
        join(await getDatabasesPath(), DatabaseConstants.databaseName);

    return openDatabase(
      path,
      version: DatabaseConstants.databaseVersion,

      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE $conversationsTable(
            id TEXT PRIMARY KEY,
            title TEXT NOT NULL,
            createdAt INTEGER NOT NULL,
            updatedAt INTEGER NOT NULL,
            isArchived INTEGER NOT NULL DEFAULT 0,
            isPinned INTEGER NOT NULL DEFAULT 0,
            parentConversationId TEXT,
            branchedFromMessageId TEXT,
            contextSummary TEXT,
            compressedUpToMessageId TEXT,
            compressionDeclined INTEGER NOT NULL DEFAULT 0,
            expiresAt INTEGER,
            extendedDayCount INTEGER NOT NULL DEFAULT 0,
            lastExtendedAt INTEGER
          )
        ''');

        await db.execute('''
          CREATE TABLE ${DatabaseConstants.messagesTable}(
            id TEXT PRIMARY KEY,
            conversationId TEXT NOT NULL,
            parentId TEXT,
            role TEXT NOT NULL,
            content TEXT NOT NULL,
            attachments TEXT NOT NULL DEFAULT '[]',
            timestamp INTEGER NOT NULL,
            modelLabel TEXT,
            versionGroupId TEXT,
            versionIndex INTEGER NOT NULL DEFAULT 1,
            isActiveVersion INTEGER NOT NULL DEFAULT 1,
            branchParentVersionId TEXT
          )
        ''');

        await db.execute('''
          CREATE INDEX idx_messages_conversation_timestamp
          ON ${DatabaseConstants.messagesTable}(conversationId, timestamp)
        ''');

        await db.execute('''
          CREATE INDEX idx_messages_parent_conversation
          ON ${DatabaseConstants.messagesTable}(parentId, conversationId)
        ''');

        await db.execute('''
          CREATE INDEX idx_messages_version_group
          ON ${DatabaseConstants.messagesTable}(conversationId, versionGroupId)
        ''');

        // Version 5 -> 6: persist optional assistant model/provider label.
        await db.execute('''
          CREATE INDEX idx_conversations_updated
          ON $conversationsTable(updatedAt)
        ''');

        await db.execute('''
          CREATE INDEX idx_conversations_parent
          ON $conversationsTable(parentConversationId)
        ''');

        await db.execute('''
          CREATE INDEX idx_conversations_expires
          ON $conversationsTable(expiresAt)
        ''');

        await db.execute('''
          CREATE TABLE ${DatabaseConstants.modelStatsTable}(
            id TEXT PRIMARY KEY,
            providerId TEXT NOT NULL,
            modelId TEXT NOT NULL,
            totalCalls INTEGER NOT NULL DEFAULT 0,
            successCalls INTEGER NOT NULL DEFAULT 0,
            failedCalls INTEGER NOT NULL DEFAULT 0,
            rateLimitHits INTEGER NOT NULL DEFAULT 0,
            avgFirstChunkMs REAL NOT NULL DEFAULT 0,
            avgLatencyMs REAL NOT NULL DEFAULT 0,
            totalInputChars INTEGER NOT NULL DEFAULT 0,
            totalOutputChars INTEGER NOT NULL DEFAULT 0,
            lastUsedAt INTEGER NOT NULL DEFAULT 0,
            lastIntent TEXT
          )
        ''');

        await db.execute('''
          CREATE TABLE ${DatabaseConstants.skillsTable}(
            slug TEXT PRIMARY KEY,
            name TEXT NOT NULL,
            description TEXT NOT NULL,
            instructions TEXT NOT NULL,
            rawMarkdown TEXT NOT NULL,
            triggers TEXT NOT NULL DEFAULT '[]',
            tags TEXT NOT NULL DEFAULT '[]',
            sourceUrl TEXT,
            isBuiltIn INTEGER NOT NULL DEFAULT 0,
            enabled INTEGER NOT NULL DEFAULT 1,
            autoActivate INTEGER NOT NULL DEFAULT 1,
            updatedAt INTEGER NOT NULL
          )
        ''');

        await db.execute('''
          CREATE TABLE ${DatabaseConstants.memoriesTable}(
            id TEXT PRIMARY KEY,
            content TEXT NOT NULL,
            category TEXT NOT NULL DEFAULT 'general',
            entity TEXT,
            confidence REAL NOT NULL DEFAULT 0.9,
            createdAt INTEGER NOT NULL,
            updatedAt INTEGER NOT NULL
          )
        ''');

        await db.execute('''
          CREATE TABLE ${DatabaseConstants.memoryRelationsTable}(
            id TEXT PRIMARY KEY,
            subject TEXT NOT NULL,
            relation TEXT NOT NULL,
            object TEXT NOT NULL,
            memoryId TEXT,
            updatedAt INTEGER NOT NULL
          )
        ''');
      },

      onUpgrade: (db, oldVersion, newVersion) async {
        // Version 1 -> 2: thêm attachments.
        if (oldVersion < 2) {
          await db.execute('''
            ALTER TABLE ${DatabaseConstants.messagesTable}
            ADD COLUMN attachments TEXT NOT NULL DEFAULT '[]'
          ''');
        }

        // Version 2 -> 3: thêm hệ thống conversations.
        if (oldVersion < 3) {
          await db.execute('''
            CREATE TABLE $conversationsTable(
              id TEXT PRIMARY KEY,
              title TEXT NOT NULL,
              createdAt INTEGER NOT NULL,
              updatedAt INTEGER NOT NULL,
              isArchived INTEGER NOT NULL DEFAULT 0,
              isPinned INTEGER NOT NULL DEFAULT 0
            )
          ''');

          final now = DateTime.now().millisecondsSinceEpoch;

          await db.insert(conversationsTable, {
            'id': legacyConversationId,
            'title': 'Cuộc trò chuyện cũ',
            'createdAt': now,
            'updatedAt': now,
            'isArchived': 0,
            'isPinned': 0,
          });

          await db.execute('''
            ALTER TABLE ${DatabaseConstants.messagesTable}
            ADD COLUMN conversationId TEXT NOT NULL
            DEFAULT '$legacyConversationId'
          ''');

          await db.execute('''
            CREATE INDEX idx_messages_conversation
            ON ${DatabaseConstants.messagesTable}(conversationId)
          ''');

          await db.execute('''
            CREATE INDEX idx_conversations_updated
            ON $conversationsTable(updatedAt)
          ''');
        }

        // Version 3 -> 4: optimize loading a conversation in timestamp order.
        if (oldVersion < 4) {
          await db.execute('DROP INDEX IF EXISTS idx_messages_conversation');
          await db.execute('''
            CREATE INDEX IF NOT EXISTS idx_messages_conversation_timestamp
            ON ${DatabaseConstants.messagesTable}(conversationId, timestamp)
          ''');
        }

        // Version 4 -> 5: speed up parent/child message lookups, including
        // callers that query only by parentId without a conversation filter.
        if (oldVersion < 5) {
          await db.execute('''
            CREATE INDEX IF NOT EXISTS idx_messages_parent_conversation
            ON ${DatabaseConstants.messagesTable}(parentId, conversationId)
          ''');
        }

        // Version 5 -> 6: persist optional assistant model/provider label.
        if (oldVersion < 6) {
          await db.execute('''
            ALTER TABLE ${DatabaseConstants.messagesTable}
            ADD COLUMN modelLabel TEXT
          ''');
        }

        // Version 6 -> 7: model P/P telemetry, Claude SKILL.md registry, and memory graph.
        if (oldVersion < 7) {
          await db.execute('''
            CREATE TABLE IF NOT EXISTS ${DatabaseConstants.modelStatsTable}(
              id TEXT PRIMARY KEY,
              providerId TEXT NOT NULL,
              modelId TEXT NOT NULL,
              totalCalls INTEGER NOT NULL DEFAULT 0,
              successCalls INTEGER NOT NULL DEFAULT 0,
              failedCalls INTEGER NOT NULL DEFAULT 0,
              rateLimitHits INTEGER NOT NULL DEFAULT 0,
              avgFirstChunkMs REAL NOT NULL DEFAULT 0,
              avgLatencyMs REAL NOT NULL DEFAULT 0,
              totalInputChars INTEGER NOT NULL DEFAULT 0,
              totalOutputChars INTEGER NOT NULL DEFAULT 0,
              lastUsedAt INTEGER NOT NULL DEFAULT 0,
              lastIntent TEXT
            )
          ''');

          await db.execute('''
            CREATE TABLE IF NOT EXISTS ${DatabaseConstants.skillsTable}(
              slug TEXT PRIMARY KEY,
              name TEXT NOT NULL,
              description TEXT NOT NULL,
              instructions TEXT NOT NULL,
              rawMarkdown TEXT NOT NULL,
              triggers TEXT NOT NULL DEFAULT '[]',
              tags TEXT NOT NULL DEFAULT '[]',
              sourceUrl TEXT,
              isBuiltIn INTEGER NOT NULL DEFAULT 0,
              enabled INTEGER NOT NULL DEFAULT 1,
              autoActivate INTEGER NOT NULL DEFAULT 1,
              updatedAt INTEGER NOT NULL
            )
          ''');

          await db.execute('''
            CREATE TABLE IF NOT EXISTS ${DatabaseConstants.memoriesTable}(
              id TEXT PRIMARY KEY,
              content TEXT NOT NULL,
              category TEXT NOT NULL DEFAULT 'general',
              entity TEXT,
              confidence REAL NOT NULL DEFAULT 0.9,
              createdAt INTEGER NOT NULL,
              updatedAt INTEGER NOT NULL
            )
          ''');

          await db.execute('''
            CREATE TABLE IF NOT EXISTS ${DatabaseConstants.memoryRelationsTable}(
              id TEXT PRIMARY KEY,
              subject TEXT NOT NULL,
              relation TEXT NOT NULL,
              object TEXT NOT NULL,
              memoryId TEXT,
              updatedAt INTEGER NOT NULL
            )
          ''');
        }

        // Version 7 -> 8: DeepSeek-style branching + context compression state.
        if (oldVersion < 8) {
          await db.execute('''
            ALTER TABLE $conversationsTable
            ADD COLUMN parentConversationId TEXT
          ''');
          await db.execute('''
            ALTER TABLE $conversationsTable
            ADD COLUMN branchedFromMessageId TEXT
          ''');
          await db.execute('''
            ALTER TABLE $conversationsTable
            ADD COLUMN contextSummary TEXT
          ''');
          await db.execute('''
            ALTER TABLE $conversationsTable
            ADD COLUMN compressedUpToMessageId TEXT
          ''');
          await db.execute('''
            ALTER TABLE $conversationsTable
            ADD COLUMN compressionDeclined INTEGER NOT NULL DEFAULT 0
          ''');
          await db.execute('''
            CREATE INDEX IF NOT EXISTS idx_conversations_parent
            ON $conversationsTable(parentConversationId)
          ''');
        }

        // Version 8 -> 9: temporary chats (24h TTL) & prompt-level Auto-Branch versions.
        if (oldVersion < 9) {
          await db.execute('''
            ALTER TABLE $conversationsTable
            ADD COLUMN expiresAt INTEGER
          ''');
          await db.execute('''
            ALTER TABLE $conversationsTable
            ADD COLUMN extendedDayCount INTEGER NOT NULL DEFAULT 0
          ''');
          await db.execute('''
            ALTER TABLE $conversationsTable
            ADD COLUMN lastExtendedAt INTEGER
          ''');
          await db.execute('''
            CREATE INDEX IF NOT EXISTS idx_conversations_expires
            ON $conversationsTable(expiresAt)
          ''');

          await db.execute('''
            ALTER TABLE ${DatabaseConstants.messagesTable}
            ADD COLUMN versionGroupId TEXT
          ''');
          await db.execute('''
            ALTER TABLE ${DatabaseConstants.messagesTable}
            ADD COLUMN versionIndex INTEGER NOT NULL DEFAULT 1
          ''');
          await db.execute('''
            ALTER TABLE ${DatabaseConstants.messagesTable}
            ADD COLUMN isActiveVersion INTEGER NOT NULL DEFAULT 1
          ''');
          await db.execute('''
            ALTER TABLE ${DatabaseConstants.messagesTable}
            ADD COLUMN branchParentVersionId TEXT
          ''');
          await db.execute('''
            CREATE INDEX IF NOT EXISTS idx_messages_version_group
            ON ${DatabaseConstants.messagesTable}(conversationId, versionGroupId)
          ''');
        }
      },
    );
  }

  // ============================================================
  // CONVERSATION MANAGEMENT
  // ============================================================

  /// Tạo cuộc trò chuyện mới.
  Future<Conversation> createConversation({
    String title = 'Cuộc trò chuyện mới',
    String? parentConversationId,
    String? branchedFromMessageId,
    String? contextSummary,
    String? compressedUpToMessageId,
    bool compressionDeclined = false,
    int? expiresAt,
    int extendedDayCount = 0,
    int? lastExtendedAt,
    String? explicitId,
    int? createdAt,
    int? updatedAt,
    bool isArchived = false,
    bool isPinned = false,
  }) async {
    final db = await database;

    final now = DateTime.now().millisecondsSinceEpoch;

    final conversation = Conversation(
      id: explicitId ?? _uuid.v4(),
      title: title,
      createdAt: createdAt ?? now,
      updatedAt: updatedAt ?? now,
      isArchived: isArchived,
      isPinned: isPinned,
      parentConversationId: parentConversationId,
      branchedFromMessageId: branchedFromMessageId,
      contextSummary: contextSummary,
      compressedUpToMessageId: compressedUpToMessageId,
      compressionDeclined: compressionDeclined,
      expiresAt: expiresAt,
      extendedDayCount: extendedDayCount,
      lastExtendedAt: lastExtendedAt,
    );

    await db.insert(
      conversationsTable,
      conversation.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );

    return conversation;
  }

  /// Creates an independent conversation branch carrying only a compressed
  /// [contextSummary] of earlier turns plus the single [selectedMessage].
  Future<Conversation> createCompressedConversationBranch({
    required Conversation source,
    required ChatMessage selectedMessage,
    required String contextSummary,
    required String branchTitle,
  }) async {
    final newMessageId = _uuid.v4();
    final cleanSummary = contextSummary.trim();
    final branch = await createConversation(
      title: branchTitle,
      parentConversationId: source.id,
      branchedFromMessageId: newMessageId,
      contextSummary: cleanSummary.isEmpty ? null : cleanSummary,
      compressedUpToMessageId: null,
    );
    final cloned = ChatMessage(
      id: newMessageId,
      parentId: null,
      role: selectedMessage.role,
      content: selectedMessage.content,
      attachments: selectedMessage.attachments,
      modelLabel: selectedMessage.modelLabel,
    );
    await saveMessage(cloned, conversationId: branch.id);
    return branch;
  }

  /// Extends a temporary conversation by +24h (max once per calendar day).
  /// Returns null when the conversation does not exist, is not temporary, or
  /// was already extended today.
  Future<Conversation?> extendTemporaryConversation(
    String id, {
    DateTime? now,
  }) async {
    final currentNow = now ?? DateTime.now();
    final conv = await getConversation(id);
    if (conv == null || !conv.canExtendOn(currentNow)) return null;

    final existingExpiry = conv.expiresDate!;
    final base = existingExpiry.isAfter(currentNow)
        ? existingExpiry
        : currentNow;
    final newExpiresAt = base
        .add(Conversation.temporaryLifetime)
        .millisecondsSinceEpoch;
    final updated = conv.copyWith(
      expiresAt: newExpiresAt,
      extendedDayCount: conv.extendedDayCount + 1,
      lastExtendedAt: currentNow.millisecondsSinceEpoch,
      updatedAt: currentNow.millisecondsSinceEpoch,
    );
    final db = await database;
    await db.update(
      conversationsTable,
      {
        'expiresAt': updated.expiresAt,
        'extendedDayCount': updated.extendedDayCount,
        'lastExtendedAt': updated.lastExtendedAt,
        'updatedAt': updated.updatedAt,
      },
      where: 'id = ?',
      whereArgs: [id],
    );
    return updated;
  }

  /// Converts a temporary conversation into a permanent one by clearing expiry.
  Future<Conversation?> convertTemporaryToPermanent(
    String id, {
    DateTime? now,
  }) async {
    final conv = await getConversation(id);
    if (conv == null) return null;
    final currentNow = now ?? DateTime.now();
    final updated = conv.copyWith(
      clearExpiry: true,
      updatedAt: currentNow.millisecondsSinceEpoch,
    );
    final db = await database;
    await db.update(
      conversationsTable,
      {
        'expiresAt': null,
        'extendedDayCount': 0,
        'lastExtendedAt': null,
        'updatedAt': updated.updatedAt,
      },
      where: 'id = ?',
      whereArgs: [id],
    );
    return updated;
  }

  /// Permanently removes all expired temporary conversations and their messages.
  /// Returns the deleted conversation IDs.
  Future<List<String>> deleteExpiredConversations({DateTime? now}) async {
    final db = await database;
    final nowMs = (now ?? DateTime.now()).millisecondsSinceEpoch;
    final rows = await db.query(
      conversationsTable,
      columns: ['id'],
      where: 'expiresAt IS NOT NULL AND expiresAt <= ?',
      whereArgs: [nowMs],
    );
    if (rows.isEmpty) return const [];
    final ids = rows.map((r) => r['id'] as String).toList(growable: false);
    await db.transaction((txn) async {
      final placeholders = List.filled(ids.length, '?').join(',');
      await txn.delete(
        DatabaseConstants.messagesTable,
        where: 'conversationId IN ($placeholders)',
        whereArgs: ids,
      );
      await txn.delete(
        conversationsTable,
        where: 'id IN ($placeholders)',
        whereArgs: ids,
      );
    });
    return ids;
  }

  /// Creates a DeepSeek-style conversation branch duplicating messages [0..upToMessageId].
  Future<Conversation> createConversationBranch({
    required Conversation source,
    required String upToMessageId,
    required List<ChatMessage> sourceMessages,
    required String branchTitle,
    ChatMessage? replaceCutoffMessage,
    String? parentConversationIdOverride,
  }) async {
    final cutoff = sourceMessages.indexWhere((m) => m.id == upToMessageId);
    final slice = cutoff >= 0
        ? sourceMessages.sublist(0, cutoff + 1)
        : List<ChatMessage>.from(sourceMessages);

    final idMap = <String, String>{};
    for (final msg in slice) {
      idMap[msg.id] = _uuid.v4();
    }

    String? mappedCompressedId;
    if (source.compressedUpToMessageId != null) {
      mappedCompressedId = idMap[source.compressedUpToMessageId!];
    }
    final keepSummary = mappedCompressedId != null ? source.contextSummary : null;

    final branch = await createConversation(
      title: branchTitle,
      parentConversationId: parentConversationIdOverride ?? source.id,
      branchedFromMessageId: idMap[upToMessageId] ?? upToMessageId,
      contextSummary: keepSummary,
      compressedUpToMessageId: mappedCompressedId,
    );

    final clonedMessages = <ChatMessage>[];
    for (var i = 0; i < slice.length; i++) {
      final msg = slice[i];
      final isCutoff = i == slice.length - 1;
      final sourceMsg = isCutoff && replaceCutoffMessage != null
          ? replaceCutoffMessage
          : msg;
      clonedMessages.add(
        ChatMessage(
          id: idMap[msg.id],
          parentId: msg.parentId != null ? idMap[msg.parentId!] : null,
          role: sourceMsg.role,
          content: sourceMsg.content,
          attachments: sourceMsg.attachments,
          modelLabel: isCutoff && replaceCutoffMessage != null
              ? null
              : sourceMsg.modelLabel,
        ),
      );
    }

    if (clonedMessages.isNotEmpty) {
      await saveMessages(clonedMessages, conversationId: branch.id);
    }

    return branch;
  }

  /// Returns the root conversation and all connected branches in its branch family.
  Future<List<Conversation>> getRelatedBranches(Conversation current) async {
    final db = await database;
    final rows = await db.query(
      conversationsTable,
      orderBy: 'createdAt ASC',
    );
    final all = rows.map(Conversation.fromMap).toList(growable: false);
    final byId = {for (final c in all) c.id: c};

    var root = current;
    final visitedAncestors = <String>{root.id};
    while (root.isBranch) {
      final parent = byId[root.parentConversationId];
      if (parent == null || !visitedAncestors.add(parent.id)) break;
      root = parent;
    }

    final familyIds = <String>{root.id};
    var added = true;
    while (added) {
      added = false;
      for (final c in all) {
        if (!familyIds.contains(c.id) &&
            c.parentConversationId != null &&
            familyIds.contains(c.parentConversationId)) {
          familyIds.add(c.id);
          added = true;
        }
      }
    }

    return all
        .where((c) => familyIds.contains(c.id))
        .toList(growable: false);
  }

  /// Persists context compression summary & decline preference on a conversation.
  Future<void> updateConversationCompression({
    required String conversationId,
    String? contextSummary,
    String? compressedUpToMessageId,
    required bool compressionDeclined,
  }) async {
    final db = await database;
    await db.update(
      conversationsTable,
      {
        'contextSummary': contextSummary,
        'compressedUpToMessageId': compressedUpToMessageId,
        'compressionDeclined': compressionDeclined ? 1 : 0,
        'updatedAt': DateTime.now().millisecondsSinceEpoch,
      },
      where: 'id = ?',
      whereArgs: [conversationId],
    );
  }

  /// Lấy danh sách cuộc trò chuyện.
  ///
  /// Mặc định không lấy các cuộc trò chuyện đã lưu trữ.
  Future<List<Conversation>> getConversations({
    bool includeArchived = false,
  }) async {
    final db = await database;

    final maps = await db.query(
      conversationsTable,
      where: includeArchived ? null : 'isArchived = ?',
      whereArgs: includeArchived ? null : [0],
      orderBy: 'isPinned DESC, updatedAt DESC',
    );

    return maps.map(Conversation.fromMap).toList();
  }

  /// Lấy thông tin một cuộc trò chuyện.
  Future<Conversation?> getConversation(String id) async {
    final db = await database;

    final maps = await db.query(
      conversationsTable,
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );

    if (maps.isEmpty) return null;

    return Conversation.fromMap(maps.first);
  }

  /// Đổi tên cuộc trò chuyện.
  Future<void> renameConversation(String id, String newTitle) async {
    final db = await database;

    await db.update(
      conversationsTable,
      {
        'title': newTitle.trim(),
        'updatedAt': DateTime.now().millisecondsSinceEpoch,
      },
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  /// Lưu trữ hoặc khôi phục cuộc trò chuyện.
  Future<void> setConversationArchived(String id, bool archived) async {
    final db = await database;

    await db.update(
      conversationsTable,
      {
        'isArchived': archived ? 1 : 0,
        'updatedAt': DateTime.now().millisecondsSinceEpoch,
      },
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  /// Ghim hoặc bỏ ghim cuộc trò chuyện.
  Future<void> setConversationPinned(String id, bool pinned) async {
    final db = await database;

    await db.update(
      conversationsTable,
      {
        'isPinned': pinned ? 1 : 0,
        'updatedAt': DateTime.now().millisecondsSinceEpoch,
      },
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  /// Xóa dữ liệu SQLite của một cuộc trò chuyện.
  /// Việc dọn file vật lý được thực hiện ở ChatScreen sau khi kiểm tra
  /// các attachment còn được hội thoại khác tham chiếu hay không.
  Future<void> deleteConversation(String id) async {
    final db = await database;

    await db.transaction((txn) async {
      await txn.delete(
        DatabaseConstants.messagesTable,
        where: 'conversationId = ?',
        whereArgs: [id],
      );

      await txn.delete(conversationsTable, where: 'id = ?', whereArgs: [id]);
    });
  }

  // ============================================================
  // MESSAGE MANAGEMENT
  // ============================================================

  /// Lưu tin nhắn.
  ///
  /// conversationId mặc định dùng để tương thích với mã cũ.
  Future<void> saveMessage(
    ChatMessage msg, {
    String conversationId = legacyConversationId,
  }) async {
    final db = await database;

    final now = DateTime.now().millisecondsSinceEpoch;

    final attachmentsJson = jsonEncode(
      msg.attachments.map((attachment) => attachment.toMap()).toList(),
    );

    await db.transaction((txn) async {
      // Bảo đảm cuộc trò chuyện tồn tại.
      final conversation = await txn.query(
        conversationsTable,
        columns: ['id'],
        where: 'id = ?',
        whereArgs: [conversationId],
        limit: 1,
      );

      if (conversation.isEmpty) {
        await txn.insert(conversationsTable, {
          'id': conversationId,
          'title': 'Cuộc trò chuyện mới',
          'createdAt': now,
          'updatedAt': now,
          'isArchived': 0,
          'isPinned': 0,
        });
      } else {
        await txn.update(
          conversationsTable,
          {'updatedAt': now},
          where: 'id = ?',
          whereArgs: [conversationId],
        );
      }

      await txn.insert(
        DatabaseConstants.messagesTable,
        {
          'id': msg.id,
          'conversationId': conversationId,
          'parentId': msg.parentId,
          'role': msg.role.name,
          'content': msg.content,
          'attachments': attachmentsJson,
          'timestamp': now,
          'modelLabel': msg.modelLabel,
          'versionGroupId': msg.versionGroupId,
          'versionIndex': msg.versionIndex,
          'isActiveVersion': msg.isActiveVersion ? 1 : 0,
          'branchParentVersionId': msg.branchParentVersionId,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    });
  }

  /// Inserts a group of messages in one transaction and updates the
  /// conversation timestamp once. This is intended for history imports/bulk
  /// saves; regular streaming messages can continue using [saveMessage].
  Future<void> saveMessages(
    List<ChatMessage> messages, {
    String conversationId = legacyConversationId,
  }) async {
    if (messages.isEmpty) return;
    final db = await database;
    final now = DateTime.now().millisecondsSinceEpoch;

    await db.transaction((txn) async {
      final conversation = await txn.query(
        conversationsTable,
        columns: ['id'],
        where: 'id = ?',
        whereArgs: [conversationId],
        limit: 1,
      );
      if (conversation.isEmpty) {
        await txn.insert(conversationsTable, {
          'id': conversationId,
          'title': 'Cuộc trò chuyện mới',
          'createdAt': now,
          'updatedAt': now,
          'isArchived': 0,
          'isPinned': 0,
        });
      } else {
        await txn.update(
          conversationsTable,
          {'updatedAt': now},
          where: 'id = ?',
          whereArgs: [conversationId],
        );
      }

      final batch = txn.batch();
      for (var i = 0; i < messages.length; i++) {
        final msg = messages[i];
        batch.insert(
          DatabaseConstants.messagesTable,
          {
            'id': msg.id,
            'conversationId': conversationId,
            'parentId': msg.parentId,
            'role': msg.role.name,
            'content': msg.content,
            'attachments': jsonEncode(
              msg.attachments.map((attachment) => attachment.toMap()).toList(),
            ),
            'timestamp': now + i,
            'modelLabel': msg.modelLabel,
            'versionGroupId': msg.versionGroupId,
            'versionIndex': msg.versionIndex,
            'isActiveVersion': msg.isActiveVersion ? 1 : 0,
            'branchParentVersionId': msg.branchParentVersionId,
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
      await batch.commit(noResult: true);
    });
  }

  /// Updates persisted message timestamps in [conversationId] so SQLite sort
  /// order (`timestamp ASC, rowid ASC`) matches [orderedMessages] strictly,
  /// including after mid-conversation edits or cascade regenerations.
  Future<void> syncConversationMessageOrder(
    String conversationId,
    List<ChatMessage> orderedMessages,
  ) async {
    if (orderedMessages.isEmpty) return;
    final db = await database;
    final baseTs = DateTime.now().millisecondsSinceEpoch;
    await db.transaction((txn) async {
      final batch = txn.batch();
      for (var i = 0; i < orderedMessages.length; i++) {
        batch.update(
          DatabaseConstants.messagesTable,
          {'timestamp': baseTs + i},
          where: 'id = ? AND conversationId = ?',
          whereArgs: [orderedMessages[i].id, conversationId],
        );
      }
      await batch.commit(noResult: true);
    });
  }

  /// Atomically upserts all messages (including v9 version metadata) and
  /// preserves exact list ordering in SQLite for prompt-level Auto-Branch.
  Future<void> persistConversationVersions(
    String conversationId,
    List<ChatMessage> allMessages,
  ) async {
    if (allMessages.isEmpty) return;
    final db = await database;
    final baseTs = DateTime.now().millisecondsSinceEpoch;
    await db.transaction((txn) async {
      final batch = txn.batch();
      for (var i = 0; i < allMessages.length; i++) {
        final msg = allMessages[i];
        batch.insert(
          DatabaseConstants.messagesTable,
          {
            'id': msg.id,
            'conversationId': conversationId,
            'parentId': msg.parentId,
            'role': msg.role.name,
            'content': msg.content,
            'attachments': jsonEncode(
              msg.attachments.map((a) => a.toMap()).toList(),
            ),
            'timestamp': baseTs + i,
            'modelLabel': msg.modelLabel,
            'versionGroupId': msg.versionGroupId,
            'versionIndex': msg.versionIndex,
            'isActiveVersion': msg.isActiveVersion ? 1 : 0,
            'branchParentVersionId': msg.branchParentVersionId,
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
      batch.update(
        conversationsTable,
        {'updatedAt': baseTs},
        where: 'id = ?',
        whereArgs: [conversationId],
      );
      await batch.commit(noResult: true);
    });
  }

  /// Repairs displaced assistant replies using `parentId` links when an
  /// earlier turn was regenerated before trailing user messages without updating
  /// intermediate timestamps, preserving original order otherwise.
  static List<ChatMessage> normalizeMessageOrder(List<ChatMessage> raw) {
    if (raw.length < 3) return raw;

    final userIds = <String>{
      for (final m in raw)
        if (m.role == ChatRole.user) m.id,
    };
    if (userIds.isEmpty) return raw;

    final attachedByParent = <String, List<ChatMessage>>{};
    final attachedIds = <String>{};
    for (final m in raw) {
      final pid = m.parentId;
      if (m.role == ChatRole.assistant && pid != null && userIds.contains(pid)) {
        attachedByParent.putIfAbsent(pid, () => <ChatMessage>[]).add(m);
        attachedIds.add(m.id);
      }
    }

    if (attachedIds.isEmpty) return raw;

    final ordered = <ChatMessage>[];
    for (final m in raw) {
      if (attachedIds.contains(m.id)) continue;
      ordered.add(m);
      final children = attachedByParent.remove(m.id);
      if (children != null) {
        ordered.addAll(children);
      }
    }
    return ordered;
  }

  /// Fetches one message directly without loading an entire conversation.
  Future<ChatMessage?> getMessageById(
    String id, {
    String? conversationId,
  }) async {
    final db = await database;
    final rows = await db.query(
      DatabaseConstants.messagesTable,
      where: conversationId == null
          ? 'id = ?'
          : 'id = ? AND conversationId = ?',
      whereArgs: conversationId == null ? [id] : [id, conversationId],
      limit: 1,
    );
    return rows.isEmpty ? null : _messageFromMap(rows.first);
  }

  /// Deletes one message by ID, optionally scoped to its conversation.
  Future<void> deleteMessageById(String id, {String? conversationId}) async {
    final db = await database;
    await db.delete(
      DatabaseConstants.messagesTable,
      where: conversationId == null
          ? 'id = ?'
          : 'id = ? AND conversationId = ?',
      whereArgs: conversationId == null ? [id] : [id, conversationId],
    );
  }

  /// Fetches direct child messages through the parentId indexable column.
  Future<List<ChatMessage>> getChildMessages(
    String parentId, {
    String? conversationId,
  }) async {
    final db = await database;
    final rows = await db.query(
      DatabaseConstants.messagesTable,
      where: conversationId == null
          ? 'parentId = ?'
          : 'parentId = ? AND conversationId = ?',
      whereArgs: conversationId == null
          ? [parentId]
          : [parentId, conversationId],
      orderBy: 'timestamp ASC, rowid ASC',
    );
    return rows.map(_messageFromMap).toList(growable: false);
  }

  /// Updates an existing message without changing its original timestamp or
  /// row position. If the message does not exist yet, it is inserted.
  Future<void> updateMessage(
    ChatMessage msg, {
    required String conversationId,
  }) async {
    final db = await database;
    final now = DateTime.now().millisecondsSinceEpoch;
    final attachmentsJson = jsonEncode(
      msg.attachments.map((attachment) => attachment.toMap()).toList(),
    );

    await db.transaction((txn) async {
      final existingConversation = await txn.query(
        conversationsTable,
        columns: ['id'],
        where: 'id = ?',
        whereArgs: [conversationId],
        limit: 1,
      );
      if (existingConversation.isEmpty) {
        await txn.insert(conversationsTable, {
          'id': conversationId,
          'title': 'Cuộc trò chuyện mới',
          'createdAt': now,
          'updatedAt': now,
          'isArchived': 0,
          'isPinned': 0,
        });
      } else {
        await txn.update(
          conversationsTable,
          {'updatedAt': now},
          where: 'id = ?',
          whereArgs: [conversationId],
        );
      }

      final values = <String, Object?>{
        'conversationId': conversationId,
        'parentId': msg.parentId,
        'role': msg.role.name,
        'content': msg.content,
        'attachments': attachmentsJson,
        'modelLabel': msg.modelLabel,
        'versionGroupId': msg.versionGroupId,
        'versionIndex': msg.versionIndex,
        'isActiveVersion': msg.isActiveVersion ? 1 : 0,
        'branchParentVersionId': msg.branchParentVersionId,
      };
      final updated = await txn.update(
        DatabaseConstants.messagesTable,
        values,
        where: 'id = ? AND conversationId = ?',
        whereArgs: [msg.id, conversationId],
      );

      if (updated == 0) {
        await txn.insert(DatabaseConstants.messagesTable, {
          'id': msg.id,
          ...values,
          'timestamp': now,
        });
      }
    });
  }

  /// Removes stale assistant responses after an edited user message while
  /// preserving later user prompts that will be regenerated in sequence.
  Future<void> deleteAssistantMessagesAfter(
    String conversationId,
    String messageId,
  ) async {
    final db = await database;
    final rows = await db.rawQuery(
      'SELECT rowid FROM ${DatabaseConstants.messagesTable} '
      'WHERE conversationId = ? AND id = ? LIMIT 1',
      [conversationId, messageId],
    );
    if (rows.isEmpty) return;

    final rowId = rows.first['rowid'] as int?;
    if (rowId == null) return;

    await db.delete(
      DatabaseConstants.messagesTable,
      where: 'conversationId = ? AND role = ? AND rowid > ?',
      whereArgs: [conversationId, ChatRole.assistant.name, rowId],
    );
  }

  /// Lấy tin nhắn của một cuộc trò chuyện.
  Future<List<ChatMessage>> getMessages(String conversationId) async {
    final db = await database;

    final maps = await db.query(
      DatabaseConstants.messagesTable,
      where: 'conversationId = ?',
      whereArgs: [conversationId],
      orderBy: 'timestamp ASC, rowid ASC',
    );

    return normalizeMessageOrder(maps.map(_messageFromMap).toList());
  }

  /// Giữ lại để tương thích với ChatScreen cũ.
  Future<List<ChatMessage>> getAllMessages() async {
    final db = await database;

    final maps = await db.query(
      DatabaseConstants.messagesTable,
      orderBy: 'timestamp ASC, rowid ASC',
    );

    return maps.map(_messageFromMap).toList();
  }

  ChatMessage _messageFromMap(Map<String, dynamic> map) {
    final roleName = map['role'] as String?;

    final role = ChatRole.values.firstWhere(
      (value) => value.name == roleName,
      orElse: () => ChatRole.user,
    );

    List<Attachment> attachments = [];

    try {
      final rawAttachments = map['attachments'] as String?;

      if (rawAttachments != null && rawAttachments.isNotEmpty) {
        final decoded = jsonDecode(rawAttachments) as List<dynamic>;

        attachments = decoded
            .map(
              (item) =>
                  Attachment.fromMap(Map<String, dynamic>.from(item as Map)),
            )
            .toList();
      }
    } catch (_) {
      attachments = [];
    }

    return ChatMessage(
      id: map['id'] as String,
      parentId: map['parentId'] as String?,
      role: role,
      content: map['content'] as String,
      attachments: attachments,
      modelLabel: map['modelLabel'] as String?,
      versionGroupId: map['versionGroupId'] as String?,
      versionIndex: (map['versionIndex'] as num? ?? 1).toInt(),
      isActiveVersion: (map['isActiveVersion'] as num? ?? 1).toInt() == 1,
      branchParentVersionId: map['branchParentVersionId'] as String?,
    );
  }

  // ============================================================
  // CLEAR DATA
  // ============================================================

  /// Xóa toàn bộ tin nhắn và cuộc trò chuyện.
  Future<void> clearAll() async {
    final db = await database;

    await db.transaction((txn) async {
      await txn.delete(DatabaseConstants.messagesTable);
      await txn.delete(conversationsTable);
    });
  }

  // ============================================================
  // CLOSE
  // ============================================================

  Future<void> close() async {
    final db = _db;

    if (db == null) return;

    _db = null;
    _dbFuture = null;

    await db.close();
  }
}
