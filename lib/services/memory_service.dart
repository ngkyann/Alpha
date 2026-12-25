import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

import '../core/constants.dart';
import '../models/memory_item.dart';
import 'database_service.dart';

/// Persistent memory and Graphiti-lite entity-relation store in SQLite.
class MemoryService {
  static const Uuid _uuid = Uuid();
  final DatabaseService _databaseService;

  MemoryService({DatabaseService? databaseService})
    : _databaseService = databaseService ?? DatabaseService();

  Future<List<MemoryItem>> loadMemories({String? query}) async {
    final db = await _databaseService.database;
    final rows = await db.query(
      DatabaseConstants.memoriesTable,
      orderBy: 'updatedAt DESC',
    );
    final all = rows.map(MemoryItem.fromMap).toList(growable: false);
    final clean = query?.trim().toLowerCase() ?? '';
    if (clean.isEmpty) return all;

    return all
        .where(
          (m) =>
              m.content.toLowerCase().contains(clean) ||
              m.category.toLowerCase().contains(clean) ||
              (m.entity?.toLowerCase().contains(clean) ?? false),
        )
        .toList(growable: false);
  }

  Future<List<MemoryRelation>> loadRelations() async {
    final db = await _databaseService.database;
    final rows = await db.query(
      DatabaseConstants.memoryRelationsTable,
      orderBy: 'updatedAt DESC',
    );
    return rows.map(MemoryRelation.fromMap).toList(growable: false);
  }

  Future<MemoryItem> saveMemory({
    required String content,
    String category = 'general',
    String? entity,
    double confidence = 0.9,
  }) async {
    final db = await _databaseService.database;
    final now = DateTime.now().millisecondsSinceEpoch;
    final clean = content.trim();

    return db.transaction((txn) async {
      // Avoid exact duplicate memories using Dart Unicode-aware lowercase folding
      // (SQLite LOWER() only folds ASCII, missing Vietnamese diacritics).
      final allRows = await txn.query(DatabaseConstants.memoriesTable);
      final lowerClean = clean.toLowerCase();
      for (final row in allRows) {
        final contentVal = (row['content'] ?? '').toString().trim().toLowerCase();
        if (contentVal == lowerClean) {
          final item = MemoryItem.fromMap(row).copyWith(updatedAt: now);
          await txn.update(
            DatabaseConstants.memoriesTable,
            item.toMap(),
            where: 'id = ?',
            whereArgs: [item.id],
          );
          return item;
        }
      }

      final item = MemoryItem(
        id: _uuid.v4(),
        content: clean,
        category: category,
        entity: entity,
        confidence: confidence,
        createdAt: now,
        updatedAt: now,
      );
      await txn.insert(
        DatabaseConstants.memoriesTable,
        item.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      return item;
    });
  }

  Future<MemoryRelation> saveRelation({
    required String subject,
    required String relation,
    required String object,
    String? memoryId,
  }) async {
    final db = await _databaseService.database;
    final now = DateTime.now().millisecondsSinceEpoch;
    final cleanSubject = subject.trim();
    final cleanRelation = relation.trim();
    final cleanObject = object.trim();
    return db.transaction((txn) async {
      final existingRows = await txn.query(DatabaseConstants.memoryRelationsTable);
      for (final row in existingRows) {
        final matches =
            (row['subject'] ?? '').toString().trim().toLowerCase() ==
                cleanSubject.toLowerCase() &&
            (row['relation'] ?? '').toString().trim().toLowerCase() ==
                cleanRelation.toLowerCase() &&
            (row['object'] ?? '').toString().trim().toLowerCase() ==
                cleanObject.toLowerCase();
        if (matches) {
          final existing = MemoryRelation.fromMap(row);
          final updated = MemoryRelation(
            id: existing.id,
            subject: existing.subject,
            relation: existing.relation,
            object: existing.object,
            memoryId: memoryId ?? existing.memoryId,
            updatedAt: now,
          );
          await txn.update(
            DatabaseConstants.memoryRelationsTable,
            updated.toMap(),
            where: 'id = ?',
            whereArgs: [updated.id],
          );
          return updated;
        }
      }
      final rel = MemoryRelation(
        id: _uuid.v4(),
        subject: cleanSubject,
        relation: cleanRelation,
        object: cleanObject,
        memoryId: memoryId,
        updatedAt: now,
      );
      await txn.insert(
        DatabaseConstants.memoryRelationsTable,
        rel.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      return rel;
    });
  }

  Future<void> deleteMemory(String id) async {
    final db = await _databaseService.database;
    await db.transaction((txn) async {
      await txn.delete(
        DatabaseConstants.memoriesTable,
        where: 'id = ?',
        whereArgs: [id],
      );
      await txn.delete(
        DatabaseConstants.memoryRelationsTable,
        where: 'memoryId = ?',
        whereArgs: [id],
      );
    });
  }

  Future<void> deleteRelation(String id) async {
    final db = await _databaseService.database;
    await db.delete(
      DatabaseConstants.memoryRelationsTable,
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  /// Automatically captures explicit memory cues ("remember...", "nhớ rằng...", "my stack is...").
  Future<MemoryItem?> captureFromPrompt(String prompt) async {
    final trimmed = prompt.trim();
    if (trimmed.isEmpty) return null;

    final patterns = [
      RegExp(
        r'^(?:please\s+)?(?:remember|note)\s+(?:that\s+)?(.+)$',
        caseSensitive: false,
      ),
      RegExp(
        r'^(?:hãy\s+)?(?:nhớ|ghi nhớ)\s+(?:rằng\s+)?(.+)$',
        caseSensitive: false,
      ),
      RegExp(
        r'^(?:my\s+(?:name|stack|tech\s+stack|language|preferred\s+language|framework|editor|ide|os|operating\s+system|project|role|job|workflow|timezone|goal|style)\s+is|tôi đang dùng|mình dùng|stack của tôi là)\s+(.+)$',
        caseSensitive: false,
      ),
    ];

    final negationPattern = RegExp(
      r"(?<![\p{L}\p{N}_])(?:not|don't|do\s+not|never|avoid|stop|no\s+longer|không|đừng|chớ|tránh|chưa)(?![\p{L}\p{N}_])",
      caseSensitive: false,
      unicode: true,
    );

    for (final pattern in patterns) {
      final match = pattern.firstMatch(trimmed);
      if (match != null) {
        final fact = (match.group(1) ?? trimmed).trim();
        if (fact.length < 4) return null;
        final saved = await saveMemory(content: fact, category: 'user_fact');

        // Skip relation extraction when the sentence expresses negation
        // (e.g. "Remember not to use Java").
        if (!negationPattern.hasMatch(trimmed)) {
          final usesMatch = RegExp(
            r'\b(?:use|using|dùng|sử dụng|build with)\s+([a-zA-Z0-9_.+-]+)',
            caseSensitive: false,
          ).firstMatch(trimmed);
          if (usesMatch != null) {
            await saveRelation(
              subject: 'User',
              relation: 'uses',
              object: usesMatch.group(1)!,
              memoryId: saved.id,
            );
          }
        }
        return saved;
      }
    }
    return null;
  }

  /// Recalls the top relevant memory facts and graph triples for prompt injection.
  Future<List<String>> recallContext(String query, {int limit = 5}) async {
    final memories = await loadMemories();
    final relations = await loadRelations();
    if (memories.isEmpty && relations.isEmpty) return const [];

    final tokens = query
        .toLowerCase()
        .split(RegExp(r'[^a-z0-9\u00C0-\u024F\u1EA0-\u1EF9]+'))
        .where((t) => t.length >= 3)
        .toSet();

    int scoreText(String text) {
      if (tokens.isEmpty) return 1;
      final lower = text.toLowerCase();
      var score = 0;
      for (final token in tokens) {
        if (lower.contains(token)) score += 2;
      }
      return score;
    }

    final scoredMemories = memories
        .map((m) => (item: m, score: scoreText('${m.content} ${m.entity ?? ''}')))
        .where((e) => e.score > 0 || memories.length <= limit)
        .toList()
      ..sort((a, b) => b.score.compareTo(a.score));

    final out = <String>[];
    for (final entry in scoredMemories.take(limit)) {
      out.add(entry.item.content);
    }

    final scoredRelations = relations
        .map(
          (r) => (
            item: r,
            score: scoreText('${r.subject} ${r.relation} ${r.object}'),
          ),
        )
        .where((e) => e.score > 0 || relations.length <= 3)
        .toList()
      ..sort((a, b) => b.score.compareTo(a.score));

    for (final entry in scoredRelations.take(3)) {
      if (out.length >= limit + 2) break;
      out.add(entry.item.displayTriple);
    }
    return out;
  }
}
