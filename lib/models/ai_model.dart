enum AiProvider { google, local }

enum AiModelType { cloud, local }

class AiModel {
  final String id;
  final String name;
  final String provider;
  final AiModelType type;
  final bool supportsStreaming;
  final bool isAvailable;

  const AiModel({
    required this.id,
    required this.name,
    required this.provider,
    required this.type,
    this.supportsStreaming = true,
    this.isAvailable = true,
  });

  /// Model Gemini.
  bool get isCloud => type == AiModelType.cloud;

  /// Model chạy trực tiếp trên thiết bị.
  bool get isLocal => type == AiModelType.local;

  /// Chuyển model thành Map.
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'provider': provider,
      'type': type.name,
      'supportsStreaming': supportsStreaming,
      'isAvailable': isAvailable,
    };
  }

  /// Khôi phục model từ Map.
  factory AiModel.fromMap(Map<String, dynamic> map) {
    return AiModel(
      id: map['id'] as String,
      name: map['name'] as String,
      provider: map['provider'] as String,
      type: AiModelType.values.firstWhere(
        (value) => value.name == map['type'],
        orElse: () => AiModelType.cloud,
      ),
      supportsStreaming: map['supportsStreaming'] as bool? ?? true,
      isAvailable: map['isAvailable'] as bool? ?? true,
    );
  }

  AiModel copyWith({
    String? name,
    String? provider,
    AiModelType? type,
    bool? supportsStreaming,
    bool? isAvailable,
  }) {
    return AiModel(
      id: id,
      name: name ?? this.name,
      provider: provider ?? this.provider,
      type: type ?? this.type,
      supportsStreaming: supportsStreaming ?? this.supportsStreaming,
      isAvailable: isAvailable ?? this.isAvailable,
    );
  }
}
