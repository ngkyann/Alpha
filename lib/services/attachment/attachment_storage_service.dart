import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

class AttachmentStorageService {
  static const String _storageFolder = 'attachments';

  Future<Directory> getStorageDirectory() async {
    final appDirectory = await getApplicationSupportDirectory();
    final directory = Directory(p.join(appDirectory.path, _storageFolder));
    if (!await directory.exists()) {
      await directory.create(recursive: true);
    }
    return directory;
  }

  /// Saves by copying to a temporary file in the same directory, then renaming
  /// it into place. An interrupted copy therefore does not leave a partial
  /// attachment under its final name.
  Future<String> saveFile({
    required String sourcePath,
    required String attachmentId,
    required String fileName,
  }) async {
    if (sourcePath.trim().isEmpty) {
      throw const AttachmentStorageException(
        'Đường dẫn file nguồn không được để trống.',
      );
    }
    if (attachmentId.trim().isEmpty) {
      throw const AttachmentStorageException(
        'ID tệp đính kèm không được để trống.',
      );
    }

    final sourceFile = File(sourcePath);
    if (!await sourceFile.exists()) {
      throw AttachmentStorageException(
        'Không tìm thấy file nguồn: $sourcePath',
      );
    }
    final stat = await sourceFile.stat();
    if (stat.type != FileSystemEntityType.file || stat.size <= 0) {
      throw const AttachmentStorageException(
        'File nguồn không hợp lệ hoặc không có dữ liệu.',
      );
    }

    final directory = await getStorageDirectory();
    final safeName = _sanitizeFileName(fileName);
    final extension = p.extension(safeName);
    final baseName = p.basenameWithoutExtension(safeName);
    final storedName = '${attachmentId}_$baseName$extension';
    final destinationPath = p.join(directory.path, storedName);

    final normalizedSource = p.normalize(p.absolute(sourceFile.path));
    final normalizedDestination = p.normalize(p.absolute(destinationPath));
    if (normalizedSource == normalizedDestination) return destinationPath;

    final temporaryPath = '$destinationPath.$attachmentId.tmp';
    final temporaryFile = File(temporaryPath);
    try {
      await sourceFile.copy(temporaryPath);
      final copiedStat = await temporaryFile.stat();
      if (copiedStat.type != FileSystemEntityType.file ||
          copiedStat.size != stat.size) {
        throw const AttachmentStorageException(
          'File được sao chép không đầy đủ.',
        );
      }

      // The temporary file and target are on the same filesystem.
      await temporaryFile.rename(destinationPath);
      return destinationPath;
    } catch (error) {
      try {
        if (await temporaryFile.exists()) await temporaryFile.delete();
      } on FileSystemException {
        // Preserve the original error.
      }
      if (error is AttachmentStorageException) rethrow;
      throw AttachmentStorageException(
        'Không thể lưu file "$fileName": $error',
      );
    }
  }

  Future<File?> getFile(String storedPath) async {
    if (storedPath.trim().isEmpty) return null;
    final file = File(storedPath);
    if (!await file.exists()) return null;
    return file;
  }

  Future<bool> fileExists(String storedPath) async {
    if (storedPath.trim().isEmpty) return false;
    return File(storedPath).exists();
  }

  Future<int?> getFileSize(String storedPath) async {
    final file = await getFile(storedPath);
    if (file == null) return null;
    return file.length();
  }

  /// Deletes only files contained by Alpha's managed attachment directory.
  Future<bool> deleteManagedFile(String storedPath) async {
    if (storedPath.trim().isEmpty) return false;

    final directory = await getStorageDirectory();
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

  /// Legacy general deletion API. Prefer [deleteManagedFile] for attachments.
  Future<void> deleteFile(String storedPath) async {
    if (storedPath.trim().isEmpty) return;
    final file = File(storedPath);
    if (await file.exists()) await file.delete();
  }

  Future<void> clearStorage() async {
    final directory = await getStorageDirectory();
    if (await directory.exists()) {
      await directory.delete(recursive: true);
      await directory.create(recursive: true);
    }
  }

  String _sanitizeFileName(String fileName) {
    final name = p.basename(fileName.trim());
    final sanitized = name.replaceAll(RegExp(r'[<>:"/\\|?*\x00-\x1F]'), '_');
    if (sanitized.isEmpty || sanitized == '.' || sanitized == '..') {
      return 'attachment';
    }
    return sanitized;
  }
}

class AttachmentStorageException implements Exception {
  final String message;
  const AttachmentStorageException(this.message);
  @override
  String toString() => message;
}
