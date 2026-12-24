import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:shared_preferences/shared_preferences.dart';

import '../core/constants.dart';
import '../models/ai_generation_config.dart';
import 'keyboard_shortcuts_service.dart';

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
    await prefs.setString(PreferenceKeys.manualModel, model.trim());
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
    return value.clamp(1, 60);
  }

  Future<void> saveBubbleAutoTuckSeconds(int seconds) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(
      PreferenceKeys.bubbleAutoTuckSeconds,
      seconds.clamp(1, 60),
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
}
