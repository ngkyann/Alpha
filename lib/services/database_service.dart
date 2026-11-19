import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import '../models/chat_message.dart';

class DatabaseService {
  static Database? _db;

  Future<Database> get database async {
    if (_db != null) return _db!;
    _db = await _initDb();
    return _db!;
  }

  Future<Database> _initDb() async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, 'alpha_ai.db');

    return await openDatabase(
      path,
      version: 1,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE messages(
            id TEXT PRIMARY KEY,
            parentId TEXT,
            role TEXT,
            content TEXT,
            timestamp INTEGER
          )
        ''');
      },
    );
  }

  Future<void> saveMessage(ChatMessage msg) async {
    final db = await database;
    await db.insert(
      'messages',
      {
        'id': msg.id,
        'parentId': msg.parentId,
        'role': msg.role.name,
        'content': msg.content,
        'timestamp': DateTime.now().millisecondsSinceEpoch,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<ChatMessage>> getAllMessages() async {
    final db = await database;
    final List<Map<String, dynamic>> maps = await db.query(
      'messages',
      orderBy: 'timestamp ASC',
    );

    return List.generate(maps.length, (i) {
      return ChatMessage(
        id: maps[i]['id'],
        parentId: maps[i]['parentId'],
        role: ChatRole.values.firstWhere((e) => e.name == maps[i]['role']),
        content: maps[i]['content'],
      );
    });
  }

  Future<void> clearAll() async {
    final db = await database;
    await db.delete('messages');
  }
}
