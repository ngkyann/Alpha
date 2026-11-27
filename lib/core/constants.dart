/// ===========================================
/// APP CONSTANTS
/// ===========================================
library;

class AppConstants {
  AppConstants._();

  static const String appName = 'Alpha';
  static const String appVersion = '0.1.1';
}

/// ===========================================
/// SHARED PREFERENCES KEYS
/// ===========================================

class PreferenceKeys {
  PreferenceKeys._();

  static const String apiKey = 'gemini_api_key';
  static const String aiMode = 'ai_mode';
  static const String manualModel = 'manual_model';

  static const String appThemeMode = 'app_theme_mode';

  static const String atlVersion = 'atl_version';
  static const String atlRules = 'atl_rules';

  static const String appLanguage = 'app_language';
}

/// ===========================================
/// ATL CONFIGURATION
/// ===========================================

class AtlConstants {
  AtlConstants._();

  static const String versionUrl =
      'https://raw.githubusercontent.com/ngkyann/ATL/main/Version';

  static const String rulesUrl =
      'https://raw.githubusercontent.com/ngkyann/ATL/main/Defines/RULES.md';

  static const Duration requestTimeout = Duration(seconds: 15);
}

/// ===========================================
/// AI CONFIGURATION
/// ===========================================

class AiConstants {
  AiConstants._();

  static const Duration manualFirstChunkTimeout = Duration(seconds: 10);

  static const Duration idleTimeout = Duration(minutes: 1);

  static const String defaultGeminiModel = 'gemini-3.5-flash-lite';

  static const String autoMode = 'auto';
  static const String manualMode = 'manual';
  static const String offlineMode = 'offline';

  static const String modelsApiUrl =
      'https://generativelanguage.googleapis.com/v1beta/models';
  static const String modelCachePrefix = 'discovered_models_cache_v2_';
  static const Duration modelCacheDuration = Duration(hours: 24);
  static const Duration modelListRequestTimeout = Duration(seconds: 20);
  static const Duration modelTestRequestTimeout = Duration(seconds: 15);
  static const int modelTestBatchSize = 3;
  static const int modelTestMaxOutputTokens = 2;

  static const List<String> freeModels = [
    'gemini-3.5-flash-lite',
    'gemini-3.1-flash-lite',
    'gemini-2.5-flash-lite',
    'gemini-3-flash',
    'gemini-3.6-flash',
    'gemini-3.7-flash',
    'gemini-3.8-flash',
    'gemini-4-hydrogen',
  ];
}

/// ===========================================
/// LOCAL AI CONFIGURATION
/// ===========================================

class LocalAiConstants {
  LocalAiConstants._();

  static const String modelAssetPath = 'assets/models/Monitor.gguf';

  static const String modelFileName = 'Monitor.gguf';

  static const String modelName = 'Qwen3-0.6B';
}

/// ===========================================
/// DATABASE CONFIGURATION
/// ===========================================

class DatabaseConstants {
  DatabaseConstants._();

  static const String databaseName = 'alpha.db';

  static const int databaseVersion = 5;

  static const String messagesTable = 'messages';
}
