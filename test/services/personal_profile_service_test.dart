import 'dart:io';

import 'package:alpha/models/chat_message.dart';
import 'package:alpha/models/personal_profile.dart';
import 'package:alpha/screens/chat/prompt_service.dart';
import 'package:alpha/services/atl_service.dart';
import 'package:alpha/services/database_service.dart';
import 'package:alpha/services/personal_profile_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../helpers/test_app_wrapper.dart';

void main() {
  late Directory tempDir;
  late DatabaseService db;
  late PersonalProfileService profileService;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    await resetTestPreferences();
    tempDir = await Directory.systemTemp.createTemp('alpha_profile_test_');
    await DatabaseService.configureForTest(p.join(tempDir.path, 'profile.db'));
    db = DatabaseService();
    profileService = PersonalProfileService(databaseService: db);
  });

  tearDown(() async {
    await DatabaseService.resetForTest();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test(
    'refreshFromConversations extracts normal chats and strictly excludes 24h Temporary Chats',
    () async {
      final normal = await db.createConversation(title: 'Normal');
      await db.saveMessage(
        ChatMessage(
          role: ChatRole.user,
          content: 'My name is An. I love building apps with Flutter and Python.',
        ),
        conversationId: normal.id,
      );
      await db.saveMessage(
        ChatMessage(
          role: ChatRole.user,
          content: 'Can you fix this Dart bug in my API test?',
        ),
        conversationId: normal.id,
      );

      final temp = await db.createConversation(
        title: 'Temp',
        expiresAt: DateTime.now()
            .add(const Duration(hours: 24))
            .millisecondsSinceEpoch,
      );
      await db.saveMessage(
        ChatMessage(
          role: ChatRole.user,
          content: 'My name is SecretTemp. Let us write Docker and Rust code.',
        ),
        conversationId: temp.id,
      );

      final snapshot = await profileService.refreshFromConversations();
      final combined = snapshot.items.map((i) => i.text).join('\n');

      expect(combined, contains('An'));
      expect(combined, contains('Flutter'));
      expect(combined, contains('Python'));
      expect(combined, isNot(contains('SecretTemp')));
      expect(combined, isNot(contains('Docker')));
      expect(combined, isNot(contains('Rust')));
    },
  );

  test('Habit-aware greeting notices late app opens and handles cold start', () async {
    // Cold start morning greeting.
    final morning = await profileService.buildGreeting(
      isVi: false,
      now: DateTime(2026, 12, 23, 8, 30), // Wednesday morning
      seed: 0,
    );
    expect(morning.toLowerCase(), contains('morning'));

    // Record 3 opens at 20:00 then check at 22:00 (2 hours later than habit).
    for (var i = 0; i < 3; i++) {
      await profileService.recordAppOpen(now: DateTime(2026, 12, 20 + i, 20, 0));
    }
    final lateGreetingVi = await profileService.buildGreeting(
      isVi: true,
      now: DateTime(2026, 12, 24, 22, 15),
      seed: 0,
    );
    expect(lateGreetingVi, contains('20h'));

    final lateGreetingEn = await profileService.buildGreeting(
      isVi: false,
      now: DateTime(2026, 12, 24, 22, 15),
      seed: 0,
    );
    expect(lateGreetingEn.toLowerCase(), contains('20h'));
  });

  test(
    'buildPromptContext and PromptService enforce strict opt-in (no leakage when OFF)',
    () async {
      await profileService.addItem(
        category: PersonalProfileCategory.coding,
        text: 'Prefers concise Dart examples',
      );

      final offCtx = await profileService.buildPromptContext(useInChat: false);
      expect(offCtx, isEmpty);

      final onCtx = await profileService.buildPromptContext(useInChat: true);
      expect(onCtx, hasLength(1));
      expect(onCtx.first, contains('Prefers concise Dart examples'));

      final promptService = PromptService(atlService: AtlService());
      final promptWithoutProfile = await promptService.buildSystemPrompt(
        'Hello',
        concise: true,
        personalProfileContext: offCtx,
      );
      expect(promptWithoutProfile, isNot(contains('HỒ SƠ CÁ NHÂN')));
      expect(promptWithoutProfile, isNot(contains('Prefers concise Dart')));

      final promptWithProfile = await promptService.buildSystemPrompt(
        'Hello',
        concise: true,
        personalProfileContext: onCtx,
      );
      expect(promptWithProfile, contains('HỒ SƠ CÁ NHÂN'));
      expect(promptWithProfile, contains('Prefers concise Dart examples'));
    },
  );
}
