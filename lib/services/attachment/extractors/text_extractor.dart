import 'dart:convert';
import 'dart:io';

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

  /// Trích xuất nội dung văn bản từ file.
  Future<String> extract(String filePath) async {
    if (filePath.trim().isEmpty) {
      throw const TextExtractionException(
        'Đường dẫn file không được để trống.',
      );
    }

    final file = File(filePath);

    if (!await file.exists()) {
      throw TextExtractionException('Không tìm thấy file: $filePath');
    }

    final stat = await file.stat();

    if (stat.size <= 0) {
      throw const TextExtractionException('File không có nội dung.');
    }

    if (stat.size > maxFileSizeBytes) {
      throw TextExtractionException(
        'File vượt quá giới hạn '
        '${(maxFileSizeBytes / (1024 * 1024)).round()} MB.',
      );
    }

    final extension = _getExtension(filePath);

    if (!isSupported(extension)) {
      throw TextExtractionException('Không hỗ trợ định dạng .$extension.');
    }

    try {
      final bytes = await file.readAsBytes();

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
    } catch (e) {
      throw const TextExtractionException(
        'File không sử dụng encoding UTF-8 hợp lệ.',
      );
    }
  }

  String _getExtension(String filePath) {
    final fileName = filePath.split(Platform.pathSeparator).last;
    final dotIndex = fileName.lastIndexOf('.');

    if (dotIndex < 0 || dotIndex == fileName.length - 1) {
      return '';
    }

    return fileName.substring(dotIndex + 1).toLowerCase();
  }
}

class TextExtractionException implements Exception {
  final String message;

  const TextExtractionException(this.message);

  @override
  String toString() => message;
}
