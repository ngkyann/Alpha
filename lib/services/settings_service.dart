import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:shared_preferences/shared_preferences.dart';

import '../core/constants.dart';
import '../models/ai_generation_config.dart';
import 'floating_bubble_controller.dart';
import 'keyboard_shortcuts_service.dart';
import 'typing_smoother.dart';

class SettingsService {
  final KeyboardShortcutsService _shortcutsService = KeyboardShortcutsService();

  Future<String> getAiMode() async {
    final prefs = await SharedPreferences.getInstance();
    final mode = prefs.getString(PreferenceKeys.aiMode);
    if (mode == AiConstants.manualMode) return mode!;
    if (!kIsWeb && mode == AiConstants.offlineMode) return mode!;
    return AiConstants.autoMode;
  }

  Future<void> saveAiMode(String mode) async {
    if (mode != AiConstants.autoMode &&
        mode != AiConstants.manualMode &&
        mode != AiConstants.offlineMode) {
      throw ArgumentError.value(mode, 'mode', 'AI mode không được hỗ trợ.');
    }
    final effectiveMode =
        kIsWeb && mode == AiConstants.offlineMode ? AiConstants.autoMode : mode;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(PreferenceKeys.aiMode, effectiveMode);
  }

  Future<String?> getManualModel() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(PreferenceKeys.manualModel);
  }

  Future<void> saveManualModel(String model) async {
    final prefs = await SharedPreferences.getInstance();
    final trimmed = model.trim();
    if (trimmed.isEmpty) {
      await prefs.remove(PreferenceKeys.manualModel);
    } else {
      await prefs.setString(PreferenceKeys.manualModel, trimmed);
    }
  }

  Future<String?> getManualProviderId() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(PreferenceKeys.manualProviderId);
  }

  Future<void> saveManualProviderId(String? providerId) async {
    final prefs = await SharedPreferences.getInstance();
    final trimmed = providerId?.trim() ?? '';
    if (trimmed.isEmpty) {
      await prefs.remove(PreferenceKeys.manualProviderId);
    } else {
      await prefs.setString(PreferenceKeys.manualProviderId, trimmed);
    }
  }

  Future<String?> getManualKeyId() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(PreferenceKeys.manualKeyId);
  }

  Future<void> saveManualKeyId(String? keyId) async {
    final prefs = await SharedPreferences.getInstance();
    final trimmed = keyId?.trim() ?? '';
    if (trimmed.isEmpty) {
      await prefs.remove(PreferenceKeys.manualKeyId);
    } else {
      await prefs.setString(PreferenceKeys.manualKeyId, trimmed);
    }
  }

  Future<bool> getConciseSystemPrompt() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(PreferenceKeys.conciseSystemPrompt) ?? false;
  }

  Future<void> saveConciseSystemPrompt(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(PreferenceKeys.conciseSystemPrompt, enabled);
  }

  Future<bool> getFreeModelsOnlyFilter() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(PreferenceKeys.freeModelsOnlyFilter) ?? false;
  }

  Future<void> saveFreeModelsOnlyFilter(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(PreferenceKeys.freeModelsOnlyFilter, enabled);
  }

  Future<bool> getAutoRecallEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(PreferenceKeys.autoRecallEnabled) ?? true;
  }

  Future<void> saveAutoRecallEnabled(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(PreferenceKeys.autoRecallEnabled, enabled);
  }

  Future<bool> getAutoBranchEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(PreferenceKeys.autoBranchEnabled) ?? false;
  }

  Future<void> saveAutoBranchEnabled(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(PreferenceKeys.autoBranchEnabled, enabled);
  }

  Future<Map<String, String>> getKeyboardShortcuts() {
    return _shortcutsService.load();
  }

  Future<void> saveKeyboardShortcuts(Map<String, String> shortcuts) {
    return _shortcutsService.save(shortcuts);
  }

  Future<String?> getLocale() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(PreferenceKeys.appLanguage);
  }

  Future<void> saveLocale(String locale) async {
    final normalized = locale.toLowerCase();
    if (normalized != 'en' && normalized != 'vi') {
      throw ArgumentError.value(locale, 'locale', 'Ngôn ngữ không hỗ trợ.');
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(PreferenceKeys.appLanguage, normalized);
  }

  Future<WorkMode> getWorkMode() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(PreferenceKeys.workMode);
    return raw == WorkMode.dev.name ? WorkMode.dev : WorkMode.chat;
  }

  Future<void> saveWorkMode(WorkMode mode) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(PreferenceKeys.workMode, mode.name);
  }

  Future<String?> getCustomLocalModelPath() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(PreferenceKeys.customLocalModelPath)?.trim();
    return (raw == null || raw.isEmpty) ? null : raw;
  }

  Future<void> saveCustomLocalModelPath(String? path) async {
    final prefs = await SharedPreferences.getInstance();
    final trimmed = path?.trim() ?? '';
    if (trimmed.isEmpty) {
      await prefs.remove(PreferenceKeys.customLocalModelPath);
    } else {
      await prefs.setString(PreferenceKeys.customLocalModelPath, trimmed);
    }
  }

  Future<String?> getCustomLocalModelName() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(PreferenceKeys.customLocalModelName)?.trim();
    return (raw == null || raw.isEmpty) ? null : raw;
  }

  Future<void> saveCustomLocalModelName(String? name) async {
    final prefs = await SharedPreferences.getInstance();
    final trimmed = name?.trim() ?? '';
    if (trimmed.isEmpty) {
      await prefs.remove(PreferenceKeys.customLocalModelName);
    } else {
      await prefs.setString(PreferenceKeys.customLocalModelName, trimmed);
    }
  }

  Future<bool> getBubbleEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(PreferenceKeys.bubbleEnabled) ??
        AssistantDefaults.bubbleEnabled;
  }

  Future<void> saveBubbleEnabled(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(PreferenceKeys.bubbleEnabled, enabled);
  }

  Future<int> getBubbleAutoTuckSeconds() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getInt(PreferenceKeys.bubbleAutoTuckSeconds);
    final value = raw ?? AssistantDefaults.bubbleAutoTuckSeconds;
    return value.clamp(
      FloatingBubbleController.minAutoTuckSeconds,
      FloatingBubbleController.maxAutoTuckSeconds,
    );
  }

  Future<void> saveBubbleAutoTuckSeconds(int seconds) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(
      PreferenceKeys.bubbleAutoTuckSeconds,
      seconds.clamp(
        FloatingBubbleController.minAutoTuckSeconds,
        FloatingBubbleController.maxAutoTuckSeconds,
      ),
    );
  }

  Future<bool> getWakeWordEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(PreferenceKeys.wakeWordEnabled) ??
        AssistantDefaults.wakeWordEnabled;
  }

  Future<void> saveWakeWordEnabled(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(PreferenceKeys.wakeWordEnabled, enabled);
  }

  /// Validates an English-only wake phrase (ASCII letters/spaces, >= 2 words).
  static bool isValidWakeWordPhrase(String phrase) {
    final normalized = phrase.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (normalized.length < 4 || normalized.length > 48) return false;
    if (!RegExp(r'^[A-Za-z ]+$').hasMatch(normalized)) return false;
    final words = normalized.split(' ').where((w) => w.isNotEmpty).toList();
    return words.length >= 2;
  }

  Future<String> getWakeWordPhrase() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(PreferenceKeys.wakeWordPhrase)?.trim();
    if (raw != null && isValidWakeWordPhrase(raw)) {
      return raw.replaceAll(RegExp(r'\s+'), ' ');
    }
    return AssistantDefaults.wakeWordPhrase;
  }

  Future<void> saveWakeWordPhrase(String phrase) async {
    final normalized = phrase.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (!isValidWakeWordPhrase(normalized)) {
      throw ArgumentError.value(
        phrase,
        'phrase',
        'Wake phrase must contain at least 2 English words (ASCII letters only).',
      );
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(PreferenceKeys.wakeWordPhrase, normalized);
  }

  Future<bool> getWakeWordAutoListenPrompt() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(PreferenceKeys.wakeWordAutoListenPrompt) ??
        AssistantDefaults.wakeWordAutoListenPrompt;
  }

  Future<void> saveWakeWordAutoListenPrompt(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(PreferenceKeys.wakeWordAutoListenPrompt, enabled);
  }

  Future<bool> getAtlAutoUpdateEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(PreferenceKeys.atlAutoUpdateEnabled) ?? true;
  }

  Future<void> saveAtlAutoUpdateEnabled(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(PreferenceKeys.atlAutoUpdateEnabled, enabled);
  }

  /// Returns the configured storage quota in GB, clamped strictly to platform
  /// limits (Web: 1–5 GB default 1 GB; Native: 5–50 GB default 10 GB).
  Future<int> getStorageQuotaGb({bool? isWebOverride}) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getInt(PreferenceKeys.storageQuotaGb);
    if (raw == null) {
      return StorageConstants.defaultQuotaGb(isWebOverride: isWebOverride);
    }
    return StorageConstants.clampQuotaGb(raw, isWebOverride: isWebOverride);
  }

  Future<void> saveStorageQuotaGb(int gb, {bool? isWebOverride}) async {
    final clamped = StorageConstants.clampQuotaGb(
      gb,
      isWebOverride: isWebOverride,
    );
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(PreferenceKeys.storageQuotaGb, clamped);
  }

  /// Whether exporting `.alpha.zip` prompts for destination every time.
  /// Defaults to `false` (auto-save to Downloads or [getExportCustomDir]).
  Future<bool> getExportAskEveryTime() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(PreferenceKeys.exportAskEveryTime) ?? false;
  }

  Future<void> saveExportAskEveryTime(bool ask) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(PreferenceKeys.exportAskEveryTime, ask);
  }

  /// Optional custom export directory path (used when `askEveryTime == false`).
  Future<String?> getExportCustomDir() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(PreferenceKeys.exportCustomDir)?.trim();
    return (raw == null || raw.isEmpty) ? null : raw;
  }

  Future<void> saveExportCustomDir(String? path) async {
    final prefs = await SharedPreferences.getInstance();
    final trimmed = path?.trim() ?? '';
    if (trimmed.isEmpty) {
      await prefs.remove(PreferenceKeys.exportCustomDir);
    } else {
      await prefs.setString(PreferenceKeys.exportCustomDir, trimmed);
    }
  }

  /// Returns the persisted typewriter streaming speed in chars/sec,
  /// strictly clamped within `[TypingSmoother.minSpeedCps, TypingSmoother.maxSpeedCps]`.
  Future<int> getTypingSpeedCps() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getInt(PreferenceKeys.typingSpeedCps);
    if (raw == null) return TypingSmoother.defaultSpeedCps;
    return TypingSmoother.clampSpeedCps(raw);
  }

  Future<void> saveTypingSpeedCps(int cps) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(
      PreferenceKeys.typingSpeedCps,
      TypingSmoother.clampSpeedCps(cps),
    );
  }

  /// Dynamic real-time greeting toggle on the empty lobby screen (default on).
  Future<bool> getPersonalGreetingEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(PreferenceKeys.personalGreetingEnabled) ?? true;
  }

  Future<void> savePersonalGreetingEnabled(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(PreferenceKeys.personalGreetingEnabled, enabled);
  }

  /// Privacy-first opt-in controlling whether `Memory Summary` is allowed to
  /// influence chat responses (default **OFF**).
  Future<bool> getUsePersonalProfileInChat() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(PreferenceKeys.usePersonalProfileInChat) ?? false;
  }

  Future<void> saveUsePersonalProfileInChat(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(PreferenceKeys.usePersonalProfileInChat, enabled);
  }
}
