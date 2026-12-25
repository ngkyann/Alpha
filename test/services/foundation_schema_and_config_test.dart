import 'dart:convert';
import 'dart:io';

import 'package:alpha/core/constants.dart';
import 'package:alpha/models/ai_generation_config.dart';
import 'package:alpha/models/chat_message.dart';
import 'package:alpha/services/conversation_json_service.dart';
import 'package:alpha/services/database_service.dart';
import 'package:alpha/services/openai_compatible_client.dart';
import 'package:alpha/services/settings_service.dart';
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
    tempDir = await Directory.systemTemp.createTemp('alpha_phase1_');
  });

  tearDown(() async {
    await DatabaseService.resetForTest();
    if (await tempDir.exists()) {
      try {
        await tempDir.delete(recursive: true);
      } on FileSystemException {
        // Ignore transient Windows SQLite lock.
      }
    }
  });

  test('FR-1.1: SQLite v8 migrates cleanly to v9 without data loss and adds columns/indexes', () async {
    final dbPath = p.join(tempDir.path, 'legacy_v8.db');

    // Seed an authentic schema v8 database with pre-existing rows.
    final legacyDb = await openDatabase(
      dbPath,
      version: 8,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE conversations(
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
            compressionDeclined INTEGER NOT NULL DEFAULT 0
          )
        ''');
        await db.execute('''
          CREATE TABLE messages(
            id TEXT PRIMARY KEY,
            conversationId TEXT NOT NULL,
            parentId TEXT,
            role TEXT NOT NULL,
            content TEXT NOT NULL,
            attachments TEXT NOT NULL DEFAULT '[]',
            timestamp INTEGER NOT NULL,
            modelLabel TEXT
          )
        ''');
      },
    );

    const oldTs = 1700000000000;
    await legacyDb.insert('conversations', {
      'id': 'c_old',
      'title': 'Existing v8 chat',
      'createdAt': oldTs,
      'updatedAt': oldTs,
      'isArchived': 0,
      'isPinned': 1,
    });
    await legacyDb.insert('messages', {
      'id': 'm_old_u',
      'conversationId': 'c_old',
      'role': 'user',
      'content': '1+1=?',
      'attachments': '[]',
      'timestamp': oldTs,
    });
    await legacyDb.close();

    // Reopen through DatabaseService (triggers v8 -> v9 migration).
    expect(DatabaseConstants.databaseVersion, 9);
    await DatabaseService.configureForTest(dbPath);
    final dbService = DatabaseService();
    final db = await dbService.database;

    expect(await db.getVersion(), 9);

    final conv = await dbService.getConversation('c_old');
    expect(conv, isNotNull);
    expect(conv!.title, 'Existing v8 chat');
    expect(conv.isPinned, isTrue);
    expect(conv.isTemporary, isFalse);
    expect(conv.extendedDayCount, 0);
    expect(conv.lastExtendedAt, isNull);

    final msgs = await dbService.getMessages('c_old');
    expect(msgs, hasLength(1));
    expect(msgs.single.content, '1+1=?');
    expect(msgs.single.versionIndex, 1);
    expect(msgs.single.isActiveVersion, isTrue);
    expect(msgs.single.versionGroupId, isNull);
    expect(msgs.single.branchParentVersionId, isNull);

    final indexes = await db.rawQuery(
      "SELECT name FROM sqlite_master WHERE type = 'index'",
    );
    final indexNames = indexes.map((r) => r['name']).toSet();
    expect(indexNames, contains('idx_conversations_expires'));
    expect(indexNames, contains('idx_messages_version_group'));
  });

  test('FR-1.2 & 1.5 & 1.6: WorkMode, Alpha AI rename, custom model, Bubble & Wake Word settings', () async {
    expect(LocalAiConstants.modelName, 'Alpha AI');
    expect(LocalAiConstants.modelFileName, 'Monitor.gguf');

    final settings = SettingsService();
    // Defaults
    expect(await settings.getWorkMode(), WorkMode.chat);
    expect(await settings.getCustomLocalModelPath(), isNull);
    expect(await settings.getCustomLocalModelName(), isNull);
    expect(await settings.getBubbleEnabled(), isFalse);
    expect(await settings.getBubbleAutoTuckSeconds(), 5);
    expect(await settings.getWakeWordEnabled(), isFalse);
    expect(await settings.getWakeWordPhrase(), 'Hey Alpha');
    expect(await settings.getWakeWordAutoListenPrompt(), isFalse);

    // WorkMode
    await settings.saveWorkMode(WorkMode.dev);
    expect(await settings.getWorkMode(), WorkMode.dev);

    // Custom local model keys
    await settings.saveCustomLocalModelPath('/models/custom.gguf');
    await settings.saveCustomLocalModelName('Custom Local');
    expect(await settings.getCustomLocalModelPath(), '/models/custom.gguf');
    expect(await settings.getCustomLocalModelName(), 'Custom Local');
    await settings.saveCustomLocalModelPath(null);
    await settings.saveCustomLocalModelName('');
    expect(await settings.getCustomLocalModelPath(), isNull);
    expect(await settings.getCustomLocalModelName(), isNull);

    // Bubble auto-tuck clamping (aligned with FloatingBubbleController 2..30s)
    await settings.saveBubbleEnabled(true);
    await settings.saveBubbleAutoTuckSeconds(0);
    expect(await settings.getBubbleEnabled(), isTrue);
    expect(await settings.getBubbleAutoTuckSeconds(), 2);
    await settings.saveBubbleAutoTuckSeconds(999);
    expect(await settings.getBubbleAutoTuckSeconds(), 30);

    // Wake word validation (English ASCII >= 2 words)
    await settings.saveWakeWordEnabled(true);
    await settings.saveWakeWordPhrase('  Hello   Alpha  ');
    expect(await settings.getWakeWordEnabled(), isTrue);
    expect(await settings.getWakeWordPhrase(), 'Hello Alpha');
    await settings.saveWakeWordAutoListenPrompt(true);
    expect(await settings.getWakeWordAutoListenPrompt(), isTrue);

    expect(SettingsService.isValidWakeWordPhrase('Alpha'), isFalse);
    expect(SettingsService.isValidWakeWordPhrase('Alpha ơi'), isFalse);
    expect(SettingsService.isValidWakeWordPhrase('Hey 123'), isFalse);
    expect(SettingsService.isValidWakeWordPhrase('Ok Assistant'), isTrue);
    await expectLater(
      settings.saveWakeWordPhrase('Xin chào Alpha'),
      throwsArgumentError,
    );
  });

  test('FR-1.3: AiGenerationConfig presets, clamping, serialization & OpenAI forwarding', () async {
    expect(AiGenerationConfig.balanced.hasOverrides, isFalse);
    expect(AiGenerationConfig.precise.temperature, 0.1);
    expect(AiGenerationConfig.creative.temperature, 0.9);

    final clamped = const AiGenerationConfig(
      preset: AiGenerationPreset.custom,
      temperature: 5.0,
      topP: -0.5,
      topK: 999,
      maxOutputTokens: 10,
      contextLimit: 500,
      reasoningMode: true,
      webSearchMode: true,
    ).normalized();
    expect(clamped.temperature, 2.0);
    expect(clamped.topP, 0.0);
    expect(clamped.topK, 200);
    expect(clamped.maxOutputTokens, 64);
    expect(clamped.contextLimit, 1024);

    final decoded = AiGenerationConfig.fromMap(clamped.toMap());
    expect(decoded, clamped);

    Map<String, dynamic>? capturedBody;
    final mockClient = MockClient((request) async {
      capturedBody = jsonDecode(request.body) as Map<String, dynamic>;
      return http.Response(
        'data: {"choices":[{"delta":{"content":"ok"}}]}\ndata: [DONE]\n',
        200,
        headers: {'content-type': 'text/event-stream'},
      );
    });

    final client = OpenAiCompatibleClient(
      apiKey: 'sk-test',
      baseUrl: 'https://api.example.com/v1',
      model: 'gpt-test',
      httpClient: mockClient,
    );

    final chunks = await client.sendStream(
      [ChatMessage(role: ChatRole.user, content: 'Hi')],
      generationConfig: const AiGenerationConfig(
        preset: AiGenerationPreset.precise,
        temperature: 0.1,
        topP: 0.85,
        maxOutputTokens: 512,
      ),
    ).toList();

    expect(chunks.join(), 'ok');
    expect(capturedBody?['temperature'], 0.1);
    expect(capturedBody?['top_p'], 0.85);
    expect(capturedBody?['max_tokens'], 512);
  });

  test('FR-1.4: Temporary Conversation helpers, prompt version DB & JSON v2/v1 round-trip', () async {
    final dbPath = p.join(tempDir.path, 'phase1_v9.db');
    await DatabaseService.configureForTest(dbPath);
    final db = DatabaseService();
    final jsonService = ConversationJsonService(databaseService: db);

    final now = DateTime(2026, 12, 23, 12, 0);
    final expiresAt = now.add(const Duration(hours: 24)).millisecondsSinceEpoch;
    final tempConv = await db.createConversation(
      title: 'Temp 24h',
      expiresAt: expiresAt,
      extendedDayCount: 1,
      lastExtendedAt: now.subtract(const Duration(days: 1)).millisecondsSinceEpoch,
    );
    expect(tempConv.isTemporary, isTrue);
    expect(tempConv.isExpiredAt(now), isFalse);
    expect(tempConv.isExpiredAt(now.add(const Duration(hours: 24))), isTrue);
    expect(tempConv.remainingTimeAt(now)?.inHours, 24);
    expect(tempConv.canExtendOn(now), isTrue);
    expect(
      tempConv.copyWith(lastExtendedAt: now.millisecondsSinceEpoch).canExtendOn(now),
      isFalse,
    );
    expect(tempConv.copyWith(clearExpiry: true).isTemporary, isFalse);

    final msgA1 = ChatMessage(
      id: 'a1',
      role: ChatRole.user,
      content: '1+1=?',
      versionGroupId: 'grp_a',
      versionIndex: 1,
      isActiveVersion: false,
    );
    final msgA2 = ChatMessage(
      id: 'a2',
      role: ChatRole.user,
      content: '2+2=?',
      versionGroupId: 'grp_a',
      versionIndex: 2,
      isActiveVersion: true,
      branchParentVersionId: 'a1',
    );
    await db.saveMessages([msgA1, msgA2], conversationId: tempConv.id);

    final loadedMsgs = await db.getMessages(tempConv.id);
    expect(loadedMsgs, hasLength(2));
    expect(loadedMsgs[0].versionGroupId, 'grp_a');
    expect(loadedMsgs[0].isActiveVersion, isFalse);
    expect(loadedMsgs[1].versionIndex, 2);
    expect(loadedMsgs[1].branchParentVersionId, 'a1');

    // JSON export & re-import remaps IDs & preserves v9 fields cleanly.
    final exported = jsonService.encodeSingle(
      conversation: tempConv,
      messages: loadedMsgs,
    );
    expect(exported, contains(ConversationJsonService.schemaVersion));

    final imported = await jsonService.importFromJsonString(exported);
    expect(imported.importedCount, 1);
    final clonedConv = imported.conversations.single;
    expect(clonedConv.id, isNot(tempConv.id));
    expect(clonedConv.expiresAt, expiresAt);
    expect(clonedConv.extendedDayCount, 1);

    final clonedMsgs = await db.getMessages(clonedConv.id);
    expect(clonedMsgs, hasLength(2));
    expect(clonedMsgs[0].versionGroupId, isNot('grp_a'));
    expect(clonedMsgs[0].versionGroupId, clonedMsgs[1].versionGroupId);
    expect(clonedMsgs[1].branchParentVersionId, clonedMsgs[0].id);
    expect(clonedMsgs[0].isActiveVersion, isFalse);
    expect(clonedMsgs[1].isActiveVersion, isTrue);

    // Backward-compatible import of legacy v1 JSON lacking v9 fields.
    const legacyV1Json = '''
    {
      "schema": "alpha_conversation_export_v1",
      "conversations": [
        {
          "conversation": {"id": "old1", "title": "Legacy V1"},
          "messages": [
            {"id": "m1", "role": "user", "content": "hello v1"}
          ]
        }
      ]
    }
    ''';
    final legacyResult = await jsonService.importFromJsonString(legacyV1Json);
    expect(legacyResult.importedCount, 1);
    expect(legacyResult.conversations.single.isTemporary, isFalse);
    final legacyMsgs = await db.getMessages(legacyResult.conversations.single.id);
    expect(legacyMsgs.single.versionIndex, 1);
    expect(legacyMsgs.single.isActiveVersion, isTrue);
  });
}
