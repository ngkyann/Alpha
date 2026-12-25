import 'dart:typed_data';

class AttachmentInput {
  final String name;
  final String path;
  final int? size;
  final Uint8List? bytes;

  /// When true, [path] already points to a managed file in Storage; sending
  /// reuses that file reference without copying or duplicating disk usage.
  final bool isExistingReference;
  final String? existingMimeType;
  final String? existingInlineData;

  const AttachmentInput({
    required this.name,
    required this.path,
    this.size,
    this.bytes,
    this.isExistingReference = false,
    this.existingMimeType,
    this.existingInlineData,
  });

  bool get hasBytes => bytes != null && bytes!.isNotEmpty;

  String get extension {
    final separator = name.lastIndexOf('.');
    if (separator < 0 || separator == name.length - 1) return '';
    return name.substring(separator + 1).toLowerCase();
  }

  bool get isImage => const {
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
  }.contains(extension);
}
