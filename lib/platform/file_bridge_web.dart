import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;

import '../widgets/alpha_icons.dart';
import 'web_attachment_store.dart';

class PlatformFileStat {
  final int size;
  final int modifiedMicros;

  const PlatformFileStat({required this.size, required this.modifiedMicros});
}

/// Web implementation using bounded in-memory / inline-persisted byte buffers.
abstract final class FileBridge {
  static Future<bool> exists(String path, {String? inlineBase64}) async {
    return WebAttachmentStore.contains(path, inlineBase64: inlineBase64);
  }

  static Future<PlatformFileStat?> stat(
    String path, {
    String? inlineBase64,
  }) async {
    final data = WebAttachmentStore.get(path, inlineBase64: inlineBase64);
    if (data == null) return null;
    return PlatformFileStat(size: data.length, modifiedMicros: 0);
  }

  static Future<Uint8List?> readBytes(
    String path, {
    String? inlineBase64,
  }) async {
    return WebAttachmentStore.get(path, inlineBase64: inlineBase64);
  }

  static String sanitizeAttachmentId(String raw) {
    final cleaned = raw.trim().replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');
    if (cleaned.isEmpty) return 'att';
    return cleaned.length > 64 ? cleaned.substring(0, 64) : cleaned;
  }

  static Future<String> storeManagedBytes({
    required Uint8List bytes,
    required String attachmentId,
    required String fileName,
  }) async {
    final safeId = sanitizeAttachmentId(attachmentId);
    final safeName = _sanitizeFileName(fileName);
    final virtualPath = 'web://attachments/${safeId}_$safeName';
    final stored = WebAttachmentStore.put(virtualPath, bytes);
    if (!stored && bytes.isNotEmpty) {
      throw StateError(
        'File exceeds the 64 MB browser in-memory attachment limit.',
      );
    }
    return virtualPath;
  }

  static Future<bool> deleteManagedFile(String storedPath) async {
    return WebAttachmentStore.remove(storedPath);
  }

  static Future<void> clearManagedStorage() async {
    WebAttachmentStore.clear();
  }

  static Widget buildImage({
    required String path,
    Uint8List? bytes,
    String? inlineBase64,
    double? width,
    double? height,
    int? cacheWidth,
    BoxFit fit = BoxFit.contain,
    Widget Function(BuildContext, Object, StackTrace?)? errorBuilder,
  }) {
    final data =
        bytes ?? WebAttachmentStore.get(path, inlineBase64: inlineBase64);
    if (data == null || data.isEmpty) {
      return Builder(
        builder: (context) =>
            errorBuilder?.call(
              context,
              StateError('No image data available on Web.'),
              null,
            ) ??
            const AlphaIcon(AlphaIcons.brokenImage),
      );
    }
    return Image.memory(
      data,
      width: width,
      height: height,
      cacheWidth: cacheWidth,
      fit: fit,
      errorBuilder: errorBuilder,
    );
  }

  static String _sanitizeFileName(String fileName) {
    final name = p.posix.basename(fileName.trim());
    final sanitized = name.replaceAll(RegExp(r'[<>:"/\\|?*\x00-\x1F]'), '_');
    if (sanitized.isEmpty || sanitized == '.' || sanitized == '..') {
      return 'attachment';
    }
    return sanitized;
  }
}
