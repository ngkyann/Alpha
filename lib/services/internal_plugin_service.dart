import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../core/constants.dart';
import '../models/internal_plugin.dart';
import '../widgets/alpha_icons.dart';

/// Registry and persistent state store for Alpha's internal plugins (`v1.2.0`).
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
      descriptionVi:
          'Bộ quy tắc nội bộ kích hoạt qua thẻ [tag], cập nhật từ kho ATL và gợi ý trong Dev Mode.',
      descriptionEn:
          'Internal tag-triggered rulebook synced from ATL with Dev Mode autocomplete.',
      defaultEnabled: true,
      supportsToggle: true,
      configurable: true,
    ),
    InternalPluginDefinition(
      id: webSearchId,
      category: PluginCategory.tools,
      icon: AlphaIcons.webSearch,
      titleVi: 'Tìm kiếm web',
      titleEn: 'Web Search Tool',
      descriptionVi:
          'Cho phép Alpha gọi công cụ tìm kiếm trực tuyến khi chế độ duyệt web được bật trong cuộc trò chuyện.',
      descriptionEn:
          'Lets Alpha run live web lookups when web search mode is enabled in chat.',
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
      descriptionVi:
          'Tự đề xuất tóm tắt hội thoại dài để tiết kiệm token và giữ trọng tâm ngữ cảnh.',
      descriptionEn:
          'Suggests summarizing long conversations to save tokens and keep focus.',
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
      descriptionVi:
          'Mở máy chủ OpenAI-compatible cục bộ để công cụ ngoài gọi vào Alpha.',
      descriptionEn:
          'Run a local OpenAI-compatible gateway so external tools can call Alpha.',
      defaultEnabled: true,
      supportsToggle: false,
      configurable: true,
    ),
    InternalPluginDefinition(
      id: wakeWordId,
      category: PluginCategory.system,
      icon: AlphaIcons.voice,
      titleVi: 'Gọi trợ lý bằng giọng nói',
      titleEn: 'Wake Word Assistant',
      descriptionVi:
          'Bật/tắt khẩu lệnh đánh thức và mở nhanh cấu hình bong bóng chat.',
      descriptionEn:
          'Toggle wake-phrase activation and jump straight to bubble settings.',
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
