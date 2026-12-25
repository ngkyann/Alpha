import 'dart:convert';
import 'dart:io';

import 'package:alpha/core/constants.dart';
import 'package:alpha/models/attachment.dart';
import 'package:alpha/models/chat_message.dart';
import 'package:alpha/platform/file_bridge.dart';
import 'package:alpha/platform/web_attachment_store.dart';
import 'package:alpha/services/attachment/utils/archive_utils.dart';
import 'package:alpha/services/database_service.dart';
import 'package:alpha/services/settings_service.dart';
import 'package:alpha/services/storage_archive_service.dart';
import 'package:alpha/services/storage_service.dart';
import 'package:archive/archive.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../helpers/test_app_wrapper.dart';

// Valid 1x1 transparent PNG.
final Uint8List _kTinyPng = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+X2ZkAAAAASUVORK5CYII=',
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const pathProviderChannel = MethodChannel('plugins.flutter.io/path_provider');

  late Directory tempDir;
  late DatabaseService db;
  late SettingsService settings;
  late StorageService storage;
  late StorageArchiveService archiveService;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    await resetTestPreferences();
    WebAttachmentStore.clear();
    tempDir = await Directory.systemTemp.createTemp('alpha_storage_p4_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathProviderChannel, (call) async {
          if (call.method == 'getApplicationSupportDirectory' ||
              call.method == 'getApplicationDocumentsDirectory' ||
              call.method == 'getTemporaryDirectory') {
            return tempDir.path;
          }
          return null;
        });

    await DatabaseService.configureForTest(p.join(tempDir.path, 'test.db'));
    db = DatabaseService();
    settings = SettingsService();
    storage = StorageService(databaseService: db, settingsService: settings);
    archiveService = StorageArchiveService(
      databaseService: db,
      settingsService: settings,
      storageService: storage,
    );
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
        // Ignore transient Windows file locks.
      }
    }
  });

  group('Platform quota bounds', () {
    test('Web enforces min 1 GB, max 5 GB, default 1 GB', () async {
      expect(await settings.getStorageQuotaGb(isWebOverride: true), 1);

      await settings.saveStorageQuotaGb(0, isWebOverride: true);
      expect(await settings.getStorageQuotaGb(isWebOverride: true), 1);

      await settings.saveStorageQuotaGb(12, isWebOverride: true);
      expect(await settings.getStorageQuotaGb(isWebOverride: true), 5);

      await settings.saveStorageQuotaGb(3, isWebOverride: true);
      expect(await settings.getStorageQuotaGb(isWebOverride: true), 3);
    });

    test('Native enforces min 5 GB, max 50 GB, default 10 GB', () async {
      expect(await settings.getStorageQuotaGb(isWebOverride: false), 10);

      await settings.saveStorageQuotaGb(1, isWebOverride: false);
      expect(await settings.getStorageQuotaGb(isWebOverride: false), 5);

      await settings.saveStorageQuotaGb(99, isWebOverride: false);
      expect(await settings.getStorageQuotaGb(isWebOverride: false), 50);

      await settings.saveStorageQuotaGb(25, isWebOverride: false);
      expect(await settings.getStorageQuotaGb(isWebOverride: false), 25);
    });
  });

  group('StorageService accounting & cleanup', () {
    test('deduplicates shared files, splits images/files, avoids Web inlineData double-counting', () async {
      final imgPath = await FileBridge.storeManagedBytes(
        bytes: _kTinyPng,
        attachmentId: 'img-1',
        fileName: 'photo.png',
      );
      final docBytes = Uint8List.fromList(utf8.encode('Hello PDF document!'));
      final docPath = await FileBridge.storeManagedBytes(
        bytes: docBytes,
        attachmentId: 'doc-1',
        fileName: 'notes.pdf',
      );
      final webInlineBytes = Uint8List.fromList(List.filled(2048, 7));
      final webInlinePath = 'web://attachments/inline-img_sample.png';
      final webInlineB64 = base64Encode(webInlineBytes);

      final conv = await db.createConversation(title: 'Storage Test');
      await db.saveMessage(
        ChatMessage(
          id: 'm1',
          role: ChatRole.user,
          content: 'Check these attachments',
          attachments: [
            Attachment(
              id: 'img-1',
              name: 'photo.png',
              path: imgPath,
              type: AttachmentType.image,
              size: _kTinyPng.length,
            ),
            Attachment(
              id: 'doc-1',
              name: 'notes.pdf',
              path: docPath,
              type: AttachmentType.document,
              size: docBytes.length,
            ),
            Attachment(
              id: 'inline-img',
              name: 'sample.png',
              path: webInlinePath,
              type: AttachmentType.image,
              size: webInlineBytes.length,
              inlineData: webInlineB64,
            ),
          ],
        ),
        conversationId: conv.id,
      );
      // Second message references the same docPath (must count only once).
      await db.saveMessage(
        ChatMessage(
          id: 'm2',
          parentId: 'm1',
          role: ChatRole.user,
          content: 'Re-using notes.pdf',
          attachments: [
            Attachment(
              id: 'doc-1-ref',
              name: 'notes.pdf',
              path: docPath,
              type: AttachmentType.document,
              size: docBytes.length,
            ),
          ],
        ),
        conversationId: conv.id,
      );

      final snap = await storage.loadSnapshot(isWebOverride: false);
      expect(snap.images.length, 2);
      expect(snap.files.length, 1);
      expect(snap.imagesTotalBytes, _kTinyPng.length + webInlineBytes.length);
      expect(snap.filesTotalBytes, docBytes.length);
      expect(snap.files.first.referenceCount, 2);
      // Web inlineData base64 (> 2.7 KB) must NOT inflate conversationsEstimatedBytes.
      expect(snap.conversationsEstimatedBytes, lessThan(2048));
      expect(snap.conversationsCount, 1);

      // Delete shared file -> both DB references removed, image stays intact.
      await storage.deleteAttachment(snap.files.first);
      expect(await File(docPath).exists(), isFalse);
      final afterDelete = await storage.loadSnapshot(isWebOverride: false);
      expect(afterDelete.files, isEmpty);
      expect(afterDelete.images.length, 2);

      // Clear all conversations and managed files.
      await storage.deleteAllConversationsAndAttachments();
      final emptySnap = await storage.loadSnapshot(isWebOverride: false);
      expect(emptySnap.conversationsCount, 0);
      expect(emptySnap.images, isEmpty);
      expect(emptySnap.files, isEmpty);
      expect(await File(imgPath).exists(), isFalse);
    });
  });

  group('StorageArchiveService (.alpha.zip)', () {
    test('round-trips conversations, branches, images, and files cleanly', () async {
      final imgPath = await FileBridge.storeManagedBytes(
        bytes: _kTinyPng,
        attachmentId: 'rt-img',
        fileName: 'avatar.png',
      );
      final docBytes = Uint8List.fromList(utf8.encode('Quarterly report v1'));
      final docPath = await FileBridge.storeManagedBytes(
        bytes: docBytes,
        attachmentId: 'rt-doc',
        fileName: 'report.txt',
      );

      final parent = await db.createConversation(title: 'Parent Chat');
      await db.saveMessage(
        ChatMessage(
          id: 'p-m1',
          role: ChatRole.user,
          content: 'Inspect files',
          attachments: [
            Attachment(
              id: 'rt-img',
              name: 'avatar.png',
              path: imgPath,
              type: AttachmentType.image,
              size: _kTinyPng.length,
            ),
            Attachment(
              id: 'rt-doc',
              name: 'report.txt',
              path: docPath,
              type: AttachmentType.document,
              size: docBytes.length,
            ),
          ],
        ),
        conversationId: parent.id,
      );
      await db.saveMessage(
        ChatMessage(
          id: 'p-m2',
          parentId: 'p-m1',
          role: ChatRole.assistant,
          content: 'Done!',
          versionGroupId: 'grp-1',
          versionIndex: 1,
          isActiveVersion: false,
        ),
        conversationId: parent.id,
      );
      await db.saveMessage(
        ChatMessage(
          id: 'p-m2-v2',
          parentId: 'p-m1',
          role: ChatRole.assistant,
          content: 'Done v2!',
          versionGroupId: 'grp-1',
          versionIndex: 2,
          isActiveVersion: true,
        ),
        conversationId: parent.id,
      );

      final branch = await db.createConversation(
        title: 'Branch Chat',
        parentConversationId: parent.id,
        branchedFromMessageId: 'p-m1',
      );
      await db.saveMessage(
        ChatMessage(
          id: 'b-m1',
          role: ChatRole.user,
          content: 'From branch',
        ),
        conversationId: branch.id,
      );

      final exported = await archiveService.exportAlphaZipBytes(
        isWebOverride: false,
      );
      expect(exported.conversationCount, 2);
      expect(exported.imageCount, 1);
      expect(exported.fileCount, 1);

      // Verify standard ZIP layout inside .alpha.zip.
      final rawZip = ZipDecoder().decodeBytes(exported.bytes);
      final entryNames = rawZip.files.map((f) => f.name).toSet();
      expect(entryNames.contains('manifest.json'), isTrue);
      expect(entryNames.contains('metadata.json'), isTrue);
      expect(entryNames.contains('conversations.json'), isTrue);
      expect(entryNames.any((n) => n.startsWith('images/')), isTrue);
      expect(entryNames.any((n) => n.startsWith('files/')), isTrue);
      final manifest =
          jsonDecode(utf8.decode(rawZip.findFile('manifest.json')!.content))
              as Map<String, dynamic>;
      expect(manifest['schema'], StorageConstants.archiveSchemaVersion);

      // Wipe everything, then restore from .alpha.zip bytes.
      await storage.deleteAllConversationsAndAttachments();
      expect((await db.getConversations(includeArchived: true)), isEmpty);

      final imported = await archiveService.importFromAlphaZipBytes(
        exported.bytes,
        isWebOverride: false,
      );
      expect(imported.importedConversations, 2);
      expect(imported.importedImages, 1);
      expect(imported.importedFiles, 1);

      final restoredSnap = await storage.loadSnapshot(isWebOverride: false);
      expect(restoredSnap.conversationsCount, 2);
      expect(restoredSnap.images.length, 1);
      expect(restoredSnap.files.length, 1);
      expect(restoredSnap.images.first.exists, isTrue);
      expect(restoredSnap.files.first.exists, isTrue);
      expect(
        await FileBridge.readBytes(restoredSnap.files.first.attachment.path),
        docBytes,
      );

      // Verify version metadata and branch parent link survived remapping.
      final restoredConvs = await db.getConversations(includeArchived: true);
      final restoredParent = restoredConvs.firstWhere(
        (c) => c.title == 'Parent Chat',
      );
      final restoredBranch = restoredConvs.firstWhere(
        (c) => c.title == 'Branch Chat',
      );
      expect(restoredBranch.parentConversationId, restoredParent.id);
      final restoredMsgs = await db.getMessages(restoredParent.id);
      expect(restoredMsgs.where((m) => m.versionGroupId != null).length, 2);
    });

    test('rejects empty bytes, missing manifest, and wrong schema', () async {
      await expectLater(
        () => archiveService.importFromAlphaZipBytes(Uint8List(0)),
        throwsA(isA<ArchiveExtractionException>()),
      );

      final missingManifest = ZipEncoder().encode(
        Archive()
          ..addFile(ArchiveFile('hello.txt', 2, utf8.encode('hi'))),
      );
      await expectLater(
        () => archiveService.importFromAlphaZipBytes(
          Uint8List.fromList(missingManifest),
        ),
        throwsA(isA<ArchiveExtractionException>()),
      );

      final badSchemaManifest = utf8.encode(
        jsonEncode({'schema': 'wrong_schema_v99'}),
      );
      final wrongSchema = ZipEncoder().encode(
        Archive()
          ..addFile(
            ArchiveFile(
              'manifest.json',
              badSchemaManifest.length,
              badSchemaManifest,
            ),
          ),
      );
      await expectLater(
        () => archiveService.importFromAlphaZipBytes(
          Uint8List.fromList(wrongSchema),
        ),
        throwsA(isA<ArchiveExtractionException>()),
      );
    });

    test('rejects path-traversal archive entries', () async {
      final manifestBytes = utf8.encode(
        jsonEncode({'schema': StorageConstants.archiveSchemaVersion}),
      );
      final convBytes = utf8.encode(jsonEncode({'conversations': []}));
      for (final malicious in [
        '../evil.png',
        'images/../../escape.txt',
        'C:/evil.txt',
      ]) {
        final payload = ZipEncoder().encode(
          Archive()
            ..addFile(
              ArchiveFile('manifest.json', manifestBytes.length, manifestBytes),
            )
            ..addFile(
              ArchiveFile('conversations.json', convBytes.length, convBytes),
            )
            ..addFile(ArchiveFile(malicious, 4, utf8.encode('evil'))),
        );
        await expectLater(
          () => archiveService.importFromAlphaZipBytes(
            Uint8List.fromList(payload),
          ),
          throwsA(isA<ArchiveExtractionException>()),
          reason: 'Should reject $malicious',
        );
      }

      // Raw ZIP with literal backslash byte (0x5C) bypassing ZipEncoder normalization.
      final rawTemplate = Uint8List.fromList(
        ZipEncoder().encode(
          Archive()
            ..addFile(
              ArchiveFile('manifest.json', manifestBytes.length, manifestBytes),
            )
            ..addFile(
              ArchiveFile('conversations.json', convBytes.length, convBytes),
            )
            ..addFile(ArchiveFile('images_win.png', 4, utf8.encode('evil'))),
        ),
      );
      final needle = utf8.encode('images_win.png');
      final replacement = utf8.encode(r'images\win.png');
      for (var i = 0; i <= rawTemplate.length - needle.length; i++) {
        var match = true;
        for (var j = 0; j < needle.length; j++) {
          if (rawTemplate[i + j] != needle[j]) {
            match = false;
            break;
          }
        }
        if (match) {
          for (var j = 0; j < replacement.length; j++) {
            rawTemplate[i + j] = replacement[j];
          }
        }
      }
      await expectLater(
        () => archiveService.importFromAlphaZipBytes(rawTemplate),
        throwsA(isA<ArchiveExtractionException>()),
        reason: r'Should reject raw ZIP containing images\win.png',
      );
    });

    test('rejects ZIP bomb exceeding safe compression ratio', () async {
      final manifestBytes = utf8.encode(
        jsonEncode({'schema': StorageConstants.archiveSchemaVersion}),
      );
      final convBytes = utf8.encode(jsonEncode({'conversations': []}));
      // 120 KB of 'A' compresses far above 50:1.
      final bomb = Uint8List.fromList(List.filled(120 * 1024, 65));
      final zipBytes = ZipEncoder().encode(
        Archive()
          ..addFile(
            ArchiveFile('manifest.json', manifestBytes.length, manifestBytes),
          )
          ..addFile(
            ArchiveFile('conversations.json', convBytes.length, convBytes),
          )
          ..addFile(ArchiveFile('files/bomb.txt', bomb.length, bomb)),
      );

      await expectLater(
        () => archiveService.importFromAlphaZipBytes(
          Uint8List.fromList(zipBytes),
          isWebOverride: false,
        ),
        throwsA(isA<ArchiveExtractionException>()),
      );
    });

    test('rejects archive exceeding quota override', () async {
      final conv = await db.createConversation(title: 'Quota Test');
      await db.saveMessage(
        ChatMessage(
          id: 'q1',
          role: ChatRole.user,
          content: 'Some text to exceed tiny override quota',
        ),
        conversationId: conv.id,
      );
      final exported = await archiveService.exportAlphaZipBytes(
        isWebOverride: false,
      );

      await expectLater(
        () => archiveService.importFromAlphaZipBytes(
          exported.bytes,
          isWebOverride: true,
          maxQuotaBytesOverride: 256,
        ),
        throwsA(isA<ArchiveExtractionException>()),
      );
    });
  });
}
