import 'dart:convert';
import 'dart:io';

import 'package:alpha/models/attachment.dart';
import 'package:alpha/models/chat_message.dart';
import 'package:alpha/platform/file_bridge.dart';
import 'package:alpha/platform/web_attachment_store.dart';
import 'package:alpha/screens/storage_screen.dart';
import 'package:alpha/services/database_service.dart';
import 'package:alpha/services/settings_service.dart';
import 'package:alpha/services/storage_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../helpers/test_app_wrapper.dart';

final Uint8List _kTinyPng = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+X2ZkAAAAASUVORK5CYII=',
);

Future<void> _waitForStorageLoaded(WidgetTester tester) async {
  for (var i = 0; i < 40; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 25)),
    );
    await tester.pump();
    if (find.byKey(const ValueKey('storage-quota-label')).evaluate().isNotEmpty) {
      return;
    }
  }
}

void main() {
  const pathProviderChannel = MethodChannel('plugins.flutter.io/path_provider');
  late Directory tempDir;
  late DatabaseService db;
  late SettingsService settings;
  late StorageService storage;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    await resetTestPreferences();
    WebAttachmentStore.clear();
    tempDir = await Directory.systemTemp.createTemp('alpha_storage_ui_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathProviderChannel, (call) async {
          if (call.method == 'getApplicationSupportDirectory' ||
              call.method == 'getApplicationDocumentsDirectory' ||
              call.method == 'getTemporaryDirectory') {
            return tempDir.path;
          }
          return null;
        });
    await DatabaseService.configureForTest(p.join(tempDir.path, 'ui.db'));
    db = DatabaseService();
    settings = SettingsService();
    storage = StorageService(databaseService: db, settingsService: settings);
  });

  tearDown(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathProviderChannel, null);
    WebAttachmentStore.clear();
    await DatabaseService.resetForTest();
    if (await tempDir.exists()) {
      try {
        await tempDir.delete(recursive: true);
      } on FileSystemException {
        // Ignore transient Windows SQLite lock.
      }
    }
  });

  Future<void> seedSampleData() async {
    final imgPath = await FileBridge.storeManagedBytes(
      bytes: _kTinyPng,
      attachmentId: 'ui-img-1',
      fileName: 'sunset.png',
    );
    final docBytes = Uint8List.fromList(utf8.encode('Report content body'));
    final docPath = await FileBridge.storeManagedBytes(
      bytes: docBytes,
      attachmentId: 'ui-doc-1',
      fileName: 'plan.md',
    );
    final conv = await db.createConversation(title: 'Design Discussion');
    await db.saveMessage(
      ChatMessage(
        id: 'ui-m1',
        role: ChatRole.user,
        content: 'Here are the assets',
        attachments: [
          Attachment(
            id: 'ui-img-1',
            name: 'sunset.png',
            path: imgPath,
            type: AttachmentType.image,
            size: _kTinyPng.length,
          ),
          Attachment(
            id: 'ui-doc-1',
            name: 'plan.md',
            path: docPath,
            type: AttachmentType.document,
            size: docBytes.length,
          ),
        ],
      ),
      conversationId: conv.id,
    );
  }

  testWidgets('Web mode shows strict 1–5 GB quota (default 1 GB) and browser note', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1280, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      buildTestApp(
        child: StorageScreen(
          embedded: true,
          isWebOverride: true,
          storageService: storage,
          settingsService: settings,
        ),
        locale: const Locale('vi'),
      ),
    );
    await _waitForStorageLoaded(tester);

    expect(find.byKey(const ValueKey('embedded-storage-pane')), findsOneWidget);
    expect(find.textContaining('Web: 1–5 GB'), findsOneWidget);
    expect(find.textContaining('IndexedDB/RAM'), findsOneWidget);
    expect(find.textContaining('/ 1 GB'), findsOneWidget);

    final slider = tester.widget<Slider>(
      find.byKey(const ValueKey('storage-quota-slider')),
    );
    expect(slider.min, 1.0);
    expect(slider.max, 5.0);
    expect(slider.value, 1.0);
    expect(tester.takeException(), isNull);

    // Dragging Web quota slider updates in-place with zero loading spinner flash.
    slider.onChanged?.call(3.0);
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.textContaining('/ 3 GB'), findsOneWidget);
    slider.onChangeEnd?.call(3.0);
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsNothing);
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 40)),
    );
    expect(await settings.getStorageQuotaGb(isWebOverride: true), 3);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Native mode shows 5–50 GB quota (default 10 GB) and all 3 tabs with zero overflow on phone', (
    tester,
  ) async {
    await tester.runAsync(seedSampleData);
    await tester.binding.setSurfaceSize(const Size(360, 780));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      buildTestApp(
        child: StorageScreen(
          embedded: false,
          isWebOverride: false,
          storageService: storage,
          settingsService: settings,
        ),
        locale: const Locale('vi'),
      ),
    );
    await _waitForStorageLoaded(tester);

    final slider = tester.widget<Slider>(
      find.byKey(const ValueKey('storage-quota-slider')),
    );
    expect(slider.min, 5.0);
    expect(slider.max, 50.0);
    expect(slider.value, 10.0);
    expect(find.textContaining('IndexedDB/RAM'), findsNothing);
    expect(find.textContaining('sunset.png'), findsOneWidget);
    expect(find.byKey(const ValueKey('storage-images-summary')), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Switch to Files tab.
    await tester.tap(find.byKey(const ValueKey('storage-tab-files')));
    await tester.pumpAndSettle();
    expect(find.textContaining('plan.md'), findsOneWidget);
    expect(find.byKey(const ValueKey('storage-files-summary')), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Switch to Chats tab.
    await tester.tap(find.byKey(const ValueKey('storage-tab-chats')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('storage-chats-count')), findsOneWidget);
    expect(find.text('1'), findsOneWidget);
    expect(find.byKey(const ValueKey('storage-export-json-btn')), findsOneWidget);
    expect(find.byKey(const ValueKey('storage-import-json-btn')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('storage-delete-all-chats-btn')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('Deleting an image and deleting all conversations confirm and trigger onDataChanged', (
    tester,
  ) async {
    await tester.runAsync(seedSampleData);
    await tester.binding.setSurfaceSize(const Size(1280, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    var changeCount = 0;
    await tester.pumpWidget(
      buildTestApp(
        child: StorageScreen(
          embedded: true,
          isWebOverride: false,
          storageService: storage,
          settingsService: settings,
          onDataChanged: () => changeCount++,
        ),
        locale: const Locale('vi'),
      ),
    );
    await _waitForStorageLoaded(tester);

    // Delete image with confirmation.
    await tester.tap(find.byKey(const ValueKey('storage-delete-img-ui-img-1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('storage-confirm-delete-btn')));
    for (var i = 0; i < 20; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 25)),
      );
      await tester.pump();
    }
    await tester.pumpAndSettle();
    expect(changeCount, 1);
    expect(
      find.byKey(const ValueKey('storage-delete-img-ui-img-1')),
      findsNothing,
    );

    // Switch to Chats tab and delete all conversations.
    await tester.tap(find.byKey(const ValueKey('storage-tab-chats')));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey('storage-delete-all-chats-btn')),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey('storage-confirm-delete-all-btn')),
    );
    for (var i = 0; i < 20; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 25)),
      );
      await tester.pump();
    }
    await tester.pumpAndSettle();
    expect(changeCount, 2);
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('storage-chats-count'))).data,
      '0',
    );
    expect(tester.takeException(), isNull);
  });
}
