import 'dart:convert';
import 'dart:io';

import 'package:alpha/models/attachment.dart';
import 'package:alpha/models/chat_message.dart';
import 'package:alpha/platform/file_bridge.dart';
import 'package:alpha/services/attachment/attachment_service.dart';
import 'package:alpha/services/attachment/models/attachment_input.dart';
import 'package:alpha/services/database_service.dart';
import 'package:alpha/services/module_link_service.dart';
import 'package:alpha/widgets/composer.dart';
import 'package:alpha/screens/settings_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../helpers/test_app_wrapper.dart';

void main() {
  const pathProviderChannel = MethodChannel('plugins.flutter.io/path_provider');
  late Directory tempDir;
  late DatabaseService db;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    await resetTestPreferences();
    tempDir = await Directory.systemTemp.createTemp('alpha_phase6_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathProviderChannel, (call) async {
          if (call.method == 'getApplicationSupportDirectory' ||
              call.method == 'getApplicationDocumentsDirectory' ||
              call.method == 'getTemporaryDirectory') {
            return tempDir.path;
          }
          return null;
        });
    await DatabaseService.configureForTest(p.join(tempDir.path, 'p6.db'));
    db = DatabaseService();
  });

  tearDown(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathProviderChannel, null);
    await DatabaseService.resetForTest();
    if (await tempDir.exists()) {
      try {
        await tempDir.delete(recursive: true);
      } on FileSystemException {
        // Ignore transient Windows SQLite lock.
      }
    }
  });

  test('AttachmentService reuses Storage reference without duplicating bytes or deleting on rollback', () async {
    final originalBytes = Uint8List.fromList(utf8.encode('Shared document body'));
    final storedPath = await FileBridge.storeManagedBytes(
      bytes: originalBytes,
      attachmentId: 'orig-1',
      fileName: 'shared.txt',
    );
    final attachmentsDir = File(storedPath).parent;
    final beforeCount = attachmentsDir.listSync().length;

    final service = AttachmentService();
    final processed = await service.processFile(
      AttachmentInput(
        name: 'shared.txt',
        path: storedPath,
        size: originalBytes.length,
        isExistingReference: true,
        existingMimeType: 'text/plain',
      ),
    );
    expect(processed.isExistingReference, isTrue);
    expect(processed.attachment.path, storedPath);
    expect(attachmentsDir.listSync().length, beforeCount);

    // Rollback must preserve the original Storage file!
    await service.deleteProcessedFiles([processed]);
    expect(await File(storedPath).exists(), isTrue);
  });

  testWidgets('Composer + menu exposes Storage, Chat Reference, and Quick Link and submits non-mutating reference', (
    tester,
  ) async {
    await tester.runAsync(() async {
      final conv = await db.createConversation(title: 'Architecture Notes');
      await db.saveMessage(
        ChatMessage(
          id: 'ref-m1',
          role: ChatRole.user,
          content: 'We chose clean modular architecture for Alpha.',
        ),
        conversationId: conv.id,
      );
      final bytes = Uint8List.fromList(utf8.encode('Spec notes'));
      final path = await FileBridge.storeManagedBytes(
        bytes: bytes,
        attachmentId: 'st-1',
        fileName: 'spec.txt',
      );
      await db.saveMessage(
        ChatMessage(
          id: 'ref-m2',
          parentId: 'ref-m1',
          role: ChatRole.user,
          content: 'Attached spec',
          attachments: [
            Attachment(
              id: 'st-1',
              name: 'spec.txt',
              path: path,
              type: AttachmentType.document,
              size: bytes.length,
            ),
          ],
        ),
        conversationId: conv.id,
      );
      await ModuleLinkService().upsertLink(
        name: 'Alpha Site',
        url: 'https://alpha-bet.pages.dev',
      );
    });

    ComposerSubmission? sent;
    await tester.binding.setSurfaceSize(const Size(1280, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      buildTestApp(
        locale: const Locale('vi'),
        child: Scaffold(
          body: Align(
            alignment: Alignment.bottomCenter,
            child: Composer(onSend: (s) => sent = s),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Open + menu and verify all new entries appear.
    await tester.tap(find.byKey(const ValueKey('composer-attach-btn')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('composer-attach-files')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('composer-attach-storage')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('composer-attach-chat-ref')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('composer-attach-link')), findsOneWidget);

    // Pick another chat as read-only reference.
    await tester.tap(find.byKey(const ValueKey('composer-attach-chat-ref')));
    await tester.pump();
    for (var i = 0; i < 25; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 25)),
      );
      await tester.pump();
      if (find.text('Architecture Notes').evaluate().isNotEmpty) break;
    }
    await tester.pumpAndSettle();
    await tester.tap(find.text('Architecture Notes'));
    for (var i = 0; i < 25; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 25)),
      );
      await tester.pump();
      if (find.byType(InputChip).evaluate().isNotEmpty) break;
    }
    await tester.pumpAndSettle();
    expect(find.text('Architecture Notes'), findsOneWidget);

    // Send prompt -> carries read-only referencedChats cleanly.
    await tester.enterText(
      find.byKey(const ValueKey('composer-input')),
      'Summarize that',
    );
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('composer-send-btn')));
    await tester.pumpAndSettle();
    expect(sent?.referencedChats.length, 1);
    expect(sent?.referencedChats.first.title, 'Architecture Notes');

    // Source conversation stays untouched.
    final sourceMsgs = await tester.runAsync(
      () async {
        final convs = await db.getConversations(includeArchived: true);
        return db.getMessages(convs.first.id);
      },
    );
    expect(sourceMsgs?.length, 2);
  });

  testWidgets('Settings Theme drops Data/Storage shortcut, Shortcuts drops ATL, Policies links Module', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      buildTestApp(
        locale: const Locale('vi'),
        child: const SettingsScreen(initialCategoryIndex: 3),
      ),
    );
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 120)),
    );
    await tester.pumpAndSettle();

    // Theme no longer contains Data / JSON / Storage -> Chats tile.
    expect(find.text('Xuất toàn bộ hội thoại ra JSON'), findsNothing);
    expect(
      find.byKey(const ValueKey('settings-open-storage-chats-tile')),
      findsNothing,
    );
    expect(
      find.byKey(const ValueKey('settings-seasonal-effects-switch')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('settings-icon-pack-defaultFlutter')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('settings-icon-pack-alpha')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('settings-icon-pack-minimal')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('settings-icon-pack-seasonal')),
      findsOneWidget,
    );

    // Shortcuts no longer hosts ATL card.
    final shortcutsNav = find.byKey(const ValueKey('settings-nav-shortcuts'));
    if (shortcutsNav.evaluate().isEmpty) {
      await tester.tap(find.byKey(const ValueKey('settings-back-btn')));
      await tester.pumpAndSettle();
    }
    await tester.tap(shortcutsNav);
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('settings-open-module-atl-tile')),
      findsNothing,
    );

    // Policies & Source Code no longer hosts duplicate ATL auto-update switch.
    await tester.tap(find.byKey(const ValueKey('settings-nav-policies')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('atl-auto-update-switch')), findsNothing);
    expect(
      find.byKey(const ValueKey('settings-policies-open-atl-tile')),
      findsOneWidget,
    );

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
  });
}
