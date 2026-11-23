import 'dart:typed_data';

import 'extracted_file_type.dart';

class ExtractedFile {
  final String fileName;
  final String extension;
  final String mimeType;
  final ExtractedFileType type;

  /// Nội dung văn bản đã trích xuất.
  /// Dùng cho TXT, MD, JSON, CSV, DOCX, XLSX, PPTX và PDF.
  final String? text;

  /// Dữ liệu gốc của file ảnh.
  /// Dùng để gửi trực tiếp cho AI.
  final Uint8List? bytes;

  /// Kích thước file tính bằng byte.
  final int size;

  /// Đường dẫn file gốc.
  final String? path;

  /// Cảnh báo khi file chỉ được xử lý một phần.
  final String? warning;

  const ExtractedFile({
    required this.fileName,
    required this.extension,
    required this.mimeType,
    required this.type,
    required this.size,
    this.text,
    this.bytes,
    this.path,
    this.warning,
  });

  bool get isImage => type == ExtractedFileType.image;

  bool get isPdf => type == ExtractedFileType.pdf;

  bool get isDocument => type == ExtractedFileType.document;

  bool get isSpreadsheet => type == ExtractedFileType.spreadsheet;

  bool get isPresentation => type == ExtractedFileType.presentation;

  bool get isText => type == ExtractedFileType.text;

  bool get hasText => text?.trim().isNotEmpty ?? false;

  bool get hasBytes => bytes?.isNotEmpty ?? false;

  bool get hasWarning => warning != null && warning!.isNotEmpty;

  /// Nội dung file dùng để đưa vào ngữ cảnh hội thoại.
  String? get content => hasText ? text : null;

  ExtractedFile copyWith({
    String? fileName,
    String? extension,
    String? mimeType,
    ExtractedFileType? type,
    String? text,
    Uint8List? bytes,
    int? size,
    String? path,
    String? warning,
    bool clearText = false,
    bool clearBytes = false,
    bool clearPath = false,
    bool clearWarning = false,
  }) {
    return ExtractedFile(
      fileName: fileName ?? this.fileName,
      extension: extension ?? this.extension,
      mimeType: mimeType ?? this.mimeType,
      type: type ?? this.type,
      text: clearText ? null : text ?? this.text,
      bytes: clearBytes ? null : bytes ?? this.bytes,
      size: size ?? this.size,
      path: clearPath ? null : path ?? this.path,
      warning: clearWarning ? null : warning ?? this.warning,
    );
  }
}
