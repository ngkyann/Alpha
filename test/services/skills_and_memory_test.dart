import 'dart:convert';
import 'dart:io';

import 'package:alpha/models/ai_skill.dart';
import 'package:alpha/services/database_service.dart';
import 'package:alpha/services/memory_service.dart';
import 'package:alpha/services/skill_discovery_service.dart';
import 'package:alpha/services/skill_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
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
    tempDir = await Directory.systemTemp.createTemp('alpha_skills_mem_test_');
    await DatabaseService.configureForTest(p.join(tempDir.path, 'skills.db'));
  });

  tearDown(() async {
    await DatabaseService.resetForTest();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('AiSkill parses Claude SKILL.md YAML frontmatter and SkillService matches triggers', () async {
    const rawSkill = '''
---
name: api-architect
description: Designs clean REST and OpenAI-compatible HTTP APIs.
triggers: ["rest api", "http server"]
tags: ["api", "backend"]
---
# API Architect
1. Return standard status codes and clear error payloads.
''';
    final parsed = AiSkill.parseSkillMarkdown(rawSkill);
    expect(parsed.slug, 'api-architect');
    expect(parsed.triggers, ['rest api', 'http server']);
    expect(parsed.instructions, contains('API Architect'));

    final service = SkillService();
    final builtIns = await service.loadSkills();
    expect(builtIns.map((s) => s.slug).toList(), ['find-skills']);
    expect(
      SkillDiscoveryService.curatedCatalog.map((c) => c.slug),
      containsAll(['spec-kit', 'ai-memory', 'graphiti-context', 'graphify']),
    );

    await service.installFromMarkdown(rawSkill);
    final matchedBySlash = await service.matchSkillsForPrompt('/api-architect help');
    expect(matchedBySlash.map((s) => s.slug), contains('api-architect'));

    final matchedByTrigger = await service.matchSkillsForPrompt(
      'Build an HTTP server endpoint',
    );
    expect(matchedByTrigger.map((s) => s.slug), contains('api-architect'));
  });

  test('SkillDiscoveryService searches GitHub and fetches raw SKILL.md from repo URL', () async {
    final mockHttp = MockClient((request) async {
      if (request.url.host == 'api.github.com') {
        return http.Response(
          jsonEncode({
            'items': [
              {
                'full_name': 'example/claude-memory-skill',
                'name': 'claude-memory-skill',
                'description': 'Memory skill for Claude agents',
                'default_branch': 'main',
                'stargazers_count': 420,
              },
            ],
          }),
          200,
        );
      }
      if (request.url.toString() ==
          'https://raw.githubusercontent.com/example/claude-memory-skill/main/SKILL.md') {
        return http.Response(
          '---\nname: claude-memory-skill\ndescription: Remote memory skill\n---\nUse persistent memory.',
          200,
        );
      }
      return http.Response('Not found', 404);
    });

    final discovery = SkillDiscoveryService(httpClient: mockHttp);
    final hits = await discovery.searchSkills('memory');
    expect(hits.any((c) => c.slug == 'claude-memory-skill'), isTrue);

    expect(
      SkillDiscoveryService.normalizeGitHubUrl(
        'https://github.com/example/claude-memory-skill',
      ),
      'https://raw.githubusercontent.com/example/claude-memory-skill/main/SKILL.md',
    );

    final remoteCandidate = hits.firstWhere(
      (c) => c.slug == 'claude-memory-skill',
    );
    final md = await discovery.fetchCandidateMarkdown(remoteCandidate);
    expect(md, contains('Remote memory skill'));
  });

  test('MemoryService captures facts, builds Graphiti-style relations, and recalls context', () async {
    final memoryService = MemoryService();
    final saved = await memoryService.captureFromPrompt(
      'Remember that I use Flutter for cross-platform apps',
    );
    expect(saved, isNotNull);

    final memories = await memoryService.loadMemories();
    final relations = await memoryService.loadRelations();
    expect(memories.single.content, contains('Flutter'));
    expect(relations.single.displayTriple, 'User —[uses]→ Flutter');

    final recalled = await memoryService.recallContext('Help with my Flutter UI');
    expect(recalled.any((r) => r.contains('Flutter')), isTrue);
  });
}
