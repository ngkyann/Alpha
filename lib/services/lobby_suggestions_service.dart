import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/personal_profile.dart';
import '../widgets/alpha_icons.dart';
import 'local_ai_service.dart';
import 'personal_profile_service.dart';

/// A single starter prompt shown in Alpha's empty lobby.
class LobbySuggestionItem {
  final String id;
  final String iconKey;
  final String labelVi;
  final String labelEn;
  final String promptVi;
  final String promptEn;
  final bool isGenerated;

  const LobbySuggestionItem({
    required this.id,
    required this.iconKey,
    required this.labelVi,
    required this.labelEn,
    required this.promptVi,
    required this.promptEn,
    this.isGenerated = false,
  });

  String label({required bool isVi}) => isVi ? labelVi : labelEn;
  String prompt({required bool isVi}) => isVi ? promptVi : promptEn;

  AlphaGlyph get icon => switch (iconKey) {
    'code' => AlphaIcons.code,
    'lightbulb' => AlphaIcons.lightbulb,
    'plan' => AlphaIcons.shortText,
    'write' => AlphaIcons.edit,
    'translate' => AlphaIcons.language,
    'search' => AlphaIcons.search,
    'wand' => AlphaIcons.wand,
    _ => AlphaIcons.summarize,
  };

  Map<String, dynamic> toJson() => {
    'id': id,
    'iconKey': iconKey,
    'labelVi': labelVi,
    'labelEn': labelEn,
    'promptVi': promptVi,
    'promptEn': promptEn,
    'isGenerated': isGenerated,
  };

  factory LobbySuggestionItem.fromJson(Map<String, dynamic> map) {
    return LobbySuggestionItem(
      id: (map['id'] ?? '').toString(),
      iconKey: (map['iconKey'] ?? 'summarize').toString(),
      labelVi: (map['labelVi'] ?? '').toString(),
      labelEn: (map['labelEn'] ?? '').toString(),
      promptVi: (map['promptVi'] ?? '').toString(),
      promptEn: (map['promptEn'] ?? '').toString(),
      isGenerated: map['isGenerated'] == true,
    );
  }

  bool get isValid =>
      labelVi.trim().isNotEmpty &&
      labelEn.trim().isNotEmpty &&
      promptVi.trim().isNotEmpty &&
      promptEn.trim().isNotEmpty;
}

/// Manages a local JSON pool of lobby starter prompts (`lobby_suggestions.json`
/// on native, `SharedPreferences` fallback on Web/tests).
///
/// Combines built-in prompts with habit-tailored prompts from
/// [PersonalProfileSnapshot] (strictly excluding 24h temporary chats) and can
/// optionally ask Local AI in the background to refresh extra prompts.
class LobbySuggestionsService {
  static const String cacheFileName = 'lobby_suggestions.json';
  static const String _prefsKey = 'lobby_suggestions_cache_v1';
  static const Duration refreshInterval = Duration(hours: 24);
  static const int _maxGeneratedPool = 18;

  static const List<LobbySuggestionItem> builtInPool = [
    LobbySuggestionItem(
      id: 'sum',
      iconKey: 'summarize',
      labelVi: 'Tóm tắt nhanh',
      labelEn: 'Quick summary',
      promptVi: 'Tóm tắt ngắn gọn văn bản hoặc tài liệu sau',
      promptEn: 'Summarize the following text clearly',
    ),
    LobbySuggestionItem(
      id: 'code',
      iconKey: 'code',
      labelVi: 'Sửa & tối ưu code',
      labelEn: 'Debug & optimize',
      promptVi: 'Kiểm tra lỗi và tối ưu đoạn code sau',
      promptEn: 'Review and optimize this code snippet',
    ),
    LobbySuggestionItem(
      id: 'explain',
      iconKey: 'lightbulb',
      labelVi: 'Giải thích dễ hiểu',
      labelEn: 'Explain simply',
      promptVi: 'Giải thích ngắn gọn khái niệm sau kèm bước thực hành',
      promptEn: 'Explain this concept simply step by step',
    ),
    LobbySuggestionItem(
      id: 'plan',
      iconKey: 'plan',
      labelVi: 'Lập kế hoạch',
      labelEn: 'Make a plan',
      promptVi: 'Lập kế hoạch từng bước cho mục tiêu sau',
      promptEn: 'Create a step-by-step plan for this goal',
    ),
    LobbySuggestionItem(
      id: 'email',
      iconKey: 'write',
      labelVi: 'Viết tin nhắn / email',
      labelEn: 'Draft message',
      promptVi: 'Soạn email chuyên nghiệp, ngắn gọn về chủ đề sau',
      promptEn: 'Draft a concise, professional email about this',
    ),
    LobbySuggestionItem(
      id: 'translate',
      iconKey: 'translate',
      labelVi: 'Dịch tự nhiên',
      labelEn: 'Translate naturally',
      promptVi: 'Dịch tự nhiên đoạn sau giữ nguyên thuật ngữ chuyên môn',
      promptEn: 'Translate this naturally preserving key terms',
    ),
    LobbySuggestionItem(
      id: 'ideas',
      iconKey: 'wand',
      labelVi: 'Gợi ý ý tưởng',
      labelEn: 'Brainstorm ideas',
      promptVi: 'Đề xuất 5 ý tưởng thực tế cho chủ đề sau',
      promptEn: 'Suggest 5 practical ideas for this topic',
    ),
    LobbySuggestionItem(
      id: 'compare',
      iconKey: 'search',
      labelVi: 'So sánh lựa chọn',
      labelEn: 'Compare options',
      promptVi: 'So sánh ưu nhược điểm ngắn gọn giữa các lựa chọn sau',
      promptEn: 'Briefly compare pros and cons of these options',
    ),
    LobbySuggestionItem(
      id: 'checklist',
      iconKey: 'plan',
      labelVi: 'Tạo checklist',
      labelEn: 'Build checklist',
      promptVi: 'Biến nội dung sau thành checklist ngắn gọn dễ làm',
      promptEn: 'Turn this into an actionable checklist',
    ),
    LobbySuggestionItem(
      id: 'rewrite',
      iconKey: 'write',
      labelVi: 'Viết gọn hơn',
      labelEn: 'Tighten text',
      promptVi: 'Rút gọn đoạn văn sau cho súc tích, dễ đọc',
      promptEn: 'Rewrite this more concisely and clearly',
    ),
  ];

  final PersonalProfileService _profileService;
  final File? _overrideCacheFile;

  LobbySuggestionsService({
    PersonalProfileService? profileService,
    this._overrideCacheFile,
  }) : _profileService = profileService ?? PersonalProfileService();

  Future<File?> _resolveCacheFile() async {
    if (_overrideCacheFile != null) return _overrideCacheFile;
    if (kIsWeb) return null;
    try {
      final dir = await getApplicationSupportDirectory();
      if (!await dir.exists()) await dir.create(recursive: true);
      return File(p.join(dir.path, cacheFileName));
    } catch (_) {
      return null;
    }
  }

  /// Picks [count] random distinct suggestions synchronously from [builtInPool].
  static List<LobbySuggestionItem> pickRandomFromBuiltIn({
    int count = 3,
    Random? random,
  }) {
    final rng = random ?? Random();
    final pool = List<LobbySuggestionItem>.from(builtInPool)..shuffle(rng);
    return pool.take(count.clamp(1, pool.length)).toList(growable: false);
  }

  /// Reads the cached suggestion JSON file (or prefs fallback on Web).
  Future<({List<LobbySuggestionItem> items, int updatedAt})>
  _readCache() async {
    String? raw;
    final file = await _resolveCacheFile();
    if (file != null) {
      try {
        if (await file.exists()) {
          raw = await file.readAsString();
        }
      } catch (_) {}
    }
    if (raw == null || raw.trim().isEmpty) {
      final prefs = await SharedPreferences.getInstance();
      raw = prefs.getString(_prefsKey);
    }
    if (raw == null || raw.trim().isEmpty) {
      return (items: const <LobbySuggestionItem>[], updatedAt: 0);
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        final updatedAt = (decoded['updatedAt'] as num?)?.toInt() ?? 0;
        final rawList = decoded['items'];
        final items = rawList is List
            ? rawList
                  .whereType<Map>()
                  .map((m) => LobbySuggestionItem.fromJson(
                    Map<String, dynamic>.from(m),
                  ))
                  .where((item) => item.isValid)
                  .toList(growable: false)
            : const <LobbySuggestionItem>[];
        return (items: items, updatedAt: updatedAt);
      }
    } catch (_) {}
    return (items: const <LobbySuggestionItem>[], updatedAt: 0);
  }

  Future<void> _writeCache(
    List<LobbySuggestionItem> items, {
    required int updatedAt,
  }) async {
    final payload = jsonEncode({
      'updatedAt': updatedAt,
      'items': items.map((e) => e.toJson()).toList(growable: false),
    });
    final file = await _resolveCacheFile();
    if (file != null) {
      try {
        await file.writeAsString(payload, flush: true);
        return;
      } catch (_) {}
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefsKey, payload);
  }

  /// Derives lightweight habit-based suggestions directly from local profile
  /// items (which strictly exclude 24h temporary conversations).
  static List<LobbySuggestionItem> buildHabitItems(
    PersonalProfileSnapshot snapshot,
  ) {
    final result = <LobbySuggestionItem>[];
    for (final item in snapshot.items) {
      final text = item.text;
      if (text.startsWith('Frequently discussed stack: ')) {
        final stack = text.substring('Frequently discussed stack: '.length).trim();
        final firstTech = stack.split(',').first.trim();
        if (firstTech.isNotEmpty) {
          result.add(
            LobbySuggestionItem(
              id: 'habit_stack_${firstTech.toLowerCase()}',
              iconKey: 'code',
              labelVi: 'Mẹo $firstTech',
              labelEn: '$firstTech tip',
              promptVi: 'Gợi ý cách tối ưu hiệu năng khi làm việc với $firstTech',
              promptEn: 'Share practical performance tips for $firstTech',
              isGenerated: true,
            ),
          );
        }
      } else if (text.contains('software engineering & debugging')) {
        result.add(
          const LobbySuggestionItem(
            id: 'habit_debug',
            iconKey: 'code',
            labelVi: 'Tìm nguyên nhân lỗi',
            labelEn: 'Root-cause debug',
            promptVi: 'Phân tích nguyên nhân gốc rễ cho stack trace sau',
            promptEn: 'Analyze the root cause of this stack trace',
            isGenerated: true,
          ),
        );
      }
    }
    return result;
  }

  /// Loads cached + habit + built-in pool and returns [count] random items.
  Future<List<LobbySuggestionItem>> pickThree({
    int count = 3,
    Random? random,
  }) async {
    final rng = random ?? Random();
    final cache = await _readCache();
    final profile = await _profileService.load();
    final habitItems = buildHabitItems(profile);

    final byId = <String, LobbySuggestionItem>{};
    for (final item in builtInPool) {
      byId[item.id] = item;
    }
    for (final item in habitItems) {
      byId[item.id] = item;
    }
    for (final item in cache.items) {
      byId[item.id] = item;
    }

    final merged = byId.values.toList()..shuffle(rng);
    return merged.take(count.clamp(1, merged.length)).toList(growable: false);
  }

  /// Optionally asks Local AI in the background (native only) to enrich the
  /// local `lobby_suggestions.json` cache when stale. Fails silently and never
  /// blocks the UI.
  Future<bool> refreshWithLocalAiIfNeeded({
    required LocalAiService localAi,
    bool force = false,
    DateTime? now,
  }) async {
    if (kIsWeb || !localAi.isReady) return false;
    final ts = now ?? DateTime.now();
    final cache = await _readCache();
    final ageMs = ts.millisecondsSinceEpoch - cache.updatedAt;
    if (!force && cache.items.isNotEmpty && ageMs < refreshInterval.inMilliseconds) {
      return false;
    }

    final profile = await _profileService.load();
    final habitHints = profile.items
        .take(5)
        .map((e) => e.text)
        .join('; ');
    final prompt =
        'Generate 3 very short starter chat prompts in JSON array format only. '
        'Each item: {"labelVi":"<=3 words","labelEn":"<=3 words",'
        '"promptVi":"<=12 words","promptEn":"<=12 words"}. '
        '${habitHints.isNotEmpty ? "User interests: $habitHints." : "General productivity, coding, learning."}';

    try {
      final raw = await localAi
          .generateResponse(prompt, temperature: 0.7)
          .timeout(const Duration(seconds: 18));

      final parsed = _parseAiSuggestions(raw, ts.millisecondsSinceEpoch);
      if (parsed.isEmpty) return false;

      final combined = <LobbySuggestionItem>[...parsed, ...cache.items]
          .take(_maxGeneratedPool)
          .toList(growable: false);
      await _writeCache(combined, updatedAt: ts.millisecondsSinceEpoch);
      return true;
    } catch (_) {
      return false;
    }
  }

  static List<LobbySuggestionItem> _parseAiSuggestions(String raw, int ts) {
    final start = raw.indexOf('[');
    final end = raw.lastIndexOf(']');
    if (start < 0 || end <= start) return const [];
    try {
      final decoded = jsonDecode(raw.substring(start, end + 1));
      if (decoded is! List) return const [];
      final out = <LobbySuggestionItem>[];
      for (var i = 0; i < decoded.length; i++) {
        final entry = decoded[i];
        if (entry is! Map) continue;
        final item = LobbySuggestionItem(
          id: 'ai_${ts}_$i',
          iconKey: 'wand',
          labelVi: (entry['labelVi'] ?? '').toString().trim(),
          labelEn: (entry['labelEn'] ?? '').toString().trim(),
          promptVi: (entry['promptVi'] ?? '').toString().trim(),
          promptEn: (entry['promptEn'] ?? '').toString().trim(),
          isGenerated: true,
        );
        if (item.isValid && item.labelVi.length <= 28 && item.labelEn.length <= 28) {
          out.add(item);
        }
      }
      return out;
    } catch (_) {
      return const [];
    }
  }

  /// Ensures habit-derived items are written to the local cache file even when
  /// Local AI is unavailable.
  Future<void> syncHabitCacheFile({DateTime? now}) async {
    final profile = await _profileService.load();
    final habits = buildHabitItems(profile);
    if (habits.isEmpty) return;
    final cache = await _readCache();
    final existingById = {
      for (final item in cache.items) item.id: item,
    };
    var changed = false;
    for (final habit in habits) {
      final prev = existingById[habit.id];
      if (prev == null ||
          prev.promptVi != habit.promptVi ||
          prev.promptEn != habit.promptEn) {
        existingById[habit.id] = habit;
        changed = true;
      }
    }
    if (!changed) return;
    await _writeCache(
      existingById.values.take(_maxGeneratedPool).toList(growable: false),
      updatedAt: (now ?? DateTime.now()).millisecondsSinceEpoch,
    );
  }
}
