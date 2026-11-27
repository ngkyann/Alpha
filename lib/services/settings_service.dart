import 'package:shared_preferences/shared_preferences.dart';

import '../core/constants.dart';
import 'keyboard_shortcuts_service.dart';

class SettingsService {
  final KeyboardShortcutsService _shortcutsService = KeyboardShortcutsService();

  Future<String?> getApiKey() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(PreferenceKeys.apiKey);
  }

  Future<void> saveApiKey(String key) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(PreferenceKeys.apiKey, key);
  }

  Future<String> getAiMode() async {
    final prefs = await SharedPreferences.getInstance();
    final mode = prefs.getString(PreferenceKeys.aiMode);
    return mode == AiConstants.manualMode || mode == AiConstants.offlineMode
        ? mode!
        : AiConstants.autoMode;
  }

  Future<void> saveAiMode(String mode) async {
    if (mode != AiConstants.autoMode &&
        mode != AiConstants.manualMode &&
        mode != AiConstants.offlineMode) {
      throw ArgumentError.value(mode, 'mode', 'AI mode không được hỗ trợ.');
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(PreferenceKeys.aiMode, mode);
  }

  Future<String?> getManualModel() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(PreferenceKeys.manualModel);
  }

  Future<void> saveManualModel(String model) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(PreferenceKeys.manualModel, model.trim());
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
}
