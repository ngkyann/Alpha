import 'package:path/path.dart' as p;

import 'models/extracted_file_type.dart';

class FileTypeDetector {
  const FileTypeDetector();

  static const Map<String, ExtractedFileType> _types = {
    // Text
    'txt': ExtractedFileType.text,
    'md': ExtractedFileType.text,
    'markdown': ExtractedFileType.text,
    'json': ExtractedFileType.text,
    'csv': ExtractedFileType.text,

    // Word
    'docx': ExtractedFileType.document,

    // Excel
    'xlsx': ExtractedFileType.spreadsheet,

    // PowerPoint
    'pptx': ExtractedFileType.presentation,

    // PDF
    'pdf': ExtractedFileType.pdf,

    // Images
    'png': ExtractedFileType.image,
    'jpg': ExtractedFileType.image,
    'jpeg': ExtractedFileType.image,
    'webp': ExtractedFileType.image,
    'gif': ExtractedFileType.image,
    'bmp': ExtractedFileType.image,
    'tif': ExtractedFileType.image,
    'tiff': ExtractedFileType.image,
    'heic': ExtractedFileType.image,
    'heif': ExtractedFileType.image,
  };

  static const Map<String, String> _mimeTypes = {
    'txt': 'text/plain',
    'md': 'text/markdown',
    'markdown': 'text/markdown',
    'json': 'application/json',
    'csv': 'text/csv',

    'docx':
        'application/vnd.openxmlformats-officedocument.wordprocessingml.document',

    'xlsx': 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',

    'pptx':
        'application/vnd.openxmlformats-officedocument.presentationml.presentation',

    'pdf': 'application/pdf',

    'png': 'image/png',
    'jpg': 'image/jpeg',
    'jpeg': 'image/jpeg',
    'webp': 'image/webp',
    'gif': 'image/gif',
    'bmp': 'image/bmp',
    'tif': 'image/tiff',
    'tiff': 'image/tiff',
    'heic': 'image/heic',
    'heif': 'image/heif',
  };

  /// Lấy phần mở rộng của file.
  String getExtension(String filePath) {
    return p.extension(filePath).replaceFirst('.', '').toLowerCase();
  }

  /// Nhận diện loại file.
  ExtractedFileType detectType(String filePath) {
    final extension = getExtension(filePath);

    return _types[extension] ?? ExtractedFileType.unknown;
  }

  /// Lấy MIME type.
  String getMimeType(String filePath) {
    final extension = getExtension(filePath);

    return _mimeTypes[extension] ?? 'application/octet-stream';
  }

  /// Kiểm tra định dạng có được hỗ trợ không.
  bool isSupported(String filePath) {
    return detectType(filePath) != ExtractedFileType.unknown;
  }

  /// Kiểm tra file có phải ảnh không.
  bool isImage(String filePath) {
    return detectType(filePath) == ExtractedFileType.image;
  }

  /// Kiểm tra file có phải tài liệu Office không.
  bool isOfficeDocument(String filePath) {
    final type = detectType(filePath);

    return type == ExtractedFileType.document ||
        type == ExtractedFileType.spreadsheet ||
        type == ExtractedFileType.presentation;
  }

  /// Danh sách định dạng được hỗ trợ.
  List<String> get supportedExtensions {
    return List.unmodifiable(_types.keys);
  }
}
