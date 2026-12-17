class Conversation {
  final String id;
  final String title;
  final int createdAt;
  final int updatedAt;
  final bool isArchived;
  final bool isPinned;
  final String? parentConversationId;
  final String? branchedFromMessageId;
  final String? contextSummary;
  final String? compressedUpToMessageId;
  final bool compressionDeclined;

  const Conversation({
    required this.id,
    required this.title,
    required this.createdAt,
    required this.updatedAt,
    this.isArchived = false,
    this.isPinned = false,
    this.parentConversationId,
    this.branchedFromMessageId,
    this.contextSummary,
    this.compressedUpToMessageId,
    this.compressionDeclined = false,
  });

  DateTime get createdDate => DateTime.fromMillisecondsSinceEpoch(createdAt);

  DateTime get updatedDate => DateTime.fromMillisecondsSinceEpoch(updatedAt);

  bool get isBranch =>
      parentConversationId != null && parentConversationId!.isNotEmpty;

  bool get hasCompressedContext =>
      contextSummary != null && contextSummary!.trim().isNotEmpty;

  factory Conversation.fromMap(Map<String, dynamic> map) {
    return Conversation(
      id: map['id'] as String,
      title: map['title'] as String,
      createdAt: (map['createdAt'] as num).toInt(),
      updatedAt: (map['updatedAt'] as num).toInt(),
      isArchived: (map['isArchived'] as num? ?? 0).toInt() == 1,
      isPinned: (map['isPinned'] as num? ?? 0).toInt() == 1,
      parentConversationId: map['parentConversationId'] as String?,
      branchedFromMessageId: map['branchedFromMessageId'] as String?,
      contextSummary: map['contextSummary'] as String?,
      compressedUpToMessageId: map['compressedUpToMessageId'] as String?,
      compressionDeclined:
          (map['compressionDeclined'] as num? ?? 0).toInt() == 1,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'title': title,
      'createdAt': createdAt,
      'updatedAt': updatedAt,
      'isArchived': isArchived ? 1 : 0,
      'isPinned': isPinned ? 1 : 0,
      'parentConversationId': parentConversationId,
      'branchedFromMessageId': branchedFromMessageId,
      'contextSummary': contextSummary,
      'compressedUpToMessageId': compressedUpToMessageId,
      'compressionDeclined': compressionDeclined ? 1 : 0,
    };
  }

  Conversation copyWith({
    String? title,
    int? updatedAt,
    bool? isArchived,
    bool? isPinned,
    String? parentConversationId,
    String? branchedFromMessageId,
    String? contextSummary,
    String? compressedUpToMessageId,
    bool? compressionDeclined,
    bool clearCompression = false,
  }) {
    return Conversation(
      id: id,
      title: title ?? this.title,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      isArchived: isArchived ?? this.isArchived,
      isPinned: isPinned ?? this.isPinned,
      parentConversationId: parentConversationId ?? this.parentConversationId,
      branchedFromMessageId:
          branchedFromMessageId ?? this.branchedFromMessageId,
      contextSummary: clearCompression
          ? null
          : (contextSummary ?? this.contextSummary),
      compressedUpToMessageId: clearCompression
          ? null
          : (compressedUpToMessageId ?? this.compressedUpToMessageId),
      compressionDeclined: compressionDeclined ?? this.compressionDeclined,
    );
  }
}
