import 'package:shared_preferences/shared_preferences.dart';

import '../core/constants.dart';

class SettingsService {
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
}
