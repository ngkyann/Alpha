import 'dart:convert';
import 'dart:typed_data';

import 'package:path/path.dart' as p;

import '../../../platform/file_bridge.dart';

class TextExtractor {
  const TextExtractor({this.maxFileSizeBytes = 10 * 1024 * 1024});

  /// Giới hạn mặc định 10 MB.
  final int maxFileSizeBytes;

  static const Set<String> supportedExtensions = {
    'txt',
    'md',
    'markdown',
    'json',
    'csv',
  };

  /// Kiểm tra định dạng văn bản.
  bool isSupported(String extension) {
    return supportedExtensions.contains(
      extension.replaceFirst('.', '').toLowerCase(),
    );
  }

  /// Trích xuất nội dung văn bản từ file path (native hoặc virtual Web path).
  Future<String> extract(String filePath) async {
    if (filePath.trim().isEmpty) {
      throw const TextExtractionException(
        'Đường dẫn file không được để trống.',
      );
    }

    final stat = await FileBridge.stat(filePath);
    if (stat == null) {
      throw TextExtractionException('Không tìm thấy file: $filePath');
    }
    if (stat.size > maxFileSizeBytes) {
      throw TextExtractionException(
        'File vượt quá giới hạn '
        '${(maxFileSizeBytes / (1024 * 1024)).round()} MB.',
      );
    }

    final bytes = await FileBridge.readBytes(filePath);
    if (bytes == null) {
      throw TextExtractionException('Không tìm thấy file: $filePath');
    }

    return extractBytes(bytes, p.basename(filePath));
  }

  /// Trích xuất nội dung văn bản trực tiếp từ bytes (dùng cho Web và in-memory).
  Future<String> extractBytes(Uint8List bytes, String fileName) async {
    if (bytes.isEmpty) {
      throw const TextExtractionException('File không có nội dung.');
    }

    if (bytes.length > maxFileSizeBytes) {
      throw TextExtractionException(
        'File vượt quá giới hạn '
        '${(maxFileSizeBytes / (1024 * 1024)).round()} MB.',
      );
    }

    final extension = _getExtension(fileName);
    if (!isSupported(extension)) {
      throw TextExtractionException('Không hỗ trợ định dạng .$extension.');
    }

    try {
      return _decodeUtf8(bytes);
    } on TextExtractionException {
      rethrow;
    } catch (e) {
      throw TextExtractionException('Không thể đọc file: $e');
    }
  }

  /// Giải mã UTF-8 và xử lý BOM.
  String _decodeUtf8(List<int> bytes) {
    try {
      var text = utf8.decode(bytes, allowMalformed: false);

      // Xóa UTF-8 BOM nếu có.
      if (text.startsWith('\uFEFF')) {
        text = text.substring(1);
      }

      return text;
    } catch (_) {
      throw const TextExtractionException(
        'File không sử dụng encoding UTF-8 hợp lệ.',
      );
    }
  }

  String _getExtension(String fileName) {
    final baseName = p.basename(fileName);
    final dotIndex = baseName.lastIndexOf('.');
    if (dotIndex < 0 || dotIndex == baseName.length - 1) {
      return '';
    }
    return baseName.substring(dotIndex + 1).toLowerCase();
  }
}

class TextExtractionException implements Exception {
  final String message;

  const TextExtractionException(this.message);

  @override
  String toString() => message;
}
