import 'package:sqflite/sqflite.dart';

import '../core/constants.dart';
import '../models/ai_skill.dart';
import 'database_service.dart';

/// Manages Claude-compatible `SKILL.md` skills stored locally in SQLite.
class SkillService {
  final DatabaseService _databaseService;

  SkillService({DatabaseService? databaseService})
    : _databaseService = databaseService ?? DatabaseService();

  static final List<String> _builtInMarkdowns = [
    '''---
name: spec-kit
description: Structured specification-driven workflow (Specify -> Plan -> Tasks -> Verify).
triggers: ["spec", "specification", "architecture", "roadmap", "thiết kế", "kế hoạch", "đặc tả"]
tags: ["planning", "architecture", "spec-kit"]
---
# Spec-Kit Structured Engineering Workflow
When this skill is active:
1. Clarify the exact goal, constraints, and non-goals first.
2. Break the solution into explicit sections: **Specification**, **Architecture & Data Flow**, **Actionable Tasks**, and **Acceptance & Test Criteria**.
3. Surface edge cases, platform differences, and verification steps explicitly before writing implementation details.''',
    '''---
name: ai-memory
description: Persistent cross-session memory extraction and recall.
triggers: ["remember", "memory", "nhớ", "ghi nhớ", "preference", "sở thích", "stack của tôi"]
tags: ["memory", "context", "persistence"]
---
# AI Memory Protocol
When this skill is active:
1. Respect and incorporate the recalled long-term user/project memories naturally without repeating them robotically.
2. When the user shares durable facts (tech stack, coding style, project goals, preferences), acknowledge what is worth remembering concisely.
3. Flag any contradiction between current request and stored memory politely.''',
    '''---
name: graphiti-context
description: Entity-relationship knowledge graph for tracking projects, tools, and dependencies.
triggers: ["graph", "graphiti", "relationship", "liên kết", "dependency", "kiến trúc dự án"]
tags: ["knowledge-graph", "graphiti", "context"]
---
# Knowledge Graph Context
When this skill is active:
1. Reason explicitly over entity relationships (Project -> Uses -> Framework, Service -> DependsOn -> Database).
2. Highlight upstream/downstream impact across linked components before recommending changes.
3. Keep naming and entity references consistent across responses.''',
    '''---
name: find-skills
description: Helps discover, evaluate, and format reusable SKILL.md workflows.
triggers: ["find skill", "tìm skill", "tải skill", "skill mới"]
tags: ["discovery", "skills"]
---
# Find Skills Assistant
When this skill is active:
1. Recommend modular, single-purpose `SKILL.md` instructions using standard YAML frontmatter + Markdown.
2. When drafting a new skill for the user, always output a valid `---` YAML frontmatter block (`name`, `description`, `triggers`, `tags`) followed by clear numbered rules.''',
  ];

  Future<void> ensureBuiltInSkills() async {
    final db = await _databaseService.database;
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

  Future<AiSkill> installFromMarkdown(
    String rawMarkdown, {
    String? fallbackSlug,
    String? sourceUrl,
    bool isBuiltIn = false,
  }) async {
    final skill = AiSkill.parseSkillMarkdown(
      rawMarkdown,
      fallbackSlug: fallbackSlug,
      sourceUrl: sourceUrl,
      isBuiltIn: isBuiltIn,
    );
    final db = await _databaseService.database;
    await db.insert(
      DatabaseConstants.skillsTable,
      skill.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    return skill;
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
