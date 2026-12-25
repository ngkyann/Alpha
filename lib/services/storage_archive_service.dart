import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';

import '../core/constants.dart';
import '../platform/file_bridge.dart';
import '../platform/web_attachment_store.dart';
import 'attachment/utils/archive_utils.dart';
import 'conversation_json_service.dart';
import 'database_service.dart';
import 'settings_service.dart';
import 'storage_service.dart';

class StorageExportResult {
  final Uint8List bytes;
  final int conversationCount;
  final int imageCount;
  final int fileCount;
  final int totalUncompressedBytes;

  const StorageExportResult({
    required this.bytes,
    required this.conversationCount,
    required this.imageCount,
    required this.fileCount,
    required this.totalUncompressedBytes,
  });
}

class StorageImportResult {
  final int importedConversations;
  final int importedImages;
  final int importedFiles;
  final int restoredBytes;

  const StorageImportResult({
    required this.importedConversations,
    required this.importedImages,
    required this.importedFiles,
    required this.restoredBytes,
  });
}

/// Exports and imports Alpha's entire local storage (conversations, images,
/// and files) as a standard ZIP archive using the `.alpha.zip` extension.
///
/// Inside each `.alpha.zip`:
/// - `manifest.json` (`alpha_storage_archive_v1`)
/// - `metadata.json`
/// - `conversations.json` (`alpha_conversation_export_v2`)
/// - `images/<safeId>_<safeName>`
/// - `files/<safeId>_<safeName>`
class StorageArchiveService {
  static const int maxEntryCount = 10000;
  static const int maxSingleEntryBytes = 250 * 1024 * 1024; // 250 MB per entry
  static const double maxCompressionRatio = 50.0;
  static const Uuid _uuid = Uuid();

  final DatabaseService _db;
  final SettingsService _settings;
  final StorageService _storage;
  final ConversationJsonService _jsonService;

  StorageArchiveService({
    DatabaseService? databaseService,
    SettingsService? settingsService,
    StorageService? storageService,
    ConversationJsonService? jsonService,
  }) : _db = databaseService ?? DatabaseService(),
       _settings = settingsService ?? SettingsService(),
       _storage =
           storageService ??
           StorageService(
             databaseService: databaseService,
             settingsService: settingsService,
           ),
       _jsonService =
           jsonService ??
           ConversationJsonService(databaseService: databaseService);

  /// Packages all conversations, images, and files into a standard ZIP buffer.
  Future<StorageExportResult> exportAlphaZipBytes({bool? isWebOverride}) async {
    final isWeb = isWebOverride ?? kIsWeb;
    final quotaGb = await _settings.getStorageQuotaGb(
      isWebOverride: isWebOverride,
    );
    final conversations = await _db.getConversations(includeArchived: true);
    final archive = Archive();

    final exportedPathsByKey = <String, String>{};
    final usedArchivePaths = <String>{};
    final attachmentManifest = <String, Map<String, dynamic>>{};
    var imageCount = 0;
    var fileCount = 0;
    var totalUncompressedBytes = 0;

    final conversationRecords = <Map<String, dynamic>>[];

    for (final conv in conversations) {
      final msgs = await _db.getMessages(conv.id);
      final encodedMessages = <Map<String, dynamic>>[];

      for (final msg in msgs) {
        final encodedAttachments = <Map<String, dynamic>>[];

        for (final att in msg.attachments) {
          final key = StorageService.dedupeKeyFor(att);
          var archivePath = exportedPathsByKey[key];

          if (archivePath == null) {
            final bytes = await FileBridge.readBytes(
              att.path,
              inlineBase64: att.inlineData,
            );
            if (bytes != null && bytes.isNotEmpty) {
              final folder = att.isImage ? 'images' : 'files';
              final safeId = _sanitizeAttachmentId(att.id);
              final safeName = _sanitizeFileName(att.name);
              var candidate = '$folder/${safeId}_$safeName';
              var suffix = 2;
              while (usedArchivePaths.contains(candidate)) {
                final ext = p.posix.extension(safeName);
                final base = p.posix.basenameWithoutExtension(safeName);
                candidate = '$folder/${safeId}_${base}_$suffix$ext';
                suffix++;
              }
              usedArchivePaths.add(candidate);
              archive.addFile(ArchiveFile(candidate, bytes.length, bytes));
              exportedPathsByKey[key] = candidate;
              archivePath = candidate;
              totalUncompressedBytes += bytes.length;
              if (att.isImage) {
                imageCount++;
              } else {
                fileCount++;
              }
              attachmentManifest[candidate] = {
                'id': att.id,
                'name': att.name,
                'isImage': att.isImage,
                'type': att.type.name,
                'mimeType': att.mimeType,
                'size': bytes.length,
              };
            }
          }

          final map = att.toMap();
          // Strip inline base64 when raw bytes are bundled inside images/ or files/.
          if (archivePath != null) {
            map['path'] = archivePath;
            map.remove('inlineData');
          }
          encodedAttachments.add(map);
        }

        encodedMessages.add({
          'id': msg.id,
          'parentId': msg.parentId,
          'role': msg.role.name,
          'content': msg.content,
          'attachments': encodedAttachments,
          'modelLabel': msg.modelLabel,
          'versionGroupId': msg.versionGroupId,
          'versionIndex': msg.versionIndex,
          'isActiveVersion': msg.isActiveVersion,
          'branchParentVersionId': msg.branchParentVersionId,
        });
      }

      conversationRecords.add({
        'conversation': conv.toMap(),
        'messages': encodedMessages,
      });
    }

    final conversationsPayload = {
      'schema': ConversationJsonService.schemaVersion,
      'appVersion': AppConstants.appVersion,
      'exportedAt': DateTime.now().millisecondsSinceEpoch,
      'conversations': conversationRecords,
    };
    final conversationsBytes = Uint8List.fromList(
      utf8.encode(const JsonEncoder.withIndent('  ').convert(conversationsPayload)),
    );
    archive.addFile(
      ArchiveFile(
        'conversations.json',
        conversationsBytes.length,
        conversationsBytes,
      ),
    );
    totalUncompressedBytes += conversationsBytes.length;

    final manifestPayload = {
      'schema': StorageConstants.archiveSchemaVersion,
      'appVersion': AppConstants.appVersion,
      'createdAt': DateTime.now().millisecondsSinceEpoch,
      'platform': isWeb ? 'web' : 'native',
      'conversationCount': conversationRecords.length,
      'imageCount': imageCount,
      'fileCount': fileCount,
      'totalUncompressedBytes': totalUncompressedBytes,
      'attachmentMap': attachmentManifest,
    };
    final manifestBytes = Uint8List.fromList(
      utf8.encode(const JsonEncoder.withIndent('  ').convert(manifestPayload)),
    );
    archive.addFile(
      ArchiveFile('manifest.json', manifestBytes.length, manifestBytes),
    );
    totalUncompressedBytes += manifestBytes.length;

    final metadataPayload = {
      'quotaGb': quotaGb,
      'exportedFrom': isWeb ? 'web' : 'native',
      'format': StorageConstants.archiveExtension,
    };
    final metadataBytes = Uint8List.fromList(
      utf8.encode(const JsonEncoder.withIndent('  ').convert(metadataPayload)),
    );
    archive.addFile(
      ArchiveFile('metadata.json', metadataBytes.length, metadataBytes),
    );
    totalUncompressedBytes += metadataBytes.length;

    final encoded = ZipEncoder().encode(archive);
    return StorageExportResult(
      bytes: Uint8List.fromList(encoded),
      conversationCount: conversationRecords.length,
      imageCount: imageCount,
      fileCount: fileCount,
      totalUncompressedBytes: totalUncompressedBytes,
    );
  }

  /// Validates and restores a `.alpha.zip` backup with ZIP-bomb, path-traversal,
  /// and platform quota protections.
  Future<StorageImportResult> importFromAlphaZipBytes(
    Uint8List bytes, {
    bool? isWebOverride,
    bool enforceQuota = true,
    int? maxQuotaBytesOverride,
  }) async {
    if (bytes.isEmpty) {
      throw const ArchiveExtractionException('File .alpha.zip rỗng.');
    }

    final isWeb = isWebOverride ?? kIsWeb;
    final configuredQuotaBytes =
        (await _settings.getStorageQuotaGb(isWebOverride: isWebOverride)) *
        StorageConstants.bytesPerGb;
    final hardPlatformCapBytes =
        StorageConstants.maxQuotaGb(isWebOverride: isWebOverride) *
        StorageConstants.bytesPerGb;
    final maxAllowedBytes =
        maxQuotaBytesOverride ??
        (enforceQuota ? configuredQuotaBytes : hardPlatformCapBytes);
    final singleEntryCap = math.min(maxSingleEntryBytes, maxAllowedBytes);

    if (bytes.length > maxAllowedBytes) {
      throw ArchiveExtractionException(
        'Dung lượng gói .alpha.zip (${StorageService.formatBytes(bytes.length)}) vượt hạn mức cho phép (${StorageService.formatBytes(maxAllowedBytes)}).',
      );
    }

    ArchiveUtils.preScanZipCentralDirectory(
      bytes,
      maxEntries: maxEntryCount,
      maxSingleEntryBytes: singleEntryCap,
      maxTotalUncompressedBytes: maxAllowedBytes,
      onEntryName: _validateArchiveEntryPath,
    );

    final Archive archive;
    final List<ZipFileHeader> headers;
    try {
      final decoder = ZipDecoder();
      archive = decoder.decodeStream(InputMemoryStream(bytes));
      headers = decoder.directory.fileHeaders;
    } catch (e) {
      throw ArchiveExtractionException('Không thể giải nén file .alpha.zip: $e');
    }

    if (headers.length > maxEntryCount) {
      throw ArchiveExtractionException(
        'Gói .alpha.zip có quá nhiều mục (${headers.length} > $maxEntryCount).',
      );
    }

    final seenHeaderNames = <String>{};
    var declaredTotalUncompressed = 0;
    for (final header in headers) {
      final zf = header.file;
      if (zf == null) continue;
      final rawName = zf.filename;
      _validateArchiveEntryPath(rawName);
      if (!seenHeaderNames.add(rawName)) {
        throw ArchiveExtractionException(
          'Phát hiện mục trùng lặp trong file ZIP: "$rawName".',
        );
      }
      if (rawName.endsWith('/')) continue;

      final uncompressed = zf.uncompressedSize;
      final compressed = zf.compressedSize;
      if (uncompressed < 0 || uncompressed > singleEntryCap) {
        throw ArchiveExtractionException(
          'Mục "$rawName" vượt giới hạn dung lượng (${StorageService.formatBytes(singleEntryCap)}).',
        );
      }
      declaredTotalUncompressed += uncompressed;
      if (declaredTotalUncompressed > maxAllowedBytes) {
        throw ArchiveExtractionException(
          'Tổng dung lượng giải nén vượt hạn mức (${StorageService.formatBytes(maxAllowedBytes)}).',
        );
      }
      if (compressed == 0 && uncompressed > 0) {
        throw ArchiveExtractionException(
          'Phát hiện tỷ lệ nén bất thường trong mục "$rawName".',
        );
      }
      if (compressed > 0 &&
          uncompressed > ArchiveUtils.minRatioCheckBytes &&
          uncompressed / compressed > ArchiveUtils.ratioLimitForEntry(rawName)) {
        throw ArchiveExtractionException(
          'Phát hiện tỷ lệ nén vượt ngưỡng an toàn trong mục "$rawName".',
        );
      }
    }

    // Also validate ArchiveFile names directly in case headers differ.
    final seenFileNames = <String>{};
    for (final file in archive.files) {
      _validateArchiveEntryPath(file.name);
      if (!seenFileNames.add(file.name)) {
        throw ArchiveExtractionException(
          'Phát hiện mục trùng lặp trong file ZIP: "${file.name}".',
        );
      }
    }

    final manifestBytes = _readVerifiedEntry(
      archive,
      'manifest.json',
      maxEntryBytes: singleEntryCap,
    );
    if (manifestBytes == null) {
      throw const ArchiveExtractionException(
        'Thiếu manifest.json — đây không phải gói sao lưu .alpha.zip hợp lệ.',
      );
    }

    final Map<String, dynamic> manifest;
    try {
      final decoded = jsonDecode(utf8.decode(manifestBytes));
      if (decoded is! Map) throw const FormatException('Root must be object.');
      manifest = Map<String, dynamic>.from(decoded);
    } catch (e) {
      throw ArchiveExtractionException('manifest.json không hợp lệ: $e');
    }

    if (manifest['schema'] != StorageConstants.archiveSchemaVersion) {
      throw const ArchiveExtractionException(
        'Định dạng manifest .alpha.zip không được hỗ trợ.',
      );
    }

    final conversationsRawBytes = _readVerifiedEntry(
      archive,
      'conversations.json',
      maxEntryBytes: singleEntryCap,
    );
    if (conversationsRawBytes == null) {
      throw const ArchiveExtractionException(
        'Thiếu conversations.json trong gói .alpha.zip.',
      );
    }

    final Map<String, dynamic> conversationsPayload;
    try {
      final decoded = jsonDecode(utf8.decode(conversationsRawBytes));
      if (decoded is! Map || decoded['conversations'] is! List) {
        throw const FormatException('Missing conversations list.');
      }
      conversationsPayload = Map<String, dynamic>.from(decoded);
    } catch (e) {
      throw ArchiveExtractionException('conversations.json không hợp lệ: $e');
    }

    // Verify actual decoded byte sizes before writing anything to storage.
    var actualTotalBytes = manifestBytes.length + conversationsRawBytes.length;
    final metadataBytes = _readVerifiedEntry(
      archive,
      'metadata.json',
      maxEntryBytes: singleEntryCap,
    );
    if (metadataBytes != null) {
      actualTotalBytes += metadataBytes.length;
    }
    if (actualTotalBytes > maxAllowedBytes) {
      throw ArchiveExtractionException(
        'Dung lượng dữ liệu thực tế vượt hạn mức (${StorageService.formatBytes(maxAllowedBytes)}).',
      );
    }

    // Collect only asset paths actually referenced inside conversations.json
    // so unreferenced orphan blobs inside crafted archives are never persisted.
    final referencedAssetPaths = <String>{};
    final rawConvsForScan = conversationsPayload['conversations'] as List<dynamic>;
    for (final rawEntry in rawConvsForScan) {
      if (rawEntry is! Map) continue;
      final msgs = rawEntry['messages'];
      if (msgs is! List) continue;
      for (final rawMsg in msgs) {
        if (rawMsg is! Map) continue;
        final rawAtts = rawMsg['attachments'];
        if (rawAtts is! List) continue;
        for (final rawAtt in rawAtts) {
          if (rawAtt is! Map) continue;
          final path = (rawAtt['path'] ?? '').toString();
          if (path.startsWith('images/') || path.startsWith('files/')) {
            referencedAssetPaths.add(path);
          }
        }
      }
    }

    final stagedAssets = <String, Uint8List>{};
    var actualAssetBytes = 0;
    for (final file in archive.files) {
      if (!file.isFile) continue;
      final name = file.name;
      if (!name.startsWith('images/') && !name.startsWith('files/')) continue;
      if (!referencedAssetPaths.contains(name)) continue;

      final remainingCap = maxAllowedBytes - actualTotalBytes;
      if (remainingCap <= 0) {
        throw ArchiveExtractionException(
          'Dung lượng dữ liệu thực tế vượt hạn mức (${StorageService.formatBytes(maxAllowedBytes)}).',
        );
      }
      final data = _readVerifiedEntry(
        archive,
        name,
        maxEntryBytes: math.min(singleEntryCap, remainingCap),
      );
      if (data == null || data.isEmpty) continue;

      actualTotalBytes += data.length;
      actualAssetBytes += data.length;
      stagedAssets[name] = data;
    }

    if (enforceQuota) {
      final current = await _storage.loadSnapshot(isWebOverride: isWebOverride);
      final targetCap = maxQuotaBytesOverride ?? current.quotaBytes;
      if (current.totalUsedBytes + actualTotalBytes > targetCap) {
        throw ArchiveExtractionException(
          'Không đủ dung lượng trống theo hạn mức (${StorageService.formatBytes(targetCap)}). Hãy xóa bớt tệp hoặc tăng hạn mức.',
        );
      }
    }

    final writtenManagedPaths = <String>[];
    final pathRewriteMap = <String, String>{};
    final inlineMap = <String, String?>{};
    final idRewriteMap = <String, String>{};
    var importedImages = 0;
    var importedFiles = 0;

    try {
      for (final entry in stagedAssets.entries) {
        final archivePath = entry.key;
        final data = entry.value;
        final newAttId = _uuid.v4();
        final rawBase = p.posix.basename(archivePath);
        final strippedName = _stripLeadingIdPrefix(rawBase);
        final safeName = _sanitizeFileName(strippedName);

        final storedPath = await FileBridge.storeManagedBytes(
          bytes: data,
          attachmentId: newAttId,
          fileName: safeName,
        );
        writtenManagedPaths.add(storedPath);
        pathRewriteMap[archivePath] = storedPath;
        idRewriteMap[archivePath] = newAttId;
        inlineMap[archivePath] = isWeb
            ? WebAttachmentStore.encodeForPersistence(data)
            : null;

        if (archivePath.startsWith('images/')) {
          importedImages++;
        } else {
          importedFiles++;
        }
      }

      // Rewrite attachment references inside conversations.json.
      final rawConvs = conversationsPayload['conversations'] as List<dynamic>;
      for (final rawEntry in rawConvs) {
        if (rawEntry is! Map) continue;
        final msgs = rawEntry['messages'];
        if (msgs is! List) continue;
        for (final rawMsg in msgs) {
          if (rawMsg is! Map) continue;
          final rawAtts = rawMsg['attachments'];
          if (rawAtts is! List) continue;
          final updatedAtts = <Map<String, dynamic>>[];
          for (final rawAtt in rawAtts) {
            if (rawAtt is! Map) continue;
            final attMap = Map<String, dynamic>.from(rawAtt);
            final oldPath = (attMap['path'] ?? '').toString();
            final rewrittenPath = pathRewriteMap[oldPath];
            if (rewrittenPath != null) {
              attMap['id'] = idRewriteMap[oldPath] ?? _uuid.v4();
              attMap['path'] = rewrittenPath;
              final size = stagedAssets[oldPath]?.length;
              if (size != null) attMap['size'] = size;
              final inline = inlineMap[oldPath];
              if (inline != null) {
                attMap['inlineData'] = inline;
              } else {
                attMap.remove('inlineData');
              }
            } else {
              // Never persist arbitrary host filesystem paths from untrusted archives.
              attMap['path'] = '';
            }
            updatedAtts.add(attMap);
          }
          rawMsg['attachments'] = updatedAtts;
        }
      }

      final result = await _jsonService.importFromDecodedPayload(
        conversationsPayload,
        allowedManagedPaths: writtenManagedPaths.toSet(),
      );
      return StorageImportResult(
        importedConversations: result.importedCount,
        importedImages: importedImages,
        importedFiles: importedFiles,
        restoredBytes: actualAssetBytes + conversationsRawBytes.length,
      );
    } catch (_) {
      for (final managedPath in writtenManagedPaths) {
        try {
          await FileBridge.deleteManagedFile(managedPath);
        } catch (_) {}
      }
      rethrow;
    }
  }

  /// Opens the platform save dialog (or Web download) for a `.alpha.zip` archive.
  Future<Uri?> saveAlphaZipFile({
    required Uint8List bytes,
    required String fileName,
    String? dialogTitle,
  }) {
    final trimmed = fileName.trim();
    final safeName = trimmed.toLowerCase().endsWith(
      StorageConstants.archiveExtension,
    )
        ? trimmed
        : '$trimmed${StorageConstants.archiveExtension}';
    return FilePicker.saveFile(
      fileName: safeName,
      bytes: bytes,
      mimeType: 'application/zip',
      dialogTitle: dialogTitle,
    );
  }

  /// Picks a `.alpha.zip` file cross-platform (using `.zip` filter for OS
  /// compatibility with double extensions) and restores its contents.
  Future<StorageImportResult?> pickAndImportAlphaZip({
    bool? isWebOverride,
  }) async {
    final file = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: const ['zip'],
    );
    if (file == null) return null;

    Uint8List? bytes = await file.readAsBytes();
    final filePath = file.path;
    if (bytes.isEmpty && filePath != null && filePath.isNotEmpty) {
      bytes = await FileBridge.readBytes(filePath);
    }
    if (bytes == null || bytes.isEmpty) {
      throw const ArchiveExtractionException(
        'Không thể đọc dữ liệu file .alpha.zip.',
      );
    }
    return importFromAlphaZipBytes(bytes, isWebOverride: isWebOverride);
  }

  static void _validateArchiveEntryPath(String rawName) {
    if (rawName.isEmpty) {
      throw const ArchiveExtractionException('Phát hiện mục rỗng trong file ZIP.');
    }
    if (rawName.contains('\x00')) {
      throw ArchiveExtractionException(
        'Tên mục không hợp lệ trong file ZIP: "$rawName".',
      );
    }
    if (rawName.startsWith('/') ||
        rawName.contains('\\') ||
        rawName.contains(':')) {
      throw ArchiveExtractionException(
        'Phát hiện đường dẫn không an toàn trong file ZIP: "$rawName".',
      );
    }
    final normalized = rawName.endsWith('/')
        ? rawName.substring(0, rawName.length - 1)
        : rawName;
    for (final segment in normalized.split('/')) {
      if (segment == '..' || segment == '.') {
        throw ArchiveExtractionException(
          'Phát hiện đường dẫn traversal không an toàn trong file ZIP: "$rawName".',
        );
      }
    }
  }

  static Uint8List? _readVerifiedEntry(
    Archive archive,
    String filePath, {
    required int maxEntryBytes,
  }) {
    final file = archive.findFile(filePath);
    if (file == null) return null;
    if (file.size > maxEntryBytes) {
      throw ArchiveExtractionException(
        'Mục "$filePath" vượt giới hạn dung lượng (${StorageService.formatBytes(maxEntryBytes)}).',
      );
    }
    final sink = BoundedOutputStream(
      maxBytes: maxEntryBytes,
      entryName: filePath,
    );
    file.writeContent(sink, freeMemory: true);
    return sink.getBytes();
  }

  static String _sanitizeAttachmentId(String raw) {
    final cleaned = raw.trim().replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');
    if (cleaned.isEmpty) return 'att';
    return cleaned.length > 64 ? cleaned.substring(0, 64) : cleaned;
  }

  static String _sanitizeFileName(String fileName) {
    final name = p.posix.basename(fileName.trim());
    final sanitized = name.replaceAll(RegExp(r'[<>:"/\\|?*\x00-\x1F]'), '_');
    if (sanitized.isEmpty || sanitized == '.' || sanitized == '..') {
      return 'attachment';
    }
    return sanitized;
  }

  static String _stripLeadingIdPrefix(String baseName) {
    final idx = baseName.indexOf('_');
    if (idx <= 0 || idx >= baseName.length - 1) return baseName;
    final prefix = baseName.substring(0, idx);
    final looksLikeId = RegExp(r'^[A-Za-z0-9-]{8,}$').hasMatch(prefix);
    return looksLikeId ? baseName.substring(idx + 1) : baseName;
  }
}
