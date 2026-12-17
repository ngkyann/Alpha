import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../l10n/app_localizations.dart';

class ShortcutDefinition {
  final String id;
  final String label;
  final String defaultKey;
  final bool editable;

  const ShortcutDefinition(
    this.id,
    this.label,
    this.defaultKey, {
    this.editable = true,
  });

  String localizedLabel(AppLocalizations l10n) => switch (id) {
    'file' => l10n.shortcutFile,
    'search' => l10n.shortcutSearch,
    'new' => l10n.shortcutNew,
    'delete' => l10n.shortcutDelete,
    'sidebar' => l10n.shortcutSidebar,
    'keymap' => l10n.shortcutKeymap,
    'stop' => l10n.shortcutStop,
    'branch' => l10n.shortcutBranch,
    'compress' => l10n.shortcutCompress,
    'export' => l10n.shortcutExport,
    'stats' => l10n.shortcutStats,
    'skills' => l10n.shortcutSkills,
    _ => label,
  };
}

class KeyboardShortcutsService {
  static const _storageKey = 'keyboard_shortcuts_v1';

  static const definitions = <ShortcutDefinition>[
    ShortcutDefinition('file', 'File – Attach file', 'Ctrl + F'),
    ShortcutDefinition('search', 'Search – Search messages', 'Ctrl + K'),
    ShortcutDefinition('new', 'New – New conversation', 'Ctrl + N'),
    ShortcutDefinition('delete', 'Delete – Delete conversation', 'Ctrl + D'),
    ShortcutDefinition('branch', 'Branch – Branch conversation', 'Ctrl + B'),
    ShortcutDefinition('compress', 'Compress – Compress context', 'Ctrl + M'),
    ShortcutDefinition('export', 'Export – Export JSON', 'Ctrl + E'),
    ShortcutDefinition('stats', 'Stats – Model Analytics & P/P', 'Ctrl + T'),
    ShortcutDefinition('skills', 'Skills – Skills & Memory', 'Ctrl + L'),
    ShortcutDefinition('sidebar', 'Sidebar – Toggle sidebar', 'Esc'),
    ShortcutDefinition('keymap', 'Keymap – Shortcut list', r'Ctrl + \'),
    ShortcutDefinition(
      'stop',
      'Stop generation',
      'Ctrl + Enter',
      editable: false,
    ),
  ];

  Map<String, String> _defaults() => {
    for (final definition in definitions) definition.id: definition.defaultKey,
  };

  Future<Map<String, String>> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_storageKey);
    final defaults = _defaults();
    if (raw == null || raw.isEmpty) return defaults;

    final decoded = _tryDecode(raw);
    if (decoded == null) {
      await save(defaults);
      return defaults;
    }

    final result = _defaults();
    final used = <String>{};
    var changed = false;

    for (final definition in definitions) {
      if (!definition.editable) continue;
      final candidate = decoded[definition.id];
      var value = candidate is String
          ? candidate.trim()
          : definition.defaultKey;

      // Repair the old preference that stored two literal backslashes.
      if (definition.id == 'keymap' && value == r'Ctrl + \\') {
        value = r'Ctrl + \';
        changed = true;
      }

      final isInvalid = !isValidCombination(value) ||
          used.contains(value.toLowerCase());
      if (isInvalid) {
        value = definition.defaultKey;
        changed = true;
      }

      // Default combinations are unique; a duplicate here means saved data
      // is inconsistent, so use the first valid assignment and flag cleanup.
      if (used.contains(value.toLowerCase())) {
        changed = true;
        continue;
      }

      result[definition.id] = value;
      used.add(value.toLowerCase());
      if (candidate != value) changed = true;
    }

    // The stop shortcut is fixed and must not be overridden by old settings.
    if (decoded['stop'] != definitions.last.defaultKey) changed = true;

    final normalized = jsonEncode(result);
    if (changed || normalized != raw) {
      await prefs.setString(_storageKey, normalized);
    }
    return result;
  }

  Map<String, dynamic>? _tryDecode(String raw) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) return decoded;
    } catch (_) {
      return null;
    }
    return null;
  }

  Future<void> save(Map<String, String> shortcuts) async {
    final normalized = _defaults();
    final used = <String>{};

    for (final definition in definitions) {
      if (!definition.editable) continue;
      var value = shortcuts[definition.id]?.trim() ?? definition.defaultKey;
      if (!isValidCombination(value) || used.contains(value.toLowerCase())) {
        value = definition.defaultKey;
      }
      if (used.contains(value.toLowerCase())) continue;
      normalized[definition.id] = value;
      used.add(value.toLowerCase());
    }

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_storageKey, jsonEncode(normalized));
  }

  static String normalizeKey(LogicalKeyboardKey key) {
    final label = key.keyLabel;
    if (key == LogicalKeyboardKey.backslash) return '\\';
    if (key == LogicalKeyboardKey.escape) return 'Esc';
    if (key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter) {
      return 'Enter';
    }
    if (label.isEmpty) return key.debugName ?? 'Unknown';
    return label.length == 1 ? label.toUpperCase() : label;
  }

  static String formatCombination({
    required String key,
    bool control = false,
    bool shift = false,
    bool alt = false,
  }) {
    final parts = <String>[];
    if (control) parts.add('Ctrl');
    if (shift) parts.add('Shift');
    if (alt) parts.add('Alt');
    parts.add(key);
    return parts.join(' + ');
  }

  static bool isValidCombination(String value) {
    final parts = value.split(' + ');
    if (parts.isEmpty || parts.any((part) => part.isEmpty)) return false;
    if (parts.length == 1) return parts.single == 'Esc';
    if (parts.length > 4) return false;

    const modifiers = {'Ctrl', 'Shift', 'Alt'};
    final prefix = parts.take(parts.length - 1).toList();
    final key = parts.last;

    if (prefix.isEmpty || prefix.any((part) => !modifiers.contains(part))) {
      return false;
    }
    if (prefix.toSet().length != prefix.length) return false;
    if (key.isEmpty ||
        modifiers.contains(key) ||
        key == 'Enter' ||
        key == 'Esc') {
      return false;
    }
    return true;
  }
}
