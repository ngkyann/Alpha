import 'dart:convert';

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
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, DatabaseConstants.databaseName);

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
            isPinned INTEGER NOT NULL DEFAULT 0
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
            timestamp INTEGER NOT NULL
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
          CREATE INDEX idx_conversations_updated
          ON $conversationsTable(updatedAt)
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
      },
    );
  }

  // ============================================================
  // CONVERSATION MANAGEMENT
  // ============================================================

  /// Tạo cuộc trò chuyện mới.
  Future<Conversation> createConversation({
    String title = 'Cuộc trò chuyện mới',
  }) async {
    final db = await database;

    final now = DateTime.now().millisecondsSinceEpoch;

    final conversation = Conversation(
      id: _uuid.v4(),
      title: title,
      createdAt: now,
      updatedAt: now,
    );

    await db.insert(conversationsTable, conversation.toMap());

    return conversation;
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
      for (final msg in messages) {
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
            'timestamp': now,
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
      await batch.commit(noResult: true);
    });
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

    return maps.map(_messageFromMap).toList();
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
