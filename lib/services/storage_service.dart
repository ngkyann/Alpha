import 'dart:convert';

import 'package:flutter/foundation.dart' show kIsWeb;

import '../core/constants.dart';
import '../models/attachment.dart';
import '../platform/file_bridge.dart';
import 'attachment/attachment_payload_cache.dart';
import 'database_service.dart';
import 'settings_service.dart';

/// Represents a deduplicated attachment stored globally across conversations.
class StorageAttachmentEntry {
  final String key;
  final Attachment attachment;
  final int bytesSize;
  final List<String> conversationIds;
  final String primaryConversationTitle;
  final int referenceCount;
  final DateTime? timestamp;
  final bool exists;

  const StorageAttachmentEntry({
    required this.key,
    required this.attachment,
    required this.bytesSize,
    required this.conversationIds,
    required this.primaryConversationTitle,
    required this.referenceCount,
    required this.timestamp,
    required this.exists,
  });

  bool get isImage => attachment.isImage;
}

/// Snapshot of Alpha's global storage footprint and platform quota status.
class StorageSnapshot {
  final List<StorageAttachmentEntry> images;
  final List<StorageAttachmentEntry> files;
  final int imagesTotalBytes;
  final int filesTotalBytes;
  final int conversationsCount;
  final int conversationsEstimatedBytes;
  final int totalUsedBytes;
  final int quotaGb;
  final int quotaBytes;
  final bool isWeb;

  const StorageSnapshot({
    required this.images,
    required this.files,
    required this.imagesTotalBytes,
    required this.filesTotalBytes,
    required this.conversationsCount,
    required this.conversationsEstimatedBytes,
    required this.totalUsedBytes,
    required this.quotaGb,
    required this.quotaBytes,
    required this.isWeb,
  });

  double get usageRatio {
    if (quotaBytes <= 0) return 0;
    return (totalUsedBytes / quotaBytes).clamp(0.0, 1.0);
  }

  bool get isNearQuota =>
      quotaBytes > 0 &&
      (totalUsedBytes / quotaBytes) >= StorageConstants.warningThresholdRatio;

  bool get isOverQuota => quotaBytes > 0 && totalUsedBytes >= quotaBytes;
}

/// Scans, measures, and cleans global app storage (images, files, and chats).
class StorageService {
  final DatabaseService _db;
  final SettingsService _settings;

  StorageService({
    DatabaseService? databaseService,
    SettingsService? settingsService,
  }) : _db = databaseService ?? DatabaseService(),
       _settings = settingsService ?? SettingsService();

  /// Builds a global deduplication key so shared references count once.
  static String dedupeKeyFor(Attachment attachment) {
    final path = attachment.path.trim();
    if (path.isNotEmpty) return 'path:$path';
    return 'id:${attachment.id.trim()}';
  }

  /// Formats byte counts cleanly across B, KB, MB, and GB.
  static String formatBytes(int bytes) {
    if (bytes < 0) return '0 B';
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) {
      return '${(bytes / 1024).toStringAsFixed(1)} KB';
    }
    if (bytes < StorageConstants.bytesPerGb) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(bytes / StorageConstants.bytesPerGb).toStringAsFixed(2)} GB';
  }

  /// Computes a full snapshot of images, files, conversations, and quota.
  Future<StorageSnapshot> loadSnapshot({bool? isWebOverride}) async {
    final isWeb = isWebOverride ?? kIsWeb;
    final quotaGb = await _settings.getStorageQuotaGb(
      isWebOverride: isWebOverride,
    );
    final quotaBytes = quotaGb * StorageConstants.bytesPerGb;
    final conversations = await _db.getConversations(includeArchived: true);

    final grouped = <String, _AttachmentAccumulator>{};
    var conversationsEstimatedBytes = 0;

    for (final conv in conversations) {
      final msgs = await _db.getMessages(conv.id);
      final strippedMessages = msgs
          .map(
            (m) => {
              'id': m.id,
              'parentId': m.parentId,
              'role': m.role.name,
              'content': m.content,
              'modelLabel': m.modelLabel,
              'versionGroupId': m.versionGroupId,
              'versionIndex': m.versionIndex,
              'isActiveVersion': m.isActiveVersion,
              'branchParentVersionId': m.branchParentVersionId,
              // Exclude base64 inlineData from chat text size to avoid double
              // counting Web attachments that are tallied under images/files.
              'attachments': m.attachments
                  .map(
                    (a) => {
                      'id': a.id,
                      'name': a.name,
                      'path': a.path,
                      'type': a.type.name,
                      'mimeType': a.mimeType,
                      'size': a.size,
                      'source': a.source.name,
                      'createdAt': a.createdAt?.millisecondsSinceEpoch,
                    },
                  )
                  .toList(growable: false),
            },
          )
          .toList(growable: false);
      final payload = jsonEncode({
        'conversation': conv.toMap(),
        'messages': strippedMessages,
      });
      conversationsEstimatedBytes += utf8.encode(payload).length;

      for (final msg in msgs) {
        for (final att in msg.attachments) {
          final key = dedupeKeyFor(att);
          final existing = grouped[key];
          if (existing == null) {
            grouped[key] = _AttachmentAccumulator(
              key: key,
              primary: att,
              conversationIds: {conv.id},
              primaryTitle: conv.title,
              referenceCount: 1,
              latestTimestamp:
                  att.createdAt ??
                  DateTime.fromMillisecondsSinceEpoch(conv.updatedAt),
            );
          } else {
            existing.conversationIds.add(conv.id);
            existing.referenceCount++;
            if ((existing.primary.inlineData == null ||
                    existing.primary.inlineData!.isEmpty) &&
                att.inlineData != null &&
                att.inlineData!.isNotEmpty) {
              existing.primary = att;
            }
            final candidateTs =
                att.createdAt ??
                DateTime.fromMillisecondsSinceEpoch(conv.updatedAt);
            if (existing.latestTimestamp == null ||
                candidateTs.isAfter(existing.latestTimestamp!)) {
              existing.latestTimestamp = candidateTs;
            }
          }
        }
      }
    }

    final images = <StorageAttachmentEntry>[];
    final files = <StorageAttachmentEntry>[];
    var imagesTotalBytes = 0;
    var filesTotalBytes = 0;

    for (final acc in grouped.values) {
      final stat = await FileBridge.stat(
        acc.primary.path,
        inlineBase64: acc.primary.inlineData,
      );
      final exists = stat != null;
      final size = stat != null ? stat.size : 0;
      final timestamp =
          acc.primary.createdAt ??
          (stat != null && stat.modifiedMicros > 0
              ? DateTime.fromMicrosecondsSinceEpoch(stat.modifiedMicros)
              : acc.latestTimestamp);

      final entry = StorageAttachmentEntry(
        key: acc.key,
        attachment: acc.primary,
        bytesSize: size,
        conversationIds: acc.conversationIds.toList(growable: false),
        primaryConversationTitle: acc.primaryTitle,
        referenceCount: acc.referenceCount,
        timestamp: timestamp,
        exists: exists,
      );

      if (entry.isImage) {
        images.add(entry);
        imagesTotalBytes += size;
      } else {
        files.add(entry);
        filesTotalBytes += size;
      }
    }

    int compareEntries(StorageAttachmentEntry a, StorageAttachmentEntry b) {
      final ta = a.timestamp?.millisecondsSinceEpoch ?? 0;
      final tb = b.timestamp?.millisecondsSinceEpoch ?? 0;
      final byDate = tb.compareTo(ta);
      if (byDate != 0) return byDate;
      return a.attachment.name.toLowerCase().compareTo(
        b.attachment.name.toLowerCase(),
      );
    }

    images.sort(compareEntries);
    files.sort(compareEntries);

    return StorageSnapshot(
      images: images,
      files: files,
      imagesTotalBytes: imagesTotalBytes,
      filesTotalBytes: filesTotalBytes,
      conversationsCount: conversations.length,
      conversationsEstimatedBytes: conversationsEstimatedBytes,
      totalUsedBytes:
          imagesTotalBytes + filesTotalBytes + conversationsEstimatedBytes,
      quotaGb: quotaGb,
      quotaBytes: quotaBytes,
      isWeb: isWeb,
    );
  }

  /// Removes all DB references to [entry] and deletes its managed file safely.
  Future<void> deleteAttachment(StorageAttachmentEntry entry) async {
    await _db.removeAttachmentReferences(
      storagePath: entry.attachment.path,
      attachmentId: entry.attachment.id,
    );
    final path = entry.attachment.path.trim();
    if (path.isNotEmpty) {
      await FileBridge.deleteManagedFile(path);
    }
    AttachmentPayloadCache.clear();
  }

  /// Deletes every conversation, message, and managed attachment file.
  Future<void> deleteAllConversationsAndAttachments() async {
    await _db.clearAll();
    await FileBridge.clearManagedStorage();
    AttachmentPayloadCache.clear();
  }

  /// Returns whether storing [incomingBytes] stays within the active quota.
  Future<bool> canStoreAdditionalBytes(
    int incomingBytes, {
    bool? isWebOverride,
  }) async {
    if (incomingBytes <= 0) return true;
    final snapshot = await loadSnapshot(isWebOverride: isWebOverride);
    return snapshot.totalUsedBytes + incomingBytes <= snapshot.quotaBytes;
  }
}

class _AttachmentAccumulator {
  final String key;
  Attachment primary;
  final Set<String> conversationIds;
  final String primaryTitle;
  int referenceCount;
  DateTime? latestTimestamp;

  _AttachmentAccumulator({
    required this.key,
    required this.primary,
    required this.conversationIds,
    required this.primaryTitle,
    required this.referenceCount,
    required this.latestTimestamp,
  });
}
