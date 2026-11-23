class Conversation {
  final String id;
  final String title;
  final int createdAt;
  final int updatedAt;
  final bool isArchived;
  final bool isPinned;

  const Conversation({
    required this.id,
    required this.title,
    required this.createdAt,
    required this.updatedAt,
    this.isArchived = false,
    this.isPinned = false,
  });

  DateTime get createdDate => DateTime.fromMillisecondsSinceEpoch(createdAt);

  DateTime get updatedDate => DateTime.fromMillisecondsSinceEpoch(updatedAt);

  factory Conversation.fromMap(Map<String, dynamic> map) {
    return Conversation(
      id: map['id'] as String,
      title: map['title'] as String,
      createdAt: map['createdAt'] as int,
      updatedAt: map['updatedAt'] as int,
      isArchived: (map['isArchived'] as int? ?? 0) == 1,
      isPinned: (map['isPinned'] as int? ?? 0) == 1,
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
    };
  }

  Conversation copyWith({
    String? title,
    int? updatedAt,
    bool? isArchived,
    bool? isPinned,
  }) {
    return Conversation(
      id: id,
      title: title ?? this.title,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      isArchived: isArchived ?? this.isArchived,
      isPinned: isPinned ?? this.isPinned,
    );
  }
}
