import 'dart:typed_data';

class AttachmentInput {
  final String name;
  final String path;
  final int? size;
  final Uint8List? bytes;

  const AttachmentInput({
    required this.name,
    required this.path,
    this.size,
    this.bytes,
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
