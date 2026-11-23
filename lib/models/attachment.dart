enum AttachmentType { image, document, file }

class Attachment {
  final String id;
  final String name;
  final String path;
  final AttachmentType type;
  final String? mimeType;
  final int? size;

  const Attachment({
    required this.id,
    required this.name,
    required this.path,
    required this.type,
    this.mimeType,
    this.size,
  });

  /// Kiểm tra tệp có phải hình ảnh hay không.
  bool get isImage => type == AttachmentType.image;

  /// Kiểm tra tệp có phải tài liệu hay không.
  bool get isDocument => type == AttachmentType.document;

  /// Kiểm tra tệp có phải tệp thông thường hay không.
  bool get isFile => type == AttachmentType.file;

  /// Chuyển Attachment thành Map để lưu trữ.
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'path': path,
      'type': type.name,
      'mimeType': mimeType,
      'size': size,
    };
  }

  /// Tạo Attachment từ Map.
  factory Attachment.fromMap(Map<String, dynamic> map) {
    return Attachment(
      id: map['id'] as String,
      name: map['name'] as String,
      path: map['path'] as String,
      type: AttachmentType.values.firstWhere(
        (value) => value.name == map['type'],
        orElse: () => AttachmentType.file,
      ),
      mimeType: map['mimeType'] as String?,
      size: map['size'] as int?,
    );
  }

  /// Tạo bản sao với dữ liệu được cập nhật.
  Attachment copyWith({
    String? name,
    String? path,
    AttachmentType? type,
    String? mimeType,
    int? size,
  }) {
    return Attachment(
      id: id,
      name: name ?? this.name,
      path: path ?? this.path,
      type: type ?? this.type,
      mimeType: mimeType ?? this.mimeType,
      size: size ?? this.size,
    );
  }
}
