import 'dart:collection';
import 'dart:convert';
import 'dart:typed_data';

/// Bounded in-memory attachment store used on Web where dart:io File is absent.
class WebAttachmentStore {
  WebAttachmentStore._();

  static const int _maxEntries = 128;
  static const int _maxTotalBytes = 64 * 1024 * 1024;
  static const int maxInlinePersistBytes = 2 * 1024 * 1024;

  static final LinkedHashMap<String, Uint8List> _entries =
      LinkedHashMap<String, Uint8List>();
  static int _totalBytes = 0;

  /// Returns `true` if [bytes] were stored; returns `false` without deleting
  /// any existing entry when empty or larger than the 64 MB store ceiling.
  static bool put(String virtualPath, Uint8List bytes) {
    if (virtualPath.isEmpty || bytes.isEmpty) return false;
    if (bytes.length > _maxTotalBytes) return false;

    final existing = _entries.remove(virtualPath);
    if (existing != null) {
      _totalBytes -= existing.length;
    }

    while (_entries.isNotEmpty &&
        (_entries.length >= _maxEntries ||
            _totalBytes + bytes.length > _maxTotalBytes)) {
      final oldestKey = _entries.keys.first;
      _totalBytes -= _entries.remove(oldestKey)!.length;
    }
    _entries[virtualPath] = bytes;
    _totalBytes += bytes.length;
    return true;
  }

  static Uint8List? get(String virtualPath, {String? inlineBase64}) {
    final cached = _entries.remove(virtualPath);
    if (cached != null) {
      _entries[virtualPath] = cached;
      return cached;
    }

    if (inlineBase64 != null && inlineBase64.isNotEmpty) {
      try {
        final decoded = base64Decode(inlineBase64);
        put(virtualPath, decoded);
        return decoded;
      } catch (_) {
        return null;
      }
    }
    return null;
  }

  static bool contains(String virtualPath, {String? inlineBase64}) {
    if (_entries.containsKey(virtualPath)) return true;
    return inlineBase64 != null && inlineBase64.trim().isNotEmpty;
  }

  static bool remove(String virtualPath) {
    final removed = _entries.remove(virtualPath);
    if (removed == null) return false;
    _totalBytes -= removed.length;
    return true;
  }

  static void clear() {
    _entries.clear();
    _totalBytes = 0;
  }

  static String? encodeForPersistence(Uint8List bytes) {
    if (bytes.isEmpty || bytes.length > maxInlinePersistBytes) return null;
    return base64Encode(bytes);
  }
}
