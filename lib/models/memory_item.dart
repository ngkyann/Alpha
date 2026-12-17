/// Persistent memory fact inspired by `ai-memory`.
class MemoryItem {
  final String id;
  final String content;
  final String category;
  final String? entity;
  final double confidence;
  final int createdAt;
  final int updatedAt;

  const MemoryItem({
    required this.id,
    required this.content,
    this.category = 'general',
    this.entity,
    this.confidence = 0.9,
    required this.createdAt,
    required this.updatedAt,
  });

  MemoryItem copyWith({
    String? content,
    String? category,
    String? entity,
    double? confidence,
    int? updatedAt,
  }) {
    return MemoryItem(
      id: id,
      content: content ?? this.content,
      category: category ?? this.category,
      entity: entity ?? this.entity,
      confidence: confidence ?? this.confidence,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toMap() => {
    'id': id,
    'content': content,
    'category': category,
    'entity': entity,
    'confidence': confidence,
    'createdAt': createdAt,
    'updatedAt': updatedAt,
  };

  factory MemoryItem.fromMap(Map<String, dynamic> map) {
    return MemoryItem(
      id: map['id'] as String,
      content: map['content'] as String,
      category: map['category'] as String? ?? 'general',
      entity: map['entity'] as String?,
      confidence: (map['confidence'] as num?)?.toDouble() ?? 0.9,
      createdAt: (map['createdAt'] as num?)?.toInt() ?? 0,
      updatedAt: (map['updatedAt'] as num?)?.toInt() ?? 0,
    );
  }
}

/// Entity-relationship triple inspired by `Graphiti` temporal knowledge graphs.
class MemoryRelation {
  final String id;
  final String subject;
  final String relation;
  final String object;
  final String? memoryId;
  final int updatedAt;

  const MemoryRelation({
    required this.id,
    required this.subject,
    required this.relation,
    required this.object,
    this.memoryId,
    required this.updatedAt,
  });

  String get displayTriple => '$subject —[$relation]→ $object';

  Map<String, dynamic> toMap() => {
    'id': id,
    'subject': subject,
    'relation': relation,
    'object': object,
    'memoryId': memoryId,
    'updatedAt': updatedAt,
  };

  factory MemoryRelation.fromMap(Map<String, dynamic> map) {
    return MemoryRelation(
      id: map['id'] as String,
      subject: map['subject'] as String,
      relation: map['relation'] as String,
      object: map['object'] as String,
      memoryId: map['memoryId'] as String?,
      updatedAt: (map['updatedAt'] as num?)?.toInt() ?? 0,
    );
  }
}
