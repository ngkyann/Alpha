/// ===========================================
/// APP CONSTANTS
/// ===========================================
library;

import 'package:flutter/foundation.dart' show kIsWeb;

import '../models/ai_generation_config.dart';
import 'app_version.dart';

class AppConstants {
  AppConstants._();

  static const String appName = 'Alpha';
  static String get appVersion => AppVersion.version;
}

/// ===========================================
/// SHARED PREFERENCES KEYS
/// ===========================================

class PreferenceKeys {
  PreferenceKeys._();

  static const String apiKey = 'gemini_api_key';
  static const String apiKeyPool = 'alpha_api_key_pool_v1';
  static const String rotationStrategy = 'alpha_rotation_strategy_v1';
  static const String keyTierPreference = 'alpha_key_tier_preference_v1';
  static const String aiMode = 'ai_mode';
  static const String manualModel = 'manual_model';
  static const String manualProviderId = 'manual_provider_id';
  static const String manualKeyId = 'manual_key_id';
  static const String conciseSystemPrompt = 'alpha_concise_system_prompt_v1';
  static const String freeModelsOnlyFilter = 'alpha_free_models_only_v1';
  static const String autoRecallEnabled = 'alpha_auto_recall_enabled_v1';
  static const String autoBranchEnabled = 'alpha_auto_branch_enabled_v1';
  static const String customPromptShortcuts = 'alpha_custom_prompt_shortcuts_v1';
  static const String workMode = 'alpha_work_mode_v1';

  static const String customLocalModelPath = 'alpha_custom_local_model_path_v1';
  static const String customLocalModelName = 'alpha_custom_local_model_name_v1';

  static const String bubbleEnabled = 'alpha_bubble_enabled_v1';
  static const String bubbleAutoTuckSeconds = 'alpha_bubble_auto_tuck_sec_v1';
  static const String wakeWordEnabled = 'alpha_wake_word_enabled_v1';
  static const String wakeWordPhrase = 'alpha_wake_word_phrase_v1';
  static const String wakeWordAutoListenPrompt =
      'alpha_wake_word_auto_listen_v1';

  static const String appThemeMode = 'app_theme_mode';
  static const String appFontScale = 'alpha_font_scale_v1';
  static const String appIconPack = 'alpha_icon_pack_v1';
  static const String seasonalEffectsEnabled = 'alpha_seasonal_effects_v1';

  static const String atlVersion = 'atl_version';
  static const String atlRules = 'atl_rules';
  static const String atlAutoUpdateEnabled = 'alpha_atl_auto_update_v1';

  static const String appLanguage = 'app_language';
  static const String storageQuotaGb = 'alpha_storage_quota_gb_v1';
  static const String exportAskEveryTime = 'alpha_export_ask_every_time_v1';
  static const String exportCustomDir = 'alpha_export_custom_dir_v1';
  static const String internalPluginStates = 'alpha_internal_plugins_state_v1';
  static const String moduleLinks = 'alpha_module_links_v1';
  static const String typingSpeedCps = 'alpha_typing_speed_cps_v1';
  static const String topicRetitleCounts = 'alpha_topic_retitle_counts_v1';
  static const String personalProfileData = 'alpha_personal_profile_v1';
  static const String personalGreetingEnabled = 'alpha_personal_greeting_v1';
  static const String usePersonalProfileInChat =
      'alpha_use_profile_in_chat_v1';
}

/// ===========================================
/// STORAGE & ARCHIVE CONFIGURATION
/// ===========================================

class StorageConstants {
  StorageConstants._();

  static const String archiveExtension = '.alpha.zip';
  static const String archiveSchemaVersion = 'alpha_storage_archive_v1';
  static const int bytesPerGb = 1024 * 1024 * 1024;
  static const double warningThresholdRatio = 0.85;

  // Strict browser storage limits on Web.
  static const int minQuotaGbWeb = 1;
  static const int maxQuotaGbWeb = 5;
  static const int defaultQuotaGbWeb = 1;

  // Native desktop/mobile storage limits.
  static const int minQuotaGbNative = 5;
  static const int maxQuotaGbNative = 50;
  static const int defaultQuotaGbNative = 10;

  static int minQuotaGb({bool? isWebOverride}) {
    return (isWebOverride ?? kIsWeb) ? minQuotaGbWeb : minQuotaGbNative;
  }

  static int maxQuotaGb({bool? isWebOverride}) {
    return (isWebOverride ?? kIsWeb) ? maxQuotaGbWeb : maxQuotaGbNative;
  }

  static int defaultQuotaGb({bool? isWebOverride}) {
    return (isWebOverride ?? kIsWeb)
        ? defaultQuotaGbWeb
        : defaultQuotaGbNative;
  }

  static int clampQuotaGb(int gb, {bool? isWebOverride}) {
    final minGb = minQuotaGb(isWebOverride: isWebOverride);
    final maxGb = maxQuotaGb(isWebOverride: isWebOverride);
    if (gb < minGb) return minGb;
    if (gb > maxGb) return maxGb;
    return gb;
  }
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

  static const Duration manualFirstChunkTimeout = Duration(seconds: 30);

  /// Computes a dynamic first-chunk timeout based on model tier, local execution,
  /// reasoning mode, and web search grounding.
  static Duration resolveFirstChunkTimeout({
    required String modelId,
    String? providerId,
    bool isLocal = false,
    AiGenerationConfig? generationConfig,
  }) {
    final normalizedProvider = (providerId ?? '').trim().toLowerCase();
    if (isLocal ||
        normalizedProvider == 'local' ||
        normalizedProvider == 'ollama') {
      return const Duration(seconds: 120);
    }

    final lower = modelId.trim().toLowerCase();
    final isReasoningOrLarge = RegExp(
      r'(^|[-_/:.\s])(r1|o1|o3|o4|qwq|thinking|reasoner|reasoning|opus|pro|70b|72b|120b|235b|405b|671b)($|[-_/:.\s])',
    ).hasMatch(lower);
    final isFastTier = RegExp(
      r'(^|[-_/:.\s])(lite|flash|mini|haiku|nano|small|instant|turbo|8b|7b|3b)($|[-_/:.\s])',
    ).hasMatch(lower);

    var seconds = isReasoningOrLarge
        ? 75
        : isFastTier
        ? 15
        : 30;

    if (generationConfig?.reasoningMode == true && seconds < 90) {
      seconds = 90;
    }
    if (generationConfig?.webSearchMode == true) {
      seconds += 15;
    }
    return Duration(seconds: seconds);
  }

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

  static const String modelName = 'Alpha AI';
}

/// ===========================================
/// BUBBLE & WAKE WORD CONFIGURATION
/// ===========================================

class AssistantDefaults {
  AssistantDefaults._();

  static const bool bubbleEnabled = false;
  static const int bubbleAutoTuckSeconds = 5;
  static const bool wakeWordEnabled = false;
  static const String wakeWordPhrase = 'Hey Alpha';
  static const bool wakeWordAutoListenPrompt = false;
}

/// ===========================================
/// DATABASE CONFIGURATION
/// ===========================================

class DatabaseConstants {
  DatabaseConstants._();

  static const String databaseName = 'alpha.db';

  static const int databaseVersion = 9;

  static const String messagesTable = 'messages';
  static const String modelStatsTable = 'model_stats';
  static const String skillsTable = 'skills';
  static const String memoriesTable = 'memories';
  static const String memoryRelationsTable = 'memory_relations';
}
