import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../core/constants.dart';
import '../models/module_link.dart';

/// Stores user-managed quick connector links (`Module → Link`) with strict
/// `http`/`https`-only URL validation.
class ModuleLinkService {
  static const Uuid _uuid = Uuid();
  static const int maxLinks = 200;
  static const int maxNameLength = 60;
  static const int maxNoteLength = 240;
  static const int maxUrlLength = 2048;

  static const List<ModuleLink> presets = [
    ModuleLink(
      id: 'preset-facebook',
      name: 'Facebook',
      url: 'https://www.facebook.com',
      category: 'social',
      iconName: 'hub',
      isPreset: true,
    ),
    ModuleLink(
      id: 'preset-gmail',
      name: 'Gmail',
      url: 'https://mail.google.com',
      category: 'work',
      iconName: 'link',
      isPreset: true,
    ),
    ModuleLink(
      id: 'preset-youtube',
      name: 'YouTube',
      url: 'https://www.youtube.com',
      category: 'media',
      iconName: 'play',
      isPreset: true,
    ),
    ModuleLink(
      id: 'preset-shopee',
      name: 'Shopee',
      url: 'https://shopee.vn',
      category: 'shopping',
      iconName: 'tag',
      isPreset: true,
    ),
    ModuleLink(
      id: 'preset-github',
      name: 'GitHub',
      url: 'https://github.com',
      category: 'dev',
      iconName: 'code',
      isPreset: true,
    ),
    ModuleLink(
      id: 'preset-drive',
      name: 'Google Drive',
      url: 'https://drive.google.com',
      category: 'work',
      iconName: 'storage',
      isPreset: true,
    ),
  ];

  /// Strictly accepts only `http://` or `https://` URLs with a valid host.
  ///
  /// Bare domains without any scheme prefix (e.g. `shopee.vn`) are promoted to
  /// `https://shopee.vn`. Any explicit non-HTTP(S) scheme (`javascript:`,
  /// `file:`, `data:`, `intent:`, `ftp:`, etc.) is rejected.
  static String normalizeAndValidateUrl(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) {
      throw const FormatException('URL cannot be empty.');
    }
    if (trimmed.length > maxUrlLength) {
      throw const FormatException('URL exceeds safe length limit (2048 chars).');
    }
    if (RegExp(r'[\s\x00-\x1F\x7F]').hasMatch(trimmed)) {
      throw const FormatException('URL must not contain spaces or control characters.');
    }

    final hasSchemePrefix = RegExp(r'^[A-Za-z][A-Za-z0-9+.-]*:').hasMatch(trimmed);
    final candidate = hasSchemePrefix ? trimmed : 'https://$trimmed';
    final uri = Uri.tryParse(candidate);
    if (uri == null || !uri.hasScheme) {
      throw const FormatException('Invalid URL format.');
    }
    final scheme = uri.scheme.toLowerCase();
    if (scheme != 'http' && scheme != 'https') {
      throw const FormatException('Only http:// and https:// links are allowed.');
    }
    if (uri.host.trim().isEmpty) {
      throw const FormatException('URL must include a valid host.');
    }
    return uri.toString();
  }

  /// Returns saved user links (pinned first, then insertion order).
  Future<List<ModuleLink>> loadSavedLinks() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(PreferenceKeys.moduleLinks);
    if (raw == null || raw.isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      final items = <ModuleLink>[];
      for (final entry in decoded) {
        if (entry is! Map) continue;
        final link = ModuleLink.fromMap(Map<String, dynamic>.from(entry));
        if (link.id.trim().isEmpty || link.name.trim().isEmpty) continue;
        try {
          final safeUrl = normalizeAndValidateUrl(link.url);
          items.add(link.copyWith(url: safeUrl));
        } catch (_) {
          // Drop corrupted/unsafe stored URLs defensively.
        }
      }
      return _sortLinks(items);
    } catch (_) {
      return const [];
    }
  }

  Future<void> _saveAll(List<ModuleLink> links) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      PreferenceKeys.moduleLinks,
      jsonEncode(links.map((e) => e.toMap()).toList(growable: false)),
    );
  }

  List<ModuleLink> _sortLinks(List<ModuleLink> links) {
    final sorted = List<ModuleLink>.from(links);
    sorted.sort((a, b) {
      if (a.pinned != b.pinned) return a.pinned ? -1 : 1;
      return a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });
    return sorted;
  }

  /// Adds a custom link or activates a preset link with validated URL.
  Future<ModuleLink> upsertLink({
    String? id,
    required String name,
    required String url,
    String note = '',
    String category = 'custom',
    String iconName = 'link',
    bool pinned = false,
    bool isPreset = false,
  }) async {
    final cleanName = name.trim();
    if (cleanName.isEmpty) {
      throw const FormatException('Link name cannot be empty.');
    }
    final boundedName = cleanName.length > maxNameLength
        ? cleanName.substring(0, maxNameLength)
        : cleanName;
    final cleanNote = note.trim();
    final boundedNote = cleanNote.length > maxNoteLength
        ? cleanNote.substring(0, maxNoteLength)
        : cleanNote;
    final safeUrl = normalizeAndValidateUrl(url);

    final current = List<ModuleLink>.from(await loadSavedLinks());
    final targetId = (id != null && id.trim().isNotEmpty) ? id.trim() : _uuid.v4();
    final existingIndex = current.indexWhere((e) => e.id == targetId);

    if (existingIndex < 0 && current.length >= maxLinks) {
      throw const FormatException('Maximum link limit reached (200).');
    }

    final item = ModuleLink(
      id: targetId,
      name: boundedName,
      url: safeUrl,
      note: boundedNote,
      category: category,
      iconName: iconName,
      pinned: pinned,
      isPreset: isPreset,
    );

    if (existingIndex >= 0) {
      current[existingIndex] = item;
    } else {
      current.add(item);
    }

    await _saveAll(current);
    return item;
  }

  Future<ModuleLink> addPreset(ModuleLink preset, {bool pinned = false}) {
    return upsertLink(
      id: preset.id,
      name: preset.name,
      url: preset.url,
      note: preset.note,
      category: preset.category,
      iconName: preset.iconName,
      pinned: pinned,
      isPreset: true,
    );
  }

  Future<void> togglePin(String id) async {
    final current = List<ModuleLink>.from(await loadSavedLinks());
    final idx = current.indexWhere((e) => e.id == id);
    if (idx < 0) return;
    current[idx] = current[idx].copyWith(pinned: !current[idx].pinned);
    await _saveAll(current);
  }

  Future<void> deleteLink(String id) async {
    final current = List<ModuleLink>.from(await loadSavedLinks())
      ..removeWhere((e) => e.id == id);
    await _saveAll(current);
  }
}
