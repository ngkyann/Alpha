import 'package:flutter/foundation.dart';

import '../services/typing_smoother.dart';

/// Work mode separating everyday instant chatting from advanced developer controls.
enum WorkMode { chat, dev }

/// Quick presets available in AI Controls (`Cân bằng`, `Chính xác`, `Sáng tạo`).
enum AiGenerationPreset { balanced, precise, creative, custom }

/// Immutable per-request generation parameters shared across AI providers.
@immutable
class AiGenerationConfig {
  final AiGenerationPreset preset;
  final double? temperature;
  final double? topP;
  final int? topK;
  final int? maxOutputTokens;
  final int? contextLimit;
  final bool reasoningMode;
  final bool webSearchMode;
  final int typingSpeedCps;

  const AiGenerationConfig({
    this.preset = AiGenerationPreset.balanced,
    this.temperature,
    this.topP,
    this.topK,
    this.maxOutputTokens,
    this.contextLimit,
    this.reasoningMode = false,
    this.webSearchMode = false,
    this.typingSpeedCps = TypingSmoother.defaultSpeedCps,
  });

  /// Default balanced configuration (defers sampling defaults to each provider).
  static const AiGenerationConfig balanced = AiGenerationConfig(
    preset: AiGenerationPreset.balanced,
  );

  /// High-precision preset (`T = 0.1`, tighter `topP`).
  static const AiGenerationConfig precise = AiGenerationConfig(
    preset: AiGenerationPreset.precise,
    temperature: 0.1,
    topP: 0.85,
  );

  /// Creative exploration preset (`T = 0.9`, wider `topP`).
  static const AiGenerationConfig creative = AiGenerationConfig(
    preset: AiGenerationPreset.creative,
    temperature: 0.9,
    topP: 0.95,
  );

  static AiGenerationConfig fromPreset(
    AiGenerationPreset preset, {
    bool reasoningMode = false,
    bool webSearchMode = false,
    int? contextLimit,
    int? maxOutputTokens,
    int? typingSpeedCps,
  }) {
    final base = switch (preset) {
      AiGenerationPreset.balanced => balanced,
      AiGenerationPreset.precise => precise,
      AiGenerationPreset.creative => creative,
      AiGenerationPreset.custom => balanced.copyWith(
        preset: AiGenerationPreset.custom,
      ),
    };
    return base.copyWith(
      reasoningMode: reasoningMode,
      webSearchMode: webSearchMode,
      contextLimit: contextLimit,
      maxOutputTokens: maxOutputTokens,
      typingSpeedCps: typingSpeedCps,
    );
  }

  /// True when any sampling override or mode toggle differs from plain defaults.
  bool get hasOverrides =>
      temperature != null ||
      topP != null ||
      topK != null ||
      maxOutputTokens != null ||
      contextLimit != null ||
      reasoningMode ||
      webSearchMode;

  /// Returns a clamped copy keeping values within safe cross-provider bounds.
  AiGenerationConfig normalized() {
    return AiGenerationConfig(
      preset: preset,
      temperature: temperature != null && temperature!.isFinite
          ? temperature!.clamp(0.0, 2.0).toDouble()
          : null,
      topP: topP != null && topP!.isFinite
          ? topP!.clamp(0.0, 1.0).toDouble()
          : null,
      topK: topK?.clamp(1, 200),
      maxOutputTokens: maxOutputTokens?.clamp(64, 131072),
      contextLimit: contextLimit?.clamp(1024, 2000000),
      reasoningMode: reasoningMode,
      webSearchMode: webSearchMode,
      typingSpeedCps: TypingSmoother.clampSpeedCps(typingSpeedCps),
    );
  }

  AiGenerationConfig copyWith({
    AiGenerationPreset? preset,
    double? temperature,
    double? topP,
    int? topK,
    int? maxOutputTokens,
    int? contextLimit,
    bool? reasoningMode,
    bool? webSearchMode,
    int? typingSpeedCps,
    bool clearTemperature = false,
    bool clearTopP = false,
    bool clearTopK = false,
    bool clearMaxOutputTokens = false,
    bool clearContextLimit = false,
  }) {
    return AiGenerationConfig(
      preset: preset ?? this.preset,
      temperature: clearTemperature ? null : (temperature ?? this.temperature),
      topP: clearTopP ? null : (topP ?? this.topP),
      topK: clearTopK ? null : (topK ?? this.topK),
      maxOutputTokens: clearMaxOutputTokens
          ? null
          : (maxOutputTokens ?? this.maxOutputTokens),
      contextLimit: clearContextLimit
          ? null
          : (contextLimit ?? this.contextLimit),
      reasoningMode: reasoningMode ?? this.reasoningMode,
      webSearchMode: webSearchMode ?? this.webSearchMode,
      typingSpeedCps: typingSpeedCps ?? this.typingSpeedCps,
    );
  }

  Map<String, dynamic> toMap() => {
    'preset': preset.name,
    'temperature': temperature,
    'topP': topP,
    'topK': topK,
    'maxOutputTokens': maxOutputTokens,
    'contextLimit': contextLimit,
    'reasoningMode': reasoningMode,
    'webSearchMode': webSearchMode,
    'typingSpeedCps': typingSpeedCps,
  };

  factory AiGenerationConfig.fromMap(Map<String, dynamic> map) {
    final presetName = map['preset']?.toString();
    final preset = AiGenerationPreset.values.firstWhere(
      (p) => p.name == presetName,
      orElse: () => AiGenerationPreset.balanced,
    );
    return AiGenerationConfig(
      preset: preset,
      temperature: (map['temperature'] as num?)?.toDouble(),
      topP: (map['topP'] as num?)?.toDouble(),
      topK: (map['topK'] as num?)?.toInt(),
      maxOutputTokens: (map['maxOutputTokens'] as num?)?.toInt(),
      contextLimit: (map['contextLimit'] as num?)?.toInt(),
      reasoningMode: map['reasoningMode'] == true,
      webSearchMode: map['webSearchMode'] == true,
      typingSpeedCps:
          (map['typingSpeedCps'] as num?)?.toInt() ??
          TypingSmoother.defaultSpeedCps,
    ).normalized();
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is AiGenerationConfig &&
        other.preset == preset &&
        other.temperature == temperature &&
        other.topP == topP &&
        other.topK == topK &&
        other.maxOutputTokens == maxOutputTokens &&
        other.contextLimit == contextLimit &&
        other.reasoningMode == reasoningMode &&
        other.webSearchMode == webSearchMode &&
        other.typingSpeedCps == typingSpeedCps;
  }

  @override
  int get hashCode => Object.hash(
    preset,
    temperature,
    topP,
    topK,
    maxOutputTokens,
    contextLimit,
    reasoningMode,
    webSearchMode,
    typingSpeedCps,
  );
}
