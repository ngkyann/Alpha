import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/constants.dart';

class SettingsService {
  static const _shortcutsKey = 'keyboard_shortcuts_v1';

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
    return prefs.getString(PreferenceKeys.aiMode) ?? AiConstants.autoMode;
  }

  Future<void> saveAiMode(String mode) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(PreferenceKeys.aiMode, mode);
  }

  Future<String?> getManualModel() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(PreferenceKeys.manualModel);
  }

  Future<void> saveManualModel(String model) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(PreferenceKeys.manualModel, model);
  }

  Future<Map<String, String>> getKeyboardShortcuts() async {
    final prefs = await SharedPreferences.getInstance();
    final defaults = <String, String>{
      'find': 'Ctrl + F',
      'search': 'Ctrl + K',
      'new': 'Ctrl + N',
      'sidebar': 'Esc',
      'keymap': r'Ctrl + \',
      'stop': 'Ctrl + Enter',
    };
    final raw = prefs.getString(_shortcutsKey);
    if (raw == null) return defaults;
    try {
      final stored = jsonDecode(raw) as Map<String, dynamic>;
      for (final entry in stored.entries) {
        if (defaults.containsKey(entry.key) && entry.value is String) {
          defaults[entry.key] = entry.value as String;
        }
      }
    } catch (_) {}
    return defaults;
  }

  Future<void> saveKeyboardShortcuts(Map<String, String> shortcuts) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_shortcutsKey, jsonEncode(shortcuts));
  }
}
