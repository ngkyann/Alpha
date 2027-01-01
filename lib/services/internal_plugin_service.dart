import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../core/constants.dart';
import '../models/internal_plugin.dart';
import '../widgets/alpha_icons.dart';

/// Registry and persistent state store for Alpha's internal plugins (`v1.3.0`).
class InternalPluginService {
  static const String atlId = 'atl';
  static const String webSearchId = 'web_search';
  static const String contextCompressorId = 'context_compressor';
  static const String localApiGatewayId = 'local_api_gateway';
  static const String wakeWordId = 'wake_word';

  static const List<InternalPluginDefinition> registry = [
    InternalPluginDefinition(
      id: atlId,
      category: PluginCategory.rules,
      icon: AlphaIcons.rule,
      titleVi: 'ATL',
      titleEn: 'ATL',
      descriptionVi: 'Quy tắc kích hoạt qua [tag].',
      descriptionEn: 'Tag-triggered rules ([tag]).',
      defaultEnabled: true,
      supportsToggle: true,
      configurable: true,
    ),
    InternalPluginDefinition(
      id: webSearchId,
      category: PluginCategory.tools,
      icon: AlphaIcons.webSearch,
      titleVi: 'Tìm kiếm web',
      titleEn: 'Web Search',
      descriptionVi: 'Tìm kiếm web trực tuyến khi bật.',
      descriptionEn: 'Live web search when enabled.',
      defaultEnabled: true,
      supportsToggle: true,
      configurable: false,
    ),
    InternalPluginDefinition(
      id: contextCompressorId,
      category: PluginCategory.context,
      icon: AlphaIcons.compress,
      titleVi: 'Nén ngữ cảnh',
      titleEn: 'Context Compressor',
      descriptionVi: 'Tóm tắt hội thoại dài, tiết kiệm token.',
      descriptionEn: 'Summarize long chats to save tokens.',
      defaultEnabled: true,
      supportsToggle: true,
      configurable: false,
    ),
    InternalPluginDefinition(
      id: localApiGatewayId,
      category: PluginCategory.system,
      icon: AlphaIcons.api,
      titleVi: 'Cổng API cục bộ',
      titleEn: 'Local API Gateway',
      descriptionVi: 'Máy chủ OpenAI-compatible cục bộ.',
      descriptionEn: 'Local OpenAI-compatible server.',
      defaultEnabled: true,
      supportsToggle: false,
      configurable: true,
    ),
    InternalPluginDefinition(
      id: wakeWordId,
      category: PluginCategory.system,
      icon: AlphaIcons.voice,
      titleVi: 'Khẩu lệnh & bong bóng',
      titleEn: 'Voice & Bubble',
      descriptionVi: 'Khẩu lệnh đánh thức và bong bóng chat.',
      descriptionEn: 'Wake phrase and floating bubble.',
      defaultEnabled: false,
      supportsToggle: true,
      configurable: true,
    ),
  ];

  static InternalPluginDefinition? findById(String id) {
    for (final item in registry) {
      if (item.id == id) return item;
    }
    return null;
  }

  Future<Map<String, bool>> loadEnabledStates() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(PreferenceKeys.internalPluginStates);
    final stored = <String, dynamic>{};
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map) {
          stored.addAll(Map<String, dynamic>.from(decoded));
        }
      } catch (_) {}
    }

    return {
      for (final def in registry)
        def.id: stored[def.id] is bool ? stored[def.id] as bool : def.defaultEnabled,
    };
  }

  Future<bool> isEnabled(String pluginId) async {
    final def = findById(pluginId);
    if (def == null) {
      throw ArgumentError.value(pluginId, 'pluginId', 'Unknown internal plugin.');
    }
    final states = await loadEnabledStates();
    return states[pluginId] ?? def.defaultEnabled;
  }

  Future<void> setEnabled(String pluginId, bool enabled) async {
    final def = findById(pluginId);
    if (def == null) {
      throw ArgumentError.value(pluginId, 'pluginId', 'Unknown internal plugin.');
    }
    final states = await loadEnabledStates();
    states[pluginId] = enabled;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      PreferenceKeys.internalPluginStates,
      jsonEncode(states),
    );
  }

  Future<void> resetAll() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(PreferenceKeys.internalPluginStates);
  }
}
