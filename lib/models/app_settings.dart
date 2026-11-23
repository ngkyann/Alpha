enum AppThemeMode { light, dark, gray }

enum AppAiMode { auto, manual }

class AppSettings {
  final String? apiKey;
  final AppAiMode aiMode;
  final String? manualModel;
  final AppThemeMode themeMode;

  const AppSettings({
    this.apiKey,
    this.aiMode = AppAiMode.auto,
    this.manualModel,
    this.themeMode = AppThemeMode.dark,
  });

  /// Kiểm tra API key đã được cấu hình chưa.
  bool get hasApiKey => apiKey != null && apiKey!.trim().isNotEmpty;

  /// Kiểm tra đang sử dụng Manual mode.
  bool get isManualMode => aiMode == AppAiMode.manual;

  /// Kiểm tra đang sử dụng Auto mode.
  bool get isAutoMode => aiMode == AppAiMode.auto;

  /// Tạo bản sao với các thiết lập được cập nhật.
  AppSettings copyWith({
    String? apiKey,
    bool clearApiKey = false,
    AppAiMode? aiMode,
    String? manualModel,
    bool clearManualModel = false,
    AppThemeMode? themeMode,
  }) {
    return AppSettings(
      apiKey: clearApiKey ? null : apiKey ?? this.apiKey,
      aiMode: aiMode ?? this.aiMode,
      manualModel: clearManualModel ? null : manualModel ?? this.manualModel,
      themeMode: themeMode ?? this.themeMode,
    );
  }

  /// Chuyển cấu hình thành Map.
  Map<String, dynamic> toMap() {
    return {
      'apiKey': apiKey,
      'aiMode': aiMode.name,
      'manualModel': manualModel,
      'themeMode': themeMode.name,
    };
  }

  /// Khôi phục cấu hình từ Map.
  factory AppSettings.fromMap(Map<String, dynamic> map) {
    return AppSettings(
      apiKey: map['apiKey'] as String?,
      aiMode: AppAiMode.values.firstWhere(
        (value) => value.name == map['aiMode'],
        orElse: () => AppAiMode.auto,
      ),
      manualModel: map['manualModel'] as String?,
      themeMode: AppThemeMode.values.firstWhere(
        (value) => value.name == map['themeMode'],
        orElse: () => AppThemeMode.dark,
      ),
    );
  }
}
