import 'dart:convert';
import 'dart:io';

import 'package:alpha/models/api_key_account.dart';
import 'package:alpha/services/agent_tool_service.dart';
import 'package:alpha/services/database_service.dart';
import 'package:alpha/services/local_ai_service_io.dart';
import 'package:alpha/services/model_discovery_service.dart';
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
    tempDir = await Directory.systemTemp.createTemp('alpha_phase6_');
    await DatabaseService.configureForTest(p.join(tempDir.path, 'phase6.db'));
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
    'FR-6.2: searchSkills drops hardcoded SKILL.md, ranks exact match first, and falls back to README.md',
    () async {
      Uri? capturedSearchUri;
      final mockClient = MockClient((req) async {
        if (req.url.host == 'api.github.com' &&
            req.url.path == '/search/repositories') {
          capturedSearchUri = req.url;
          return http.Response(
            jsonEncode({
              'items': [
                {
                  'full_name': 'other/awesome-graphify-notes',
                  'name': 'awesome-graphify-notes',
                  'description': 'Big unrelated list',
                  'default_branch': 'main',
                  'stargazers_count': 9999,
                },
                {
                  'full_name': 'safishamsi/graphify',
                  'name': 'graphify',
                  'description': 'Turn codebases into a knowledge graph',
                  'default_branch': 'main',
                  'stargazers_count': 320,
                },
              ],
            }),
            200,
          );
        }
        if (req.url.toString().endsWith('/README.md')) {
          return http.Response('# Graphify\nMaps repositories into graphs.', 200);
        }
        return http.Response('Not found', 404);
      });

      final discovery = SkillDiscoveryService(httpClient: mockClient);
      final results = await discovery.searchSkills('graphify');

      expect(capturedSearchUri, isNotNull);
      expect(
        capturedSearchUri!.queryParameters['q']!.toLowerCase(),
        isNot(contains('skill.md')),
      );
      final githubOnly = results
          .where((r) => r.sourceLabel.startsWith('GitHub'))
          .toList();
      expect(githubOnly.first.name, 'graphify');

      final wrapped = await discovery.fetchCandidateMarkdown(githubOnly.first);
      expect(wrapped, startsWith('---'));
      expect(wrapped, contains('Maps repositories into graphs.'));
    },
  );

  test(
    'FR-6.2 & FR-6.3: Progressive Disclosure catalog and .md/.json Import/Export round-trip',
    () async {
      final service = SkillService();
      final initial = await service.loadSkills();
      expect(initial.map((s) => s.slug).toList(), ['find-skills']);

      final catalog = SkillService.buildCatalogSummary(initial);
      expect(catalog, contains('/find-skills'));

      const customMd = '''---
name: flutter-perf
description: Optimizes Flutter build and repaint boundaries.
triggers: ["jank", "fps"]
tags: ["flutter"]
---
# Flutter Perf
1. Avoid unnecessary rebuilds.''';

      final importedMd = await service.importSkillsFromContent(
        customMd,
        fileName: 'flutter-perf.md',
      );
      expect(importedMd.single.slug, 'flutter-perf');

      final all = await service.loadSkills();
      final exportedJson = service.exportAllSkillsJson(all);
      expect(exportedJson, contains(SkillService.bundleSchema));

      await service.deleteSkill('flutter-perf');
      expect(
        (await service.loadSkills()).any((s) => s.slug == 'flutter-perf'),
        isFalse,
      );

      final reimported = await service.importSkillsFromContent(
        exportedJson,
        fileName: 'bundle.json',
      );
      expect(reimported.any((s) => s.slug == 'flutter-perf'), isTrue);
    },
  );

  test(
    'FR-6.2b: AgentToolService parses tool calls, blocks private URLs, and gates install_skill behind confirmation',
    () async {
      const sampleOutput =
          'Searching now...\n${AgentToolService.callStart} {"tool":"install_skill","args":{"url":"curated:graphify"}} ${AgentToolService.callEnd}';
      final parsed = AgentToolService.extractToolCall(sampleOutput);
      expect(parsed, isNotNull);
      expect(parsed!.tool, 'install_skill');
      expect(AgentToolService.stripToolCallBlocks(sampleOutput), 'Searching now...');

      expect(AgentToolService.isSafePublicUrl('http://localhost:8080'), isFalse);
      expect(AgentToolService.isSafePublicUrl('http://127.0.0.1/secret'), isFalse);
      expect(AgentToolService.isSafePublicUrl('http://192.168.1.10/admin'), isFalse);
      expect(AgentToolService.isSafePublicUrl('https://github.com/ngkyann/Alpha'), isTrue);

      final mockHttp = MockClient((req) async {
        return http.Response(
          '<html><head><style>.a{color:red}</style></head><body><script>evil()</script><p>Hello &amp; World</p></body></html>',
          200,
        );
      });
      final skillService = SkillService();
      final agent = AgentToolService(
        skillService: skillService,
        httpClient: mockHttp,
      );

      final fetched = await agent.executeToolCall(
        const AgentToolCall(
          tool: 'fetch_url',
          args: {'url': 'https://example.com/page'},
        ),
        onConfirmInstall: (_) async => false,
      );
      expect(fetched, 'Hello & World');

      // Declined install MUST NOT save into SQLite.
      PendingSkillInstall? seenPending;
      final declinedMsg = await agent.executeToolCall(
        parsed,
        onConfirmInstall: (pending) async {
          seenPending = pending;
          return false;
        },
      );
      expect(seenPending?.slug, 'graphify');
      expect(declinedMsg, contains('cancelled'));
      expect(
        (await skillService.loadSkills()).any((s) => s.slug == 'graphify'),
        isFalse,
      );

      // Approved install saves cleanly into SQLite.
      final approvedMsg = await agent.executeToolCall(
        parsed,
        onConfirmInstall: (_) async => true,
      );
      expect(approvedMsg, contains('Successfully installed'));
      expect(
        (await skillService.loadSkills()).any((s) => s.slug == 'graphify'),
        isTrue,
      );
    },
  );

  test(
    'FR-6.4: ModelDiscoveryService avoids tagging helium or text-only models as Vision',
    () async {
      final mockClient = MockClient((req) async {
        return http.Response(
          jsonEncode({
            'data': [
              {
                'id': 'gemini-helium-flash',
                'name': 'Gemini Helium Flash',
                'architecture': {
                  'input_modalities': ['text'],
                  'output_modalities': ['text'],
                },
              },
              {
                'id': 'helium-free',
                'name': 'Helium Free',
              },
              {
                'id': 'gpt-4o-mini',
                'name': 'GPT-4o Mini',
                'architecture': {
                  'input_modalities': ['text', 'image'],
                  'output_modalities': ['text'],
                },
              },
            ],
          }),
          200,
        );
      });

      final discovery = ModelDiscoveryService(httpClient: mockClient);
      final account = const ApiKeyAccount(
        id: 'or1',
        providerId: 'openrouter',
        label: 'OR',
        apiKey: 'sk-or-test',
      );
      final models = await discovery.getModelsForPool(
        [account],
        forceRefresh: true,
      );

      final heliumText = models.firstWhere((m) => m.name == 'gemini-helium-flash');
      final heliumNoMeta = models.firstWhere((m) => m.name == 'helium-free');
      final visionModel = models.firstWhere((m) => m.name == 'gpt-4o-mini');

      expect(heliumText.supportsVision, isFalse);
      expect(heliumNoMeta.supportsVision, isFalse);
      expect(visionModel.supportsVision, isTrue);
    },
  );

  test(
    'FR-6.5: LocalAiService validates GGUF magic header and copies streams accurately',
    () async {
      final goodFile = File(p.join(tempDir.path, 'sample.gguf'));
      final goodBytes = <int>[
        0x47, 0x47, 0x55, 0x46, // GGUF magic
        0x03, 0x00, 0x00, 0x00,
        ...List.filled(32, 0x2A),
      ];
      await goodFile.writeAsBytes(goodBytes);

      final badHeader = File(p.join(tempDir.path, 'fake.gguf'));
      await badHeader.writeAsBytes(List.filled(32, 0x00));

      final wrongExt = File(p.join(tempDir.path, 'model.bin'));
      await wrongExt.writeAsBytes(goodBytes);

      expect(await LocalAiService.validateGgufHeader(goodFile.path), isTrue);
      expect(await LocalAiService.validateGgufHeader(badHeader.path), isFalse);
      expect(await LocalAiService.validateGgufHeader(wrongExt.path), isFalse);

      final copiedPath = p.join(tempDir.path, 'nested', 'exported.gguf');
      final written = await LocalAiService.copyFileStreamed(
        goodFile.path,
        copiedPath,
      );
      expect(written, goodBytes.length);
      expect(await File(copiedPath).readAsBytes(), goodBytes);
    },
  );
}
