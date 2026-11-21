import 'package:shared_preferences/shared_preferences.dart';

class SettingsService {
  static const _keyApiKey = 'gemini_api_key';
  static const _keyAiMode = 'ai_mode';
  static const _keyManualModel = 'manual_model';

  Future<String?> getApiKey() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keyApiKey);
  }

  Future<void> saveApiKey(String key) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyApiKey, key);
  }

  Future<String> getAiMode() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keyAiMode) ?? 'auto';
  }

  Future<void> saveAiMode(String mode) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyAiMode, mode);
  }

  Future<String?> getManualModel() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keyManualModel);
  }

  Future<void> saveManualModel(String model) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyManualModel, model);
  }
}
