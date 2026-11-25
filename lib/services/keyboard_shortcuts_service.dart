import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
}

class KeyboardShortcutsService {
  static const _storageKey = 'keyboard_shortcuts_v1';

  static const definitions = <ShortcutDefinition>[
    ShortcutDefinition('find', 'Find – Thêm tệp', 'Ctrl + F'),
    ShortcutDefinition('search', 'Search – Tìm tin nhắn', 'Ctrl + K'),
    ShortcutDefinition('new', 'New – Cuộc trò chuyện mới', 'Ctrl + N'),
    ShortcutDefinition('delete', 'Delete – Xóa cuộc trò chuyện', 'Ctrl + D'),
    ShortcutDefinition('sidebar', 'Sidebar – Đóng/mở thanh bên', 'Esc'),
    ShortcutDefinition('keymap', 'Keymap – Danh sách phím tắt', 'Ctrl + \\'),
    ShortcutDefinition(
      'stop',
      'Stop generation',
      'Ctrl + Enter',
      editable: false,
    ),
  ];

  Future<Map<String, String>> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_storageKey);

    final result = {
      for (final definition in definitions)
        definition.id: definition.defaultKey,
    };

    if (raw == null) return result;

    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;

      for (final entry in decoded.entries) {
        if (!result.containsKey(entry.key) || entry.value is! String) {
          continue;
        }

        var value = entry.value as String;

        // Sửa cấu hình cũ lưu nhầm hai dấu backslash.
        if (entry.key == 'keymap' && value == 'Ctrl + \\\\') {
          value = 'Ctrl + \\';
        }

        result[entry.key] = value;
      }

      // Lưu lại cấu hình đã chuẩn hóa.
      await save(result);
    } catch (error) {
      // Nếu dữ liệu lưu bị lỗi, sử dụng cấu hình mặc định.
    }

    return result;
  }

  Future<void> save(Map<String, String> shortcuts) async {
    final prefs = await SharedPreferences.getInstance();

    await prefs.setString(_storageKey, jsonEncode(shortcuts));
  }

  static String normalizeKey(LogicalKeyboardKey key) {
    final label = key.keyLabel;

    if (key == LogicalKeyboardKey.backslash) {
      return '\\';
    }

    if (key == LogicalKeyboardKey.escape) {
      return 'Esc';
    }

    if (key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter) {
      return 'Enter';
    }

    if (label.isEmpty) {
      return key.debugName ?? 'Unknown';
    }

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

    if (parts.isEmpty || parts.length > 2) {
      return false;
    }

    if (parts.length == 1) {
      return parts.first == 'Esc';
    }

    const modifiers = {'Ctrl', 'Shift', 'Alt'};

    return modifiers.contains(parts.first) &&
        parts.last.isNotEmpty &&
        !modifiers.contains(parts.last) &&
        parts.last != 'Enter' &&
        parts.last != 'Esc';
  }
}
