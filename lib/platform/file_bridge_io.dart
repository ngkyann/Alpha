import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'web_attachment_store.dart';

class PlatformFileStat {
  final int size;
  final int modifiedMicros;

  const PlatformFileStat({required this.size, required this.modifiedMicros});
}

/// Native IO implementation backing file operations and image rendering.
abstract final class FileBridge {
  static const String _storageFolder = 'attachments';

  static Future<Directory> _storageDir() async {
    final appDirectory = await getApplicationSupportDirectory();
    final directory = Directory(p.join(appDirectory.path, _storageFolder));
    if (!await directory.exists()) {
      await directory.create(recursive: true);
    }
    return directory;
  }

  static Future<bool> exists(String path, {String? inlineBase64}) async {
    if (path.startsWith('web://')) {
      return WebAttachmentStore.contains(path, inlineBase64: inlineBase64);
    }
    if (path.trim().isEmpty) {
      return inlineBase64 != null && inlineBase64.isNotEmpty;
    }
    if (await File(path).exists()) return true;
    return inlineBase64 != null && inlineBase64.isNotEmpty;
  }

  static Future<PlatformFileStat?> stat(
    String path, {
    String? inlineBase64,
  }) async {
    if (path.startsWith('web://')) {
      final data = WebAttachmentStore.get(path, inlineBase64: inlineBase64);
      if (data == null) return null;
      return PlatformFileStat(size: data.length, modifiedMicros: 0);
    }
    if (path.trim().isNotEmpty) {
      final file = File(path);
      if (await file.exists()) {
        final s = await file.stat();
        if (s.type == FileSystemEntityType.file) {
          return PlatformFileStat(
            size: s.size,
            modifiedMicros: s.modified.microsecondsSinceEpoch,
          );
        }
      }
    }
    if (inlineBase64 != null && inlineBase64.isNotEmpty) {
      try {
        final bytes = base64Decode(inlineBase64);
        return PlatformFileStat(size: bytes.length, modifiedMicros: 0);
      } catch (_) {
        return null;
      }
    }
    return null;
  }

  static Future<Uint8List?> readBytes(
    String path, {
    String? inlineBase64,
  }) async {
    if (path.startsWith('web://')) {
      return WebAttachmentStore.get(path, inlineBase64: inlineBase64);
    }
    if (path.trim().isNotEmpty) {
      final file = File(path);
      if (await file.exists()) {
        return file.readAsBytes();
      }
    }
    if (inlineBase64 != null && inlineBase64.isNotEmpty) {
      try {
        return base64Decode(inlineBase64);
      } catch (_) {
        return null;
      }
    }
    return null;
  }

  static int _tempCounter = 0;

  static Future<String> storeManagedBytes({
    required Uint8List bytes,
    required String attachmentId,
    required String fileName,
  }) async {
    final directory = await _storageDir();
    final safeId = sanitizeAttachmentId(attachmentId);
    final safeName = _sanitizeFileName(fileName);
    final extension = p.extension(safeName);
    final baseName = p.basenameWithoutExtension(safeName);
    final destinationPath = p.normalize(
      p.absolute(
        p.join(
          directory.path,
          '${safeId}_$baseName$extension',
        ),
      ),
    );
    final root = p.normalize(p.absolute(directory.path));
    if (!p.isWithin(root, destinationPath)) {
      throw ArgumentError('Invalid attachment destination path.');
    }
    final tempSuffix =
        '${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}_${_tempCounter++}';
    final tempPath = '$destinationPath.$tempSuffix.tmp';
    final tempFile = File(tempPath);
    try {
      await tempFile.writeAsBytes(bytes, flush: true);
      await tempFile.rename(destinationPath);
      return destinationPath;
    } catch (_) {
      if (await tempFile.exists()) {
        try {
          await tempFile.delete();
        } catch (_) {}
      }
      rethrow;
    }
  }

  static Future<bool> deleteManagedFile(String storedPath) async {
    if (storedPath.trim().isEmpty) return false;
    if (storedPath.startsWith('web://')) {
      return WebAttachmentStore.remove(storedPath);
    }
    final directory = await _storageDir();
    final root = p.normalize(p.absolute(directory.path));
    final candidate = p.normalize(p.absolute(storedPath));
    if (!p.isWithin(root, candidate)) return false;

    final file = File(candidate);
    if (!await file.exists()) return false;
    try {
      final resolvedRoot = await directory.resolveSymbolicLinks();
      final resolvedFile = await file.resolveSymbolicLinks();
      if (!p.isWithin(p.normalize(resolvedRoot), p.normalize(resolvedFile))) {
        return false;
      }
    } on FileSystemException {
      return false;
    }
    await file.delete();
    return true;
  }

  static Future<void> clearManagedStorage() async {
    WebAttachmentStore.clear();
    final directory = await _storageDir();
    if (await directory.exists()) {
      await directory.delete(recursive: true);
      await directory.create(recursive: true);
    }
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
    final memoryBytes =
        bytes ??
        (path.startsWith('web://')
            ? WebAttachmentStore.get(path, inlineBase64: inlineBase64)
            : _tryDecodeBase64(inlineBase64));
    if (memoryBytes != null && memoryBytes.isNotEmpty) {
      return Image.memory(
        memoryBytes,
        width: width,
        height: height,
        cacheWidth: cacheWidth,
        fit: fit,
        errorBuilder: errorBuilder,
      );
    }
    if (path.startsWith('web://')) {
      return Builder(
        builder: (context) =>
            errorBuilder?.call(
              context,
              StateError('No image data available for virtual path.'),
              null,
            ) ??
            const SizedBox.shrink(),
      );
    }
    return Image.file(
      File(path),
      width: width,
      height: height,
      cacheWidth: cacheWidth,
      fit: fit,
      errorBuilder: errorBuilder,
    );
  }

  static Uint8List? _tryDecodeBase64(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      return base64Decode(raw);
    } catch (_) {
      return null;
    }
  }

  static String sanitizeAttachmentId(String raw) {
    final cleaned = raw.trim().replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');
    if (cleaned.isEmpty) return 'att';
    return cleaned.length > 64 ? cleaned.substring(0, 64) : cleaned;
  }

  static String _sanitizeFileName(String fileName) {
    final name = p.basename(fileName.trim());
    final sanitized = name.replaceAll(RegExp(r'[<>:"/\\|?*\x00-\x1F]'), '_');
    if (sanitized.isEmpty || sanitized == '.' || sanitized == '..') {
      return 'attachment';
    }
    const maxLen = 64;
    if (sanitized.length <= maxLen) return sanitized;
    final ext = p.extension(sanitized);
    final safeExt = ext.length <= 16 ? ext : '';
    final maxStem = (maxLen - safeExt.length).clamp(8, maxLen);
    final stem = p.basenameWithoutExtension(sanitized);
    return '${stem.substring(0, stem.length > maxStem ? maxStem : stem.length)}$safeExt';
  }
}
