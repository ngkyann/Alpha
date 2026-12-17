enum AttachmentType { image, document, file }

/// Nguồn tạo ra tệp đính kèm.
enum AttachmentSource { user, assistant }

class Attachment {
  final String id;
  final String name;

  /// Đường dẫn lưu trữ thực tế (native) hoặc đường dẫn ảo (`web://...` trên Web).
  final String path;

  final AttachmentType type;
  final String? mimeType;
  final int? size;

  /// Optional base64 payload used on Web so small attachments survive reloads.
  final String? inlineData;

  /// Người dùng gửi hoặc AI tạo ra.
  final AttachmentSource source;

  /// Thời điểm tạo attachment.
  final DateTime? createdAt;

  const Attachment({
    required this.id,
    required this.name,
    required this.path,
    required this.type,
    this.mimeType,
    this.size,
    this.inlineData,
    this.source = AttachmentSource.user,
    this.createdAt,
  });

  bool get isImage => type == AttachmentType.image;

  bool get isDocument => type == AttachmentType.document;

  bool get isFile => type == AttachmentType.file;

  bool get isGenerated => source == AttachmentSource.assistant;

  bool get isUserUploaded => source == AttachmentSource.user;

  /// Chuyển Attachment thành Map để lưu trữ.
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'path': path,
      'type': type.name,
      'mimeType': mimeType,
      'size': size,
      if (inlineData != null) 'inlineData': inlineData,
      'source': source.name,
      'createdAt': createdAt?.millisecondsSinceEpoch,
    };
  }

  /// Tạo Attachment từ Map.
  /// Tương thích với dữ liệu cũ chưa có source, createdAt, hoặc inlineData.
  factory Attachment.fromMap(Map<String, dynamic> map) {
    final sourceName = map['source'] as String?;

    return Attachment(
      id: map['id'] as String,
      name: map['name'] as String,
      path: map['path'] as String,
      type: AttachmentType.values.firstWhere(
        (value) => value.name == map['type'],
        orElse: () => AttachmentType.file,
      ),
      mimeType: map['mimeType'] as String?,
      size: (map['size'] as num?)?.toInt(),
      inlineData: map['inlineData'] as String?,
      source: AttachmentSource.values.firstWhere(
        (value) => value.name == sourceName,
        orElse: () => AttachmentSource.user,
      ),
      createdAt: map['createdAt'] == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(
              (map['createdAt'] as num).toInt(),
            ),
    );
  }

  /// Tạo bản sao với dữ liệu được cập nhật.
  Attachment copyWith({
    String? name,
    String? path,
    AttachmentType? type,
    String? mimeType,
    int? size,
    String? inlineData,
    AttachmentSource? source,
    DateTime? createdAt,
    bool clearMimeType = false,
    bool clearSize = false,
    bool clearInlineData = false,
    bool clearCreatedAt = false,
  }) {
    return Attachment(
      id: id,
      name: name ?? this.name,
      path: path ?? this.path,
      type: type ?? this.type,
      mimeType: clearMimeType ? null : mimeType ?? this.mimeType,
      size: clearSize ? null : size ?? this.size,
      inlineData: clearInlineData ? null : inlineData ?? this.inlineData,
      source: source ?? this.source,
      createdAt: clearCreatedAt ? null : createdAt ?? this.createdAt,
    );
  }
}
