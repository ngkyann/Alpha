import 'dart:collection';

import '../../models/attachment.dart';
import '../../platform/file_bridge.dart';
import 'file_extractor.dart';
import 'models/extracted_file.dart';

/// Shared bounded process-wide LRU cache for extracted attachment payloads
/// across both Gemini and OpenAI-compatible clients (32 MB total, not 2 × 32 MB).
///
/// Keys empty-path inline-only attachments by `attachment.id` so storing one
/// inline attachment never evicts unrelated inline attachments.
class AttachmentPayloadCache {
  AttachmentPayloadCache._();

  static const int maxCachedFileBytes = 8 * 1024 * 1024;
  static const int maxCacheBytes = 32 * 1024 * 1024;

  static final LinkedHashMap<String, _CacheEntry> _entries =
      LinkedHashMap<String, _CacheEntry>();
  static int _totalBytes = 0;

  static Future<ExtractedFile> extract(
    Attachment attachment,
    FileExtractor extractor,
  ) async {
    final filePath = attachment.path;
    final stat = await FileBridge.stat(
      filePath,
      inlineBase64: attachment.inlineData,
    );
    final identityPrefix = filePath.isNotEmpty
        ? 'p:$filePath|'
        : 'i:${attachment.id}|';
    final cacheKey =
        '$identityPrefix${attachment.id}|${stat?.size ?? 0}|${stat?.modifiedMicros ?? 0}';

    final cached = _entries.remove(cacheKey);
    if (cached != null) {
      _entries[cacheKey] = cached;
      return cached.file;
    }

    final extracted = await extractor.extract(
      filePath,
      inlineBase64: attachment.inlineData,
      fallbackFileName: attachment.name,
    );
    final statSize = stat?.size ?? extracted.size;
    final byteCount = extracted.bytes?.length ?? 0;
    final textLength = (extracted.text?.length ?? 0) * 2;
    final estimatedWeight = statSize >= byteCount
        ? (statSize >= textLength ? statSize : textLength)
        : (byteCount >= textLength ? byteCount : textLength);

    if (estimatedWeight <= maxCachedFileBytes &&
        estimatedWeight <= maxCacheBytes) {
      final staleKeys = _entries.keys
          .where((key) => key.startsWith(identityPrefix))
          .toList(growable: false);
      for (final key in staleKeys) {
        _totalBytes -= _entries.remove(key)!.weight;
      }

      while (_entries.isNotEmpty &&
          _totalBytes + estimatedWeight > maxCacheBytes) {
        final oldestKey = _entries.keys.first;
        _totalBytes -= _entries.remove(oldestKey)!.weight;
      }

      _entries[cacheKey] = _CacheEntry(
        file: extracted,
        weight: estimatedWeight,
      );
      _totalBytes += estimatedWeight;
    }
    return extracted;
  }

  static void clear() {
    _entries.clear();
    _totalBytes = 0;
  }
}

class _CacheEntry {
  final ExtractedFile file;
  final int weight;
  const _CacheEntry({required this.file, required this.weight});
}
