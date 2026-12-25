class Conversation {
  static const Duration temporaryLifetime = Duration(hours: 24);
  static const Duration expiringSoonThreshold = Duration(hours: 3);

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
  final int? expiresAt;
  final int extendedDayCount;
  final int? lastExtendedAt;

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
    this.expiresAt,
    this.extendedDayCount = 0,
    this.lastExtendedAt,
  });

  DateTime get createdDate => DateTime.fromMillisecondsSinceEpoch(createdAt);

  DateTime get updatedDate => DateTime.fromMillisecondsSinceEpoch(updatedAt);

  DateTime? get expiresDate =>
      expiresAt == null ? null : DateTime.fromMillisecondsSinceEpoch(expiresAt!);

  bool get isBranch =>
      parentConversationId != null && parentConversationId!.isNotEmpty;

  bool get hasCompressedContext =>
      contextSummary != null && contextSummary!.trim().isNotEmpty;

  /// True when this conversation is scheduled for automatic deletion after 24h.
  bool get isTemporary => expiresAt != null;

  bool isExpiredAt(DateTime now) =>
      expiresAt != null && !now.isBefore(expiresDate!);

  Duration? remainingTimeAt(DateTime now) {
    final target = expiresDate;
    if (target == null) return null;
    final diff = target.difference(now);
    return diff.isNegative ? Duration.zero : diff;
  }

  /// True when a temporary conversation has strictly less than 3 hours left.
  bool isExpiringSoonAt(DateTime now) {
    final remaining = remainingTimeAt(now);
    if (remaining == null) return false;
    return remaining < expiringSoonThreshold;
  }

  /// Compact countdown label suitable for badges and banners.
  String formatRemainingTimeAt(DateTime now, {required bool isVi}) {
    final remaining = remainingTimeAt(now);
    if (remaining == null) return '';
    if (remaining == Duration.zero) {
      return isVi ? 'Hết hạn' : 'Expired';
    }
    final days = remaining.inDays;
    final hours = remaining.inHours % 24;
    final minutes = remaining.inMinutes % 60;
    if (days > 0) {
      return hours > 0 ? '${days}d ${hours}h' : '${days}d';
    }
    if (remaining.inHours > 0) {
      return minutes > 0 ? '${remaining.inHours}h ${minutes}m' : '${remaining.inHours}h';
    }
    if (minutes > 0) {
      return '${minutes}m';
    }
    return '<1m';
  }

  /// True when a temporary chat can be extended by +1 day (max once per calendar day).
  bool canExtendOn(DateTime now) {
    if (!isTemporary) return false;
    if (lastExtendedAt == null) return true;
    final last = DateTime.fromMillisecondsSinceEpoch(lastExtendedAt!).toLocal();
    final localNow = now.toLocal();
    return last.year != localNow.year ||
        last.month != localNow.month ||
        last.day != localNow.day;
  }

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
      expiresAt: (map['expiresAt'] as num?)?.toInt(),
      extendedDayCount: (map['extendedDayCount'] as num? ?? 0).toInt(),
      lastExtendedAt: (map['lastExtendedAt'] as num?)?.toInt(),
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
      'expiresAt': expiresAt,
      'extendedDayCount': extendedDayCount,
      'lastExtendedAt': lastExtendedAt,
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
    int? expiresAt,
    int? extendedDayCount,
    int? lastExtendedAt,
    bool clearCompression = false,
    bool clearExpiry = false,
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
      expiresAt: clearExpiry ? null : (expiresAt ?? this.expiresAt),
      extendedDayCount: clearExpiry
          ? 0
          : (extendedDayCount ?? this.extendedDayCount),
      lastExtendedAt: clearExpiry
          ? null
          : (lastExtendedAt ?? this.lastExtendedAt),
    );
  }
}
