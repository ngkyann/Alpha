import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import '../core/constants.dart';
import '../models/ai_skill.dart';
import 'database_service.dart';

/// Manages Claude-compatible `SKILL.md` skills stored locally in SQLite.
class SkillService {
  static const String bundleSchema = 'alpha_skills_bundle_v1';
  static const int maxImportBytes = 2 * 1024 * 1024; // 2 MB

  final DatabaseService _databaseService;

  SkillService({DatabaseService? databaseService})
    : _databaseService = databaseService ?? DatabaseService();

  /// Only `find-skills` ships pre-installed by default; other curated skills
  /// live in `SkillDiscoveryService.curatedCatalog`.
  static final List<String> _builtInMarkdowns = [
    '''---
name: find-skills
description: Discovers, searches, inspects, and installs real SKILL.md workflows from GitHub and the web.
triggers: ["find skill", "tìm skill", "tải skill", "skill mới", "install skill", "cài skill"]
tags: ["discovery", "skills", "agent"]
---
# Find Skills Assistant (Tool-Enabled)
When this skill is active and Alpha's tool loop is available:
1. Search GitHub repositories or the curated catalog using `search_skills` with concise keywords (do not invent URLs).
2. If you need live web references, call `web_search` or `fetch_url`.
3. When installing a real skill from a URL, call `install_skill` — Alpha will always ask the user for confirmation before saving it into SQLite.
4. When drafting a custom skill manually, output valid `---` YAML frontmatter (`name`, `description`, `triggers`, `tags`) followed by concise numbered rules.''',
  ];

  static Database? _ensuredForDb;

  Future<void> ensureBuiltInSkills() async {
    final db = await _databaseService.database;
    if (identical(_ensuredForDb, db)) return;
    final existing = await db.query(
      DatabaseConstants.skillsTable,
      columns: ['slug'],
    );
    final existingSlugs = existing.map((r) => r['slug'] as String).toSet();

    for (final raw in _builtInMarkdowns) {
      final parsed = AiSkill.parseSkillMarkdown(raw, isBuiltIn: true);
      if (!existingSlugs.contains(parsed.slug)) {
        await db.insert(
          DatabaseConstants.skillsTable,
          parsed.toMap(),
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );
      }
    }
    _ensuredForDb = db;
  }

  Future<List<AiSkill>> loadSkills() async {
    await ensureBuiltInSkills();
    final db = await _databaseService.database;
    final rows = await db.query(
      DatabaseConstants.skillsTable,
      orderBy: 'isBuiltIn DESC, name ASC',
    );
    return rows.map(AiSkill.fromMap).toList(growable: false);
  }

  /// Progressive Disclosure catalog: compact 1-line summary per enabled skill
  /// injected on every turn while full `SKILL.md` loads only on demand.
  static String buildCatalogSummary(List<AiSkill> skills) {
    final enabled = skills.where((s) => s.enabled).toList(growable: false);
    if (enabled.isEmpty) return '';
    final buffer = StringBuffer();
    for (final s in enabled) {
      final desc = s.description.replaceAll(RegExp(r'\s+'), ' ').trim();
      final clipped = desc.length > 140 ? '${desc.substring(0, 140)}...' : desc;
      buffer.writeln('- `/${s.slug}` (${s.name}): $clipped');
    }
    return buffer.toString().trim();
  }

  Future<AiSkill> installFromMarkdown(
    String rawMarkdown, {
    String? fallbackSlug,
    String? sourceUrl,
    bool isBuiltIn = false,
  }) async {
    final db = await _databaseService.database;
    final preliminary = AiSkill.parseSkillMarkdown(
      rawMarkdown,
      fallbackSlug: fallbackSlug,
      sourceUrl: sourceUrl,
      isBuiltIn: isBuiltIn,
    );
    var effectiveBuiltIn = isBuiltIn;
    if (!effectiveBuiltIn) {
      final existing = await db.query(
        DatabaseConstants.skillsTable,
        columns: ['isBuiltIn'],
        where: 'slug = ?',
        whereArgs: [preliminary.slug],
        limit: 1,
      );
      if (existing.isNotEmpty && (existing.first['isBuiltIn'] as num?) == 1) {
        effectiveBuiltIn = true;
      }
    }
    final skill = effectiveBuiltIn == preliminary.isBuiltIn
        ? preliminary
        : preliminary.copyWith(isBuiltIn: effectiveBuiltIn);
    await db.insert(
      DatabaseConstants.skillsTable,
      skill.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    return skill;
  }

  /// Exports a single skill in standard `SKILL.md` format.
  String exportSkillMarkdown(AiSkill skill) => skill.rawMarkdown;

  /// Exports multiple skills into a portable JSON bundle.
  String exportAllSkillsJson(List<AiSkill> skills) {
    final payload = {
      'schema': bundleSchema,
      'exportedAt': DateTime.now().toUtc().toIso8601String(),
      'count': skills.length,
      'skills': skills
          .map(
            (s) => {
              'slug': s.slug,
              'name': s.name,
              'description': s.description,
              'rawMarkdown': s.rawMarkdown,
              'sourceUrl': s.sourceUrl,
              'enabled': s.enabled,
              'autoActivate': s.autoActivate,
            },
          )
          .toList(growable: false),
    };
    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  /// Imports skills from either a `.md` (`SKILL.md`) file or a `.json` bundle.
  Future<List<AiSkill>> importSkillsFromContent(
    String content, {
    String? fileName,
  }) async {
    if (utf8.encode(content).length > maxImportBytes) {
      throw const FormatException(
        'Skill import exceeds the 2 MB safety limit.',
      );
    }
    final trimmed = content.trim();
    if (trimmed.isEmpty) return const [];

    final explicitJsonExt = (fileName ?? '').toLowerCase().endsWith('.json');
    Object? decodedJson;
    if (explicitJsonExt || trimmed.startsWith('{') || trimmed.startsWith('[')) {
      try {
        decodedJson = jsonDecode(trimmed);
      } on FormatException {
        if (explicitJsonExt) rethrow;
        // Markdown starting with '[' (e.g. a badge or link) falls through safely.
        decodedJson = null;
      }
    }

    if (decodedJson != null) {
      final List<dynamic> items;
      if (decodedJson is Map && decodedJson['skills'] is List) {
        items = decodedJson['skills'] as List<dynamic>;
      } else if (decodedJson is List) {
        items = decodedJson;
      } else {
        throw const FormatException('Invalid skills JSON bundle.');
      }

      final imported = <AiSkill>[];
      for (final item in items) {
        if (item is String && item.trim().isNotEmpty) {
          imported.add(await installFromMarkdown(item));
        } else if (item is Map) {
          final map = Map<String, dynamic>.from(item);
          final rawMd = (map['rawMarkdown'] ?? map['markdown'] ?? '').toString();
          if (rawMd.trim().isEmpty) continue;
          var skill = await installFromMarkdown(
            rawMd,
            fallbackSlug: map['slug']?.toString(),
            sourceUrl: map['sourceUrl']?.toString(),
          );
          if (map['enabled'] is bool) {
            final enabled = map['enabled'] as bool;
            await setSkillEnabled(skill.slug, enabled);
            skill = skill.copyWith(enabled: enabled);
          }
          if (map['autoActivate'] is bool) {
            final autoAct = map['autoActivate'] as bool;
            await setSkillAutoActivate(skill.slug, autoAct);
            skill = skill.copyWith(autoActivate: autoAct);
          }
          imported.add(skill);
        }
      }
      return imported;
    }

    final fallbackSlug = fileName
        ?.replaceAll(RegExp(r'\.(md|markdown|txt)$', caseSensitive: false), '')
        .trim();
    final skill = await installFromMarkdown(
      trimmed,
      fallbackSlug:
          fallbackSlug != null &&
              fallbackSlug.isNotEmpty &&
              fallbackSlug.toLowerCase() != 'skill'
          ? AiSkill.slugify(fallbackSlug)
          : null,
    );
    return [skill];
  }

  Future<void> setSkillEnabled(String slug, bool enabled) async {
    final db = await _databaseService.database;
    await db.update(
      DatabaseConstants.skillsTable,
      {
        'enabled': enabled ? 1 : 0,
        'updatedAt': DateTime.now().millisecondsSinceEpoch,
      },
      where: 'slug = ?',
      whereArgs: [slug],
    );
  }

  Future<void> setSkillAutoActivate(String slug, bool autoActivate) async {
    final db = await _databaseService.database;
    await db.update(
      DatabaseConstants.skillsTable,
      {
        'autoActivate': autoActivate ? 1 : 0,
        'updatedAt': DateTime.now().millisecondsSinceEpoch,
      },
      where: 'slug = ?',
      whereArgs: [slug],
    );
  }

  Future<void> deleteSkill(String slug) async {
    final db = await _databaseService.database;
    await db.delete(
      DatabaseConstants.skillsTable,
      where: 'slug = ? AND isBuiltIn = 0',
      whereArgs: [slug],
    );
  }

  /// Matches skills explicitly invoked via `/slug` or automatically triggered by prompt cues.
  Future<List<AiSkill>> matchSkillsForPrompt(String prompt) async {
    final all = await loadSkills();
    final lower = prompt.toLowerCase();
    final matched = <AiSkill>[];
    final seen = <String>{};

    for (final skill in all) {
      if (!skill.enabled) continue;
      final explicitSlash = RegExp(
        '(^|\\s)/${RegExp.escape(skill.slug)}(\\s|\$)',
        caseSensitive: false,
      ).hasMatch(lower);

      final triggerHit =
          skill.autoActivate &&
          skill.triggers.any(
            (trigger) =>
                trigger.trim().isNotEmpty &&
                lower.contains(trigger.trim().toLowerCase()),
          );

      if ((explicitSlash || triggerHit) && seen.add(skill.slug)) {
        matched.add(skill);
      }
    }

    return matched;
  }
}
