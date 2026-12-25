import '../core/api_key_fingerprint.dart';
import 'ai_provider_preset.dart';

/// Strategy for selecting and rotating across multiple API keys and models.
enum RotationStrategy { smartFallback, roundRobin, priorityOrder }

/// Two-slot key organization per provider:
/// - [general]: Slot 1 (mandatory first slot) accepting any Free or Paid key.
/// - [paidOnly]: Slot 2 strictly dedicated to Paid API keys for privacy/SLA routing.
enum KeyTierSlot { general, paidOnly }

/// Routing policy choosing between Slot 1 (Free/General) and Slot 2 (Paid-Only).
enum KeyTierPreference { autoBySensitivity, preferGeneralFree, preferPaid }

/// A single configured API credential / endpoint entry in the user's pool.
class ApiKeyAccount {
  final String id;
  final String providerId;
  final String label;
  final String apiKey;
  final String? baseUrlOverride;
  final KeyTierSlot tierSlot;
  final bool enabled;
  final int priority;
  final List<String> customModelIds;
  final int createdAt;

  const ApiKeyAccount({
    required this.id,
    required this.providerId,
    required this.label,
    required this.apiKey,
    this.baseUrlOverride,
    this.tierSlot = KeyTierSlot.general,
    this.enabled = true,
    this.priority = 0,
    this.customModelIds = const [],
    this.createdAt = 0,
  });

  AiProviderPreset get preset => ProviderRegistry.byId(providerId);

  bool get isGeneralSlot => tierSlot == KeyTierSlot.general;
  bool get isPaidSlot => tierSlot == KeyTierSlot.paidOnly;

  String get effectiveBaseUrl => ProviderRegistry.resolveBaseUrl(
    providerId: providerId,
    customBaseUrl: baseUrlOverride,
  );

  bool get hasUsableCredential =>
      !preset.requiresApiKey || apiKey.trim().isNotEmpty;

  bool get hasValidConfiguration =>
      hasUsableCredential &&
      (!preset.requiresBaseUrl || effectiveBaseUrl.isNotEmpty);

  /// Stable fingerprint that never leaks the raw secret key into cache keys.
  String get fingerprint => ApiKeyFingerprint.of(
    '$providerId|$effectiveBaseUrl|${apiKey.trim()}',
  );

  String get maskedKey {
    final trimmed = apiKey.trim();
    if (trimmed.isEmpty) return '(no key)';
    if (trimmed.length <= 4) return '••••';
    if (trimmed.length <= 8) {
      return '••••${trimmed.substring(trimmed.length - 2)}';
    }
    return '${trimmed.substring(0, 4)}••••${trimmed.substring(trimmed.length - 4)}';
  }

  ApiKeyAccount copyWith({
    String? providerId,
    String? label,
    String? apiKey,
    String? baseUrlOverride,
    bool clearBaseUrlOverride = false,
    KeyTierSlot? tierSlot,
    bool? enabled,
    int? priority,
    List<String>? customModelIds,
  }) {
    return ApiKeyAccount(
      id: id,
      providerId: providerId ?? this.providerId,
      label: label ?? this.label,
      apiKey: apiKey ?? this.apiKey,
      baseUrlOverride: clearBaseUrlOverride
          ? null
          : (baseUrlOverride ?? this.baseUrlOverride),
      tierSlot: tierSlot ?? this.tierSlot,
      enabled: enabled ?? this.enabled,
      priority: priority ?? this.priority,
      customModelIds: customModelIds ?? this.customModelIds,
      createdAt: createdAt,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'providerId': providerId,
    'label': label,
    'apiKey': apiKey,
    if (baseUrlOverride != null && baseUrlOverride!.trim().isNotEmpty)
      'baseUrlOverride': baseUrlOverride!.trim(),
    'tierSlot': tierSlot.name,
    'enabled': enabled,
    'priority': priority,
    if (customModelIds.isNotEmpty) 'customModelIds': customModelIds,
    'createdAt': createdAt,
  };

  factory ApiKeyAccount.fromJson(Map<String, dynamic> json) {
    final rawSlot = json['tierSlot'] as String?;
    final tierSlot = KeyTierSlot.values.firstWhere(
      (s) => s.name == rawSlot,
      orElse: () => KeyTierSlot.general,
    );
    return ApiKeyAccount(
      id: json['id'] as String,
      providerId: json['providerId'] as String? ?? ProviderRegistry.googleId,
      label: json['label'] as String? ?? 'API Key',
      apiKey: json['apiKey'] as String? ?? '',
      baseUrlOverride: json['baseUrlOverride'] as String?,
      tierSlot: tierSlot,
      enabled: json['enabled'] as bool? ?? true,
      priority: (json['priority'] as num?)?.toInt() ?? 0,
      customModelIds: (json['customModelIds'] as List<dynamic>? ?? const [])
          .map((e) => e.toString().trim())
          .where((e) => e.isNotEmpty)
          .toList(growable: false),
      createdAt: (json['createdAt'] as num?)?.toInt() ?? 0,
    );
  }
}

/// Parsed line item produced when importing multiple API keys at once.
class BatchKeyCandidate {
  final String rawLine;
  final String providerId;
  final String label;
  final String apiKey;
  final String? baseUrlOverride;
  final KeyTierSlot tierSlot;
  final bool isDuplicate;
  final bool selected;

  const BatchKeyCandidate({
    required this.rawLine,
    required this.providerId,
    required this.label,
    required this.apiKey,
    this.baseUrlOverride,
    this.tierSlot = KeyTierSlot.general,
    this.isDuplicate = false,
    this.selected = true,
  });

  BatchKeyCandidate copyWith({
    String? providerId,
    String? label,
    String? apiKey,
    String? baseUrlOverride,
    KeyTierSlot? tierSlot,
    bool? isDuplicate,
    bool? selected,
  }) {
    return BatchKeyCandidate(
      rawLine: rawLine,
      providerId: providerId ?? this.providerId,
      label: label ?? this.label,
      apiKey: apiKey ?? this.apiKey,
      baseUrlOverride: baseUrlOverride ?? this.baseUrlOverride,
      tierSlot: tierSlot ?? this.tierSlot,
      isDuplicate: isDuplicate ?? this.isDuplicate,
      selected: selected ?? this.selected,
    );
  }
}
