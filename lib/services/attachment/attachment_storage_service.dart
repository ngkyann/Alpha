import 'dart:typed_data';

import '../../platform/file_bridge.dart';

class AttachmentStorageService {
  /// Saves bytes into managed local storage (native) or Web memory store.
  Future<String> saveBytes({
    required Uint8List bytes,
    required String attachmentId,
    required String fileName,
  }) async {
    if (bytes.isEmpty) {
      throw const AttachmentStorageException(
        'File nguồn không hợp lệ hoặc không có dữ liệu.',
      );
    }
    if (attachmentId.trim().isEmpty) {
      throw const AttachmentStorageException(
        'ID tệp đính kèm không được để trống.',
      );
    }

    try {
      return await FileBridge.storeManagedBytes(
        bytes: bytes,
        attachmentId: attachmentId,
        fileName: fileName,
      );
    } catch (error) {
      if (error is AttachmentStorageException) rethrow;
      throw AttachmentStorageException(
        'Không thể lưu file "$fileName": $error',
      );
    }
  }

  /// Legacy path-based save wrapper delegating through [FileBridge].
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

    final bytes = await FileBridge.readBytes(sourcePath);
    if (bytes == null || bytes.isEmpty) {
      throw AttachmentStorageException(
        'Không tìm thấy hoặc không đọc được file nguồn: $sourcePath',
      );
    }

    return saveBytes(
      bytes: bytes,
      attachmentId: attachmentId,
      fileName: fileName,
    );
  }

  Future<bool> fileExists(String storedPath, {String? inlineBase64}) {
    return FileBridge.exists(storedPath, inlineBase64: inlineBase64);
  }

  Future<int?> getFileSize(String storedPath, {String? inlineBase64}) async {
    final stat = await FileBridge.stat(storedPath, inlineBase64: inlineBase64);
    return stat?.size;
  }

  Future<bool> deleteManagedFile(String storedPath) {
    return FileBridge.deleteManagedFile(storedPath);
  }

  Future<void> clearStorage() {
    return FileBridge.clearManagedStorage();
  }
}

class AttachmentStorageException implements Exception {
  final String message;
  const AttachmentStorageException(this.message);
  @override
  String toString() => message;
}
