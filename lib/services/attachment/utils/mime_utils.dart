class MimeUtils {
  const MimeUtils._();

  static const Map<String, String> _mimeTypes = {
    // Text
    'txt': 'text/plain',
    'md': 'text/markdown',
    'markdown': 'text/markdown',
    'json': 'application/json',
    'csv': 'text/csv',

    // Office
    'docx':
        'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
    'xlsx': 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
    'pptx':
        'application/vnd.openxmlformats-officedocument.presentationml.presentation',

    // PDF
    'pdf': 'application/pdf',

    // Images
    'png': 'image/png',
    'jpg': 'image/jpeg',
    'jpeg': 'image/jpeg',
    'webp': 'image/webp',
    'gif': 'image/gif',
    'bmp': 'image/bmp',
    'heic': 'image/heic',
    'heif': 'image/heif',
    'tif': 'image/tiff',
    'tiff': 'image/tiff',
    'svg': 'image/svg+xml',
  };

  /// Lấy MIME type từ phần mở rộng.
  static String getMimeType(String extension) {
    final normalized = _normalizeExtension(extension);
    return _mimeTypes[normalized] ?? 'application/octet-stream';
  }

  /// Kiểm tra MIME type có được hỗ trợ không.
  static bool isSupported(String extension) {
    return _mimeTypes.containsKey(_normalizeExtension(extension));
  }

  /// Kiểm tra file có phải ảnh không.
  static bool isImage(String extension) {
    return getMimeType(extension).startsWith('image/');
  }

  /// Kiểm tra ảnh có thể gửi trực tiếp dưới dạng raster không.
  ///
  /// SVG không được tính vì đây là ảnh vector.
  static bool isRasterImage(String extension) {
    const supported = {
      'png',
      'jpg',
      'jpeg',
      'webp',
      'gif',
      'bmp',
      'tif',
      'tiff',
      'heic',
      'heif',
    };

    return supported.contains(_normalizeExtension(extension));
  }

  /// Chuẩn hóa phần mở rộng.
  ///
  /// Ví dụ:
  /// .PNG -> png
  /// JPG  -> jpg
  static String _normalizeExtension(String extension) {
    return extension.trim().replaceFirst(RegExp(r'^\.'), '').toLowerCase();
  }

  /// Lấy danh sách MIME type ảnh.
  static List<String> get supportedImageMimeTypes {
    return _mimeTypes.entries
        .where((entry) => entry.value.startsWith('image/'))
        .map((entry) => entry.value)
        .toSet()
        .toList(growable: false);
  }
}
