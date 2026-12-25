import 'dart:io';

import 'package:alpha/services/custom_shortcuts_service.dart';
import 'package:alpha/services/database_service.dart';
import 'package:alpha/services/keyboard_shortcuts_service.dart';
import 'package:alpha/services/local_ai_service.dart';
import 'package:alpha/services/memory_service.dart';
import 'package:alpha/services/orchestrator.dart';
import 'package:alpha/services/settings_service.dart';
import 'package:flutter_test/flutter_test.dart';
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
    tempDir = await Directory.systemTemp.createTemp('alpha_recall_short_');
    await DatabaseService.configureForTest(p.join(tempDir.path, 'test.db'));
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

  test('Auto-Recall toggle in Settings controls Orchestrator memory injection', () async {
    final settings = SettingsService();
    expect(await settings.getAutoRecallEnabled(), isTrue);

    final memoryService = MemoryService();
    await memoryService.saveMemory(
      content: 'User prefers clean Riverpod architecture on Flutter',
      entity: 'Flutter',
      category: 'preference',
    );

    final orchestrator = Orchestrator(
      LocalAiService(),
      memoryService: memoryService,
    );

    final withRecall = await orchestrator.orchestrate(
      userInput: 'Design Flutter app state management',
      availableModels: const [],
      autoRecallEnabled: true,
    );
    expect(withRecall.recalledMemories, isNotEmpty);

    await settings.saveAutoRecallEnabled(false);
    expect(await settings.getAutoRecallEnabled(), isFalse);

    final withoutRecall = await orchestrator.orchestrate(
      userInput: 'Design Flutter app state management',
      availableModels: const [],
      autoRecallEnabled: await settings.getAutoRecallEnabled(),
    );
    expect(withoutRecall.recalledMemories, isEmpty);
  });

  test('CustomShortcutsService and extended KeyboardShortcutsService work cleanly', () async {
    final customService = CustomShortcutsService();
    final initial = await customService.loadShortcuts();
    expect(initial.any((s) => s.trigger == '/summarize'), isTrue);
    expect(initial.any((s) => s.trigger == '/plan'), isTrue);
    expect(initial.any((s) => s.trigger == '/memory'), isTrue);
    expect(initial.any((s) => s.trigger == '/explain'), isTrue);
    expect(initial.any((s) => s.trigger == '/fix'), isFalse);
    expect(initial.any((s) => s.trigger == '/spec'), isFalse);
    expect(initial.any((s) => s.trigger == '/translate'), isFalse);

    final updated = await customService.upsertShortcut(
      trigger: 'review',
      title: 'PR Review',
      template: 'Review code carefully for bugs:\n{{input}}',
    );
    final match = customService.matchTypedInput('/review class A {}', updated);
    expect(match, isNotNull);
    expect(
      match!.apply('class A {}'),
      'Review code carefully for bugs:\nclass A {}',
    );

    final deleted = await customService.deleteShortcut(match.id);
    expect(deleted.any((s) => s.trigger == '/review'), isFalse);

    final kb = KeyboardShortcutsService();
    final map = await kb.load();
    expect(map['palette'], 'Ctrl + K');
    expect(map['file'], 'Ctrl + U');
    expect(map['search'], 'Ctrl + F');
    expect(map['new'], 'Ctrl + J');
    expect(map['delete'], 'Ctrl + D');
    expect(map['branch'], 'Ctrl + B');
    expect(map['compress'], 'Ctrl + M');
    expect(map['export'], 'Ctrl + E');
    expect(map['stats'], 'Ctrl + I');
    expect(map['skills'], 'Ctrl + G');
    expect(map['sidebar'], 'Esc');
    expect(map['keymap'], r'Ctrl + \');
    expect(map['stop'], 'Ctrl + Enter');
  });
}
