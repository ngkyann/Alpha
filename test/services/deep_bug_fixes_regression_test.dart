import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:alpha/core/api_key_fingerprint.dart';
import 'package:alpha/models/ai_provider_preset.dart';
import 'package:alpha/models/ai_skill.dart';
import 'package:alpha/models/api_key_account.dart';
import 'package:alpha/models/chat_message.dart';
import 'package:alpha/models/conversation.dart';
import 'package:alpha/models/model_stats.dart';
import 'package:alpha/platform/ssrf_guard_stub.dart' as ssrf_web;
import 'package:alpha/services/agent_tool_service.dart';
import 'package:alpha/services/ai_exceptions.dart';
import 'package:alpha/services/api_server_service_io.dart';
import 'package:alpha/services/attachment/utils/archive_utils.dart';
import 'package:alpha/services/context_compression_service.dart';
import 'package:alpha/services/conversation_json_service.dart';
import 'package:alpha/services/database_service.dart';
import 'package:alpha/services/keyboard_shortcuts_service.dart';
import 'package:alpha/services/local_ai_service.dart';
import 'package:alpha/services/memory_service.dart';
import 'package:alpha/services/model_discovery_service.dart';
import 'package:alpha/services/orchestrator.dart';
import 'package:alpha/services/prompt_version_engine.dart';
import 'package:alpha/services/topic_title_service.dart';
import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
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
    tempDir = await Directory.systemTemp.createTemp('alpha_deep_fix_test_');
    await DatabaseService.configureForTest(p.join(tempDir.path, 'deep.db'));
  });

  tearDown(() async {
    await AlphaApiServerService().stop();
    await DatabaseService.resetForTest();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('ApiKeyFingerprint is deterministic and ApiKeyAccount.maskedKey handles short keys', () {
    final fp1 = ApiKeyFingerprint.of('google|https://example.com|AIzaSecret123');
    final fp2 = ApiKeyFingerprint.of('google|https://example.com|AIzaSecret123');
    final fp3 = ApiKeyFingerprint.of('google|https://example.com|AIzaSecret124');
    expect(fp1, fp2);
    expect(fp1, isNot(fp3));
    expect(fp1.length, greaterThanOrEqualTo(8));

    const oneChar = ApiKeyAccount(
      id: 'k1',
      providerId: ProviderRegistry.googleId,
      label: 'Short',
      apiKey: 'x',
    );
    const fourChar = ApiKeyAccount(
      id: 'k2',
      providerId: ProviderRegistry.googleId,
      label: 'Four',
      apiKey: 'abcd',
    );
    expect(oneChar.maskedKey, '••••');
    expect(fourChar.maskedKey, '••••');
  });

  test('AiSkill escapes YAML special chars and generates distinct slugs for non-Latin names', () {
    final md = AiSkill.serializeSkillMarkdown(
      name: 'Skill "Alpha" \\ Line1\nLine2\tEnd',
      description: 'Desc "quoted" \\ test',
      triggers: const ['alpha'],
      tags: const ['test'],
      instructions: '# Body',
    );
    expect(md, contains(r'name: "Skill \"Alpha\" \\ Line1 Line2 End"'));
    final ja = AiSkill.slugify('日本語スキル');
    final ko = AiSkill.slugify('한국어스킬');
    expect(ja, isNot(ko));
    expect(ja, isNotEmpty);
    expect(ko, isNotEmpty);
  });

  test('ModelStats does not confuse gemini with mini or 128b with 8b', () {
    const pro = AvailableAiModel(
      name: 'gemini-2.5-pro',
      displayName: 'Gemini 2.5 Pro',
      description: '',
      providerId: ProviderRegistry.googleId,
      category: ModelCategory.textOut,
      status: ModelStatus.available,
      methods: ['generateContent'],
      isFree: false,
      supportsVision: true,
    );
    expect(PpScoreCalculator.inferCostTier(pro), ModelCostTier.high);

    const large128b = AvailableAiModel(
      name: 'qwen-128b-instruct',
      displayName: 'Qwen 128B',
      description: '',
      providerId: ProviderRegistry.openrouterId,
      category: ModelCategory.textOut,
      status: ModelStatus.available,
      methods: ['chat.completions'],
      isFree: false,
    );
    expect(
      PpScoreCalculator.inferCostTier(large128b),
      isNot(ModelCostTier.low),
    );
  });

  test('Web SSRF guard allows ffmpeg/fdroid/fc2 domains and blocks IPv6 transition bypasses', () {
    expect(ssrf_web.SsrfGuard.isSafePublicUrlSync('https://ffmpeg.org/download.html'), isTrue);
    expect(ssrf_web.SsrfGuard.isSafePublicUrlSync('https://fdroid.org/en/'), isTrue);
    expect(ssrf_web.SsrfGuard.isSafePublicUrlSync('https://fc2.com/'), isTrue);

    expect(ssrf_web.SsrfGuard.isSafePublicUrlSync('http://[::ffff:7f00:1]/'), isFalse);
    expect(ssrf_web.SsrfGuard.isSafePublicUrlSync('http://[64:ff9b::7f00:1]/'), isFalse);
    expect(ssrf_web.SsrfGuard.isSafePublicUrlSync('http://[2002:7f00:0001::]/'), isFalse);
    expect(ssrf_web.SsrfGuard.isSafePublicUrlSync('http://[::127.0.0.1]/'), isFalse);
    expect(ssrf_web.SsrfGuard.isSafePublicUrlSync('http://[fe80::1%25eth0]/'), isFalse);
  });

  test('MemoryService tightens my-prefix capture, skips negated relations, and recalls Vietnamese Unicode', () async {
    final mem = MemoryService();
    expect(await mem.captureFromPrompt('My API key is sk-123456'), isNull);
    expect(await mem.captureFromPrompt('My code crashes on startup'), isNull);

    final fact = await mem.captureFromPrompt('My stack is Flutter and SQLite');
    expect(fact, isNotNull);

    await mem.captureFromPrompt('Remember not to use Java');
    final rels = await mem.loadRelations();
    expect(rels.any((r) => r.object.toLowerCase() == 'java'), isFalse);

    await mem.saveMemory(content: 'Ưu tiên kiến trúc sạch và hiệu năng cao');
    final recalled = await mem.recallContext('ưu tiên hiệu năng');
    expect(recalled.any((r) => r.contains('hiệu năng')), isTrue);
  });

  test('Temporary chat branches inherit expiry and deleteAssistantMessagesAfter ignores mutable rowid', () async {
    final db = DatabaseService();
    final expiresAt = DateTime.now()
        .add(const Duration(hours: 12))
        .millisecondsSinceEpoch;
    final tempConv = await db.createConversation(
      title: 'Temp',
      expiresAt: expiresAt,
      extendedDayCount: 1,
      lastExtendedAt: DateTime.now().millisecondsSinceEpoch,
    );
    final u1 = ChatMessage(id: 'u1', role: ChatRole.user, content: 'One');
    final a1 = ChatMessage(id: 'a1', parentId: 'u1', role: ChatRole.assistant, content: 'Reply 1');
    final u2 = ChatMessage(id: 'u2', parentId: 'a1', role: ChatRole.user, content: 'Two');
    final a2 = ChatMessage(id: 'a2', parentId: 'u2', role: ChatRole.assistant, content: 'Reply 2');
    final oldV = ChatMessage(
      id: 'a1_old',
      parentId: 'u1',
      role: ChatRole.assistant,
      content: 'Old inactive reply',
      versionGroupId: 'vg_u1',
      versionIndex: 1,
      isActiveVersion: false,
    );
    await db.saveMessages([u1, oldV, a1, u2, a2], conversationId: tempConv.id);

    final compressedBranch = await db.createCompressedConversationBranch(
      source: tempConv,
      selectedMessage: u2,
      contextSummary: 'Summary',
      branchTitle: 'Temp Branch',
    );
    expect(compressedBranch.expiresAt, expiresAt);
    expect(compressedBranch.extendedDayCount, 1);

    final fullBranch = await db.createConversationBranch(
      source: tempConv,
      upToMessageId: u2.id,
      sourceMessages: [u1, a1, u2],
      branchTitle: 'Full Temp Branch',
    );
    expect(fullBranch.expiresAt, expiresAt);

    // Mutate order via persistConversationVersions (which avoids INSERT OR REPLACE)
    // and delete active assistant replies after u1 -> must keep u1, oldV, u2 and delete a1, a2.
    await db.persistConversationVersions(tempConv.id, [u1, oldV, a1, u2, a2]);
    await db.deleteAssistantMessagesAfter(tempConv.id, u1.id);
    final remaining = await db.getMessages(tempConv.id);
    final remainingIds = remaining.map((m) => m.id).toSet();
    expect(remainingIds, containsAll(['u1', 'a1_old', 'u2']));
    expect(remainingIds, isNot(contains('a1')));
    expect(remainingIds, isNot(contains('a2')));
  });

  test('PromptVersionEngine forks downstream prompt into its own group without corrupting root group', () {
    final u1 = ChatMessage(id: 'u1', role: ChatRole.user, content: '1+1?');
    final a1 = ChatMessage(id: 'a1', parentId: 'u1', role: ChatRole.assistant, content: '2');
    final u2 = ChatMessage(id: 'u2', parentId: 'a1', role: ChatRole.user, content: 'double it');
    final a2 = ChatMessage(id: 'a2', parentId: 'u2', role: ChatRole.assistant, content: '4');

    final firstFork = PromptVersionEngine.forkPromptVersion(
      allMessages: [u1, a1, u2, a2],
      targetMessageId: 'u1',
      editedPrompt: u1.copyWith(content: '2+2?'),
      autoRecall: true,
    );
    final clonedU2 = firstFork.allMessages.firstWhere(
      (m) => m.isActiveVersion && m.role == ChatRole.user && m.content == 'double it',
    );
    final secondFork = PromptVersionEngine.forkPromptVersion(
      allMessages: firstFork.allMessages,
      targetMessageId: clonedU2.id,
      editedPrompt: clonedU2.copyWith(content: 'triple it'),
      autoRecall: true,
    );
    expect(secondFork.groupId, 'vg_${clonedU2.id}');
    expect(secondFork.groupId, isNot(firstFork.groupId));
  });

  test('KeyboardShortcutsService prevents duplicate bindings on collision', () async {
    SharedPreferences.setMockInitialValues({
      'keyboard_shortcuts_v2': jsonEncode({
        'palette': 'Ctrl + F',
        'search': 'Ctrl + F',
      }),
    });
    final svc = KeyboardShortcutsService();
    final loaded = await svc.load();
    final values = loaded.values.where((v) => v.isNotEmpty).toList();
    expect(values.toSet().length, values.length);
  });

  test('BoundedOutputStream stops ZIP bomb decompression and ArchiveUtils rejects duplicates', () {
    final sink = BoundedOutputStream(maxBytes: 10, entryName: 'bomb.bin');
    sink.writeBytes([1, 2, 3, 4, 5, 6]);
    expect(
      () => sink.writeBackReference(2, 10),
      throwsA(isA<ArchiveExtractionException>()),
    );

    // Build a raw ZIP with two distinct local+central directory headers sharing "dup.txt"
    // (Archive.addFile in package:archive overwrites duplicate names in memory).
    final nameBytes = utf8.encode('dup.txt');
    final data1 = utf8.encode('hi');
    final data2 = utf8.encode('yo');
    final crc1 = getCrc32(data1);
    final crc2 = getCrc32(data2);
    final out = BytesBuilder();
    void u16(int v) => out.add([v & 0xff, (v >> 8) & 0xff]);
    void u32(int v) => out.add([
      v & 0xff,
      (v >> 8) & 0xff,
      (v >> 16) & 0xff,
      (v >> 24) & 0xff,
    ]);
    void localHeader(int crc, List<int> data) {
      u32(0x04034b50);
      u16(20);
      u16(0);
      u16(0);
      u16(0);
      u16(0);
      u32(crc);
      u32(data.length);
      u32(data.length);
      u16(nameBytes.length);
      u16(0);
      out.add(nameBytes);
      out.add(data);
    }
    void centralHeader(int crc, List<int> data, int offset) {
      u32(0x02014b50);
      u16(20);
      u16(20);
      u16(0);
      u16(0);
      u16(0);
      u16(0);
      u32(crc);
      u32(data.length);
      u32(data.length);
      u16(nameBytes.length);
      u16(0);
      u16(0);
      u16(0);
      u16(0);
      u32(0);
      u32(offset);
      out.add(nameBytes);
    }
    const off1 = 0;
    localHeader(crc1, data1);
    final off2 = out.length;
    localHeader(crc2, data2);
    final cdStart = out.length;
    centralHeader(crc1, data1, off1);
    centralHeader(crc2, data2, off2);
    final cdSize = out.length - cdStart;
    u32(0x06054b50);
    u16(0);
    u16(0);
    u16(2);
    u16(2);
    u32(cdSize);
    u32(cdStart);
    u16(0);

    expect(
      () => ArchiveUtils.decode(out.toBytes()),
      throwsA(isA<ArchiveExtractionException>()),
    );
  });

  test('AiErrorClassifier, TopicTitleService, ContextCompression, and Orchestrator regressions', () async {
    final networkErr = AiErrorClassifier.fromHttpStatus(
      statusCode: 0,
      bodyMessage: 'Failed to fetch',
    );
    expect(networkErr.kind, AiErrorKind.networkOrCors);
    expect(networkErr.allowsFallback, isTrue);

    final redacted = AiErrorClassifier.redactSecrets(
      'bad csk-1234567890abcdef and github_pat_12345678901234567890',
    );
    expect(redacted, isNot(contains('csk-1234567890abcdef')));
    expect(redacted, isNot(contains('github_pat_12345678901234567890')));

    expect(
      TopicTitleService.sanitizeTitle('<think>internal</think> Dart Stream Fix'),
      'Dart Stream Fix',
    );

    final u1 = ChatMessage(id: 'c1', role: ChatRole.user, content: 'hi');
    final conv = Conversation(
      id: 'conv1',
      title: 'T',
      createdAt: 0,
      updatedAt: 0,
      compressedUpToMessageId: 'c1',
      contextSummary: 'prev',
    );
    expect(
      ContextCompressionService.activeMessagesForPayload(
        messages: [u1],
        conversation: conv,
      ),
      isEmpty,
    );

    final orchestrator = Orchestrator(LocalAiService());
    final decision = await orchestrator.orchestrate(
      userInput: 'How do I parse JWT token expiry in Dart?',
      availableModels: const [],
      captureMemory: false,
    );
    expect(decision.isSensitivePrompt, isFalse);

    // Import empty conversation array fails cleanly.
    final jsonSvc = ConversationJsonService();
    expect(
      () => jsonSvc.importFromDecodedPayload({'conversations': []}),
      throwsA(isA<FormatException>()),
    );
  });

  test('Local API Gateway returns 400 for invalid UTF-8 / non-bool stream and disables memory capture', () async {
    final server = AlphaApiServerService();
    await server.start(port: 0, allowLan: false);
    final base = 'http://127.0.0.1:${server.port}';

    final badUtf8 = await http.post(
      Uri.parse('$base/v1/chat/completions'),
      headers: {
        'Authorization': 'Bearer ${server.token}',
        'Content-Type': 'application/json',
      },
      body: const [0xFF, 0xFE, 0xFD],
    );
    expect(badUtf8.statusCode, 400);

    final badStream = await http.post(
      Uri.parse('$base/v1/chat/completions'),
      headers: {
        'Authorization': 'Bearer ${server.token}',
        'Content-Type': 'application/json',
      },
      body: jsonEncode({
        'stream': 'yes',
        'messages': [
          {'role': 'user', 'content': 'Remember my stack is Rust'},
        ],
      }),
    );
    expect(badStream.statusCode, 400);
    expect(await MemoryService().loadMemories(), isEmpty);
  });

  test('Round-2 re-audit regressions: Ollama tags, octal SSRF, ZIP symlink, HTML entities, Vietnamese negation, imported paths, HTTP 408', () async {
    // 1. Ollama tags with provider-matching prefixes stay routed to Ollama.
    final parsed = ProviderRegistry.parseManualModelInput(
      'qwen:7b',
      preferredProviderId: 'ollama',
    );
    expect(parsed.providerId, 'ollama');
    expect(parsed.modelId, 'qwen:7b');

    // 2. Single-token octal IPv4 and Teredo/NAT64-local IPv6 SSRF bypasses blocked.
    expect(ssrf_web.SsrfGuard.isSafePublicUrlSync('http://017700000001/'), isFalse);
    expect(ssrf_web.SsrfGuard.isSafePublicUrlSync('http://01200000001/'), isFalse);
    expect(ssrf_web.SsrfGuard.isSafePublicUrlSync('http://[2001::1]/'), isFalse);
    expect(ssrf_web.SsrfGuard.isSafePublicUrlSync('http://[64:ff9b:1::1]/'), isFalse);
    expect(ssrf_web.SsrfGuard.isSafePublicUrlSync('http://198.18.0.1/'), isFalse);

    // 3. Adversarial HTML numeric entities do not crash htmlToReadableText.
    expect(
      AgentToolService.htmlToReadableText('<p>ok &#x110000; &#999999999999; &#xD800; &#65;</p>'),
      'ok A',
    );

    // 4. HTTP 408 maps to timeout (allowsFallback: true); 400 "does not exist" stays badRequest.
    final timeout408 = AiErrorClassifier.fromHttpStatus(
      statusCode: 408,
      bodyMessage: 'Request Timeout',
    );
    expect(timeout408.kind, AiErrorKind.timeout);
    expect(timeout408.allowsFallback, isTrue);
    final bad400 = AiErrorClassifier.fromHttpStatus(
      statusCode: 400,
      bodyMessage: 'Field foo does not exist in schema',
    );
    expect(bad400.kind, AiErrorKind.badRequest);

    // 5. ZIP pre-scanner rejects UNIX symlink entries (0xA000) before ZipDecoder runs.
    final nameBytes = utf8.encode('link.txt');
    final targetBytes = utf8.encode('/etc/passwd');
    final crc = getCrc32(targetBytes);
    final zipOut = BytesBuilder();
    void u16(int v) => zipOut.add([v & 0xff, (v >> 8) & 0xff]);
    void u32(int v) => zipOut.add([
      v & 0xff,
      (v >> 8) & 0xff,
      (v >> 16) & 0xff,
      (v >> 24) & 0xff,
    ]);
    u32(0x04034b50); u16(20); u16(0); u16(0); u16(0); u16(0);
    u32(crc); u32(targetBytes.length); u32(targetBytes.length);
    u16(nameBytes.length); u16(0);
    zipOut.add(nameBytes); zipOut.add(targetBytes);
    final cdStart = zipOut.length;
    u32(0x02014b50);
    u16((3 << 8) | 20); // UNIX versionMadeBy
    u16(20); u16(0); u16(0); u16(0); u16(0);
    u32(crc); u32(targetBytes.length); u32(targetBytes.length);
    u16(nameBytes.length); u16(0); u16(0); u16(0); u16(0);
    u32(0xa1ff << 16); // S_IFLNK (0xa000)
    u32(0);
    zipOut.add(nameBytes);
    final cdSize = zipOut.length - cdStart;
    u32(0x06054b50); u16(0); u16(0); u16(1); u16(1);
    u32(cdSize); u32(cdStart); u16(0);
    expect(
      () => ArchiveUtils.decode(zipOut.toBytes()),
      throwsA(isA<ArchiveExtractionException>()),
    );

    // 6. Vietnamese negation "đừng" prevents false "User uses Java" relation.
    await MemoryService().captureFromPrompt('Hãy nhớ đừng dùng Java');
    final rels = await MemoryService().loadRelations();
    expect(
      rels.where((r) => r.object.toLowerCase() == 'java'),
      isEmpty,
    );

    // 7. Imported JSON strips arbitrary non-web:// host filesystem attachment paths.
    final jsonSvc = ConversationJsonService();
    final importRes = await jsonSvc.importFromDecodedPayload({
      'conversations': [
        {
          'id': 'imp1',
          'title': 'Imported Path Check',
          'createdAt': 1000,
          'updatedAt': 1000,
          'messages': [
            {
              'id': 'm1',
              'role': 'user',
              'content': 'check',
              'attachments': [
                {
                  'id': 'a1',
                  'name': 'secret.txt',
                  'path': '/etc/passwd',
                  'mimeType': 'text/plain',
                  'size': 10,
                },
              ],
            },
          ],
        },
      ],
    });
    expect(importRes.importedCount, 1);
    final importedMsgs = await DatabaseService().getMessages(
      importRes.conversations.first.id,
    );
    expect(importedMsgs.first.attachments.first.path, isEmpty);
  });
}
