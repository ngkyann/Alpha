import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../core/constants.dart';

/// User-defined prompt shortcut / quick macro working identically on Mobile & Desktop.
class PromptShortcut {
  final String id;
  final String trigger;
  final String title;
  final String template;
  final bool pinnedToBar;
  final bool enabled;
  final String? hotkey;
  final bool isBuiltIn;

  const PromptShortcut({
    required this.id,
    required this.trigger,
    required this.title,
    required this.template,
    this.pinnedToBar = true,
    this.enabled = true,
    this.hotkey,
    this.isBuiltIn = false,
  });

  String apply(String userInput) {
    final clean = userInput.trim();
    if (template.contains('{{input}}')) {
      return template.replaceAll('{{input}}', clean).trim();
    }
    if (clean.isEmpty) return template.trim();
    return '${template.trim()}\n\n$clean';
  }

  PromptShortcut copyWith({
    String? trigger,
    String? title,
    String? template,
    bool? pinnedToBar,
    bool? enabled,
    String? hotkey,
    bool clearHotkey = false,
  }) {
    return PromptShortcut(
      id: id,
      trigger: trigger ?? this.trigger,
      title: title ?? this.title,
      template: template ?? this.template,
      pinnedToBar: pinnedToBar ?? this.pinnedToBar,
      enabled: enabled ?? this.enabled,
      hotkey: clearHotkey ? null : (hotkey ?? this.hotkey),
      isBuiltIn: isBuiltIn,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'trigger': trigger,
    'title': title,
    'template': template,
    'pinnedToBar': pinnedToBar,
    'enabled': enabled,
    if (hotkey != null && hotkey!.isNotEmpty) 'hotkey': hotkey,
    'isBuiltIn': isBuiltIn,
  };

  factory PromptShortcut.fromJson(Map<String, dynamic> json) {
    return PromptShortcut(
      id: json['id'] as String? ?? const Uuid().v4(),
      trigger: json['trigger'] as String? ?? '/custom',
      title: json['title'] as String? ?? 'Shortcut',
      template: json['template'] as String? ?? '',
      pinnedToBar: json['pinnedToBar'] as bool? ?? true,
      enabled: json['enabled'] as bool? ?? true,
      hotkey: json['hotkey'] as String?,
      isBuiltIn: json['isBuiltIn'] as bool? ?? false,
    );
  }
}

/// Manages customizable slash/tap prompt shortcuts across all platforms.
class CustomShortcutsService {
  static const Uuid _uuid = Uuid();

  static const List<PromptShortcut> defaultShortcuts = [
    PromptShortcut(
      id: 'builtin_summary',
      trigger: '/summarize',
      title: 'Summarize',
      template:
          'Summarize the key points clearly and concisely:\n{{input}}',
      pinnedToBar: true,
      enabled: true,
      isBuiltIn: true,
    ),
    PromptShortcut(
      id: 'builtin_plan',
      trigger: '/plan',
      title: 'Plan',
      template:
          'Create a clear step-by-step plan (Goal -> Steps -> Notes -> Verification) for:\n{{input}}',
      pinnedToBar: true,
      enabled: true,
      isBuiltIn: true,
    ),
    PromptShortcut(
      id: 'builtin_memory',
      trigger: '/memory',
      title: 'Memory',
      template:
          'Remember this personal preference or fact for future conversations:\n{{input}}',
      pinnedToBar: true,
      enabled: true,
      isBuiltIn: true,
    ),
    PromptShortcut(
      id: 'builtin_explain',
      trigger: '/explain',
      title: 'Explain',
      template:
          'Explain clearly and simply with a practical example:\n{{input}}',
      pinnedToBar: true,
      enabled: true,
      isBuiltIn: true,
    ),
  ];

  /// Returns localized label for built-in shortcuts while preserving user titles.
  static String displayTitle(PromptShortcut shortcut, {required bool isVi}) {
    if (!shortcut.isBuiltIn) return shortcut.title;
    return switch (shortcut.id) {
      'builtin_summary' => isVi ? 'Tóm tắt' : 'Summarize',
      'builtin_plan' => isVi ? 'Lập kế hoạch' : 'Plan',
      'builtin_memory' => isVi ? 'Lưu trí nhớ' : 'Memory',
      'builtin_explain' => isVi ? 'Giải thích' : 'Explain',
      _ => shortcut.title,
    };
  }

  /// Returns localized prompt template preview/content for built-in shortcuts.
  static String displayTemplate(PromptShortcut shortcut, {required bool isVi}) {
    if (!shortcut.isBuiltIn || !isVi) return shortcut.template;
    return switch (shortcut.id) {
      'builtin_summary' =>
        'Tóm tắt rõ ràng và ngắn gọn các ý chính sau:\n{{input}}',
      'builtin_plan' =>
        'Lập kế hoạch từng bước rõ ràng (Mục tiêu -> Các bước -> Lưu ý -> Kiểm tra) cho:\n{{input}}',
      'builtin_memory' =>
        'Ghi nhớ sở thích hoặc thông tin cá nhân sau để cá nhân hóa các cuộc trò chuyện sau:\n{{input}}',
      'builtin_explain' =>
        'Giải thích ngắn gọn, dễ hiểu kèm ví dụ thực tế cho:\n{{input}}',
      _ => shortcut.template,
    };
  }

  /// Expands shortcut template cleanly using localized wording for built-in triggers.
  static String applyLocalized(
    PromptShortcut shortcut,
    String userInput, {
    required bool isVi,
  }) {
    final tpl = displayTemplate(shortcut, isVi: isVi);
    final clean = userInput.trim();
    if (tpl.contains('{{input}}')) {
      return tpl.replaceAll('{{input}}', clean).trim();
    }
    if (clean.isEmpty) return tpl.trim();
    return '${tpl.trim()}\n\n$clean';
  }

  Future<List<PromptShortcut>> loadShortcuts() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(PreferenceKeys.customPromptShortcuts);
    if (raw == null || raw.trim().isEmpty) {
      return List<PromptShortcut>.from(defaultShortcuts);
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return List<PromptShortcut>.from(defaultShortcuts);
      final parsed = decoded
          .whereType<Map>()
          .map((e) => PromptShortcut.fromJson(Map<String, dynamic>.from(e)))
          .toList(growable: true);

      // Migrate legacy built-in triggers (/tomtat, /dich, /fix, /spec, /translate)
      // to the v1.2.1 general-purpose defaults (/summarize, /plan, /memory, /explain).
      var migrated = false;
      final legacyRemovedIds = {'builtin_fix', 'builtin_spec', 'builtin_translate'};
      final beforeLen = parsed.length;
      parsed.removeWhere((item) => item.isBuiltIn && legacyRemovedIds.contains(item.id));
      if (parsed.length != beforeLen) migrated = true;
      for (var i = 0; i < parsed.length; i++) {
        final item = parsed[i];
        if (!item.isBuiltIn) continue;
        final defMatch = defaultShortcuts
            .where((d) => d.id == item.id)
            .toList();
        if (defMatch.isNotEmpty &&
            (item.trigger == '/tomtat' ||
                item.trigger == '/dich' ||
                item.template.contains('Dùng workflow spec-kit'))) {
          parsed[i] = defMatch.first.copyWith(
            pinnedToBar: item.pinnedToBar,
            enabled: item.enabled,
            hotkey: item.hotkey,
          );
          migrated = true;
        }
      }
      for (final def in defaultShortcuts) {
        if (!parsed.any((e) => e.id == def.id)) {
          parsed.add(def);
          migrated = true;
        }
      }
      if (migrated) {
        await saveShortcuts(parsed);
      }
      return List<PromptShortcut>.unmodifiable(parsed);
    } catch (_) {
      return List<PromptShortcut>.from(defaultShortcuts);
    }
  }

  Future<void> saveShortcuts(List<PromptShortcut> items) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      PreferenceKeys.customPromptShortcuts,
      jsonEncode(items.map((e) => e.toJson()).toList(growable: false)),
    );
  }

  Future<List<PromptShortcut>> upsertShortcut({
    String? id,
    required String trigger,
    required String title,
    required String template,
    bool pinnedToBar = true,
    bool enabled = true,
    String? hotkey,
  }) async {
    final current = List<PromptShortcut>.from(await loadShortcuts());
    var normalizedTrigger = trigger.trim().toLowerCase();
    if (!normalizedTrigger.startsWith('/')) {
      normalizedTrigger = '/$normalizedTrigger';
    }
    normalizedTrigger = normalizedTrigger.replaceAll(' ', '-');

    final entry = PromptShortcut(
      id: id ?? _uuid.v4(),
      trigger: normalizedTrigger,
      title: title.trim().isEmpty ? normalizedTrigger : title.trim(),
      template: template.trim(),
      pinnedToBar: pinnedToBar,
      enabled: enabled,
      hotkey: hotkey?.trim().isEmpty == true ? null : hotkey?.trim(),
      isBuiltIn: false,
    );

    final idx = current.indexWhere((e) => e.id == entry.id);
    if (idx >= 0) {
      current[idx] = entry;
    } else {
      current.insert(0, entry);
    }
    await saveShortcuts(current);
    return current;
  }

  Future<List<PromptShortcut>> deleteShortcut(String id) async {
    final current = await loadShortcuts();
    final next = current.where((e) => e.id != id).toList(growable: false);
    await saveShortcuts(next);
    return next;
  }

  /// Resolves a typed `/trigger ...` input using enabled shortcuts if matched.
  PromptShortcut? matchTypedInput(String input, List<PromptShortcut> shortcuts) {
    final trimmed = input.trim();
    if (!trimmed.startsWith('/')) return null;
    final firstSpace = trimmed.indexOf(RegExp(r'\s'));
    final command = (firstSpace < 0 ? trimmed : trimmed.substring(0, firstSpace))
        .toLowerCase();
    for (final s in shortcuts) {
      if (s.enabled && s.trigger.toLowerCase() == command) {
        return s;
      }
    }
    return null;
  }
}
