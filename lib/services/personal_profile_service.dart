import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../core/constants.dart';
import '../models/chat_message.dart';
import '../models/personal_profile.dart';
import 'database_service.dart';

/// 100% local Personal Intelligence engine providing:
/// - Dynamic cold-start & habit-aware real-time greetings.
/// - Local `Memory Summary` extracted exclusively from normal (non-temporary) chats.
/// - Strict opt-in prompt context generation (`useInChat == true` only).
class PersonalProfileService {
  static const Uuid _uuid = Uuid();
  static const int _maxAutoItems = 12;

  /// Returns localized display wording for auto-extracted items while keeping
  /// stored values and user-edited text intact.
  static String displayText(PersonalProfileItem item, {required bool isVi}) {
    if (!item.isAutoExtracted || !isVi) return item.text;
    final t = item.text;
    final activeMatch = RegExp(
      r'^Most active around (\d{2}:\d{2}–\d{2}:\d{2})$',
    ).firstMatch(t);
    if (activeMatch != null) {
      return 'Hoạt động nhiều nhất khoảng ${activeMatch.group(1)}';
    }
    if (t.startsWith('Name: ')) {
      return 'Tên: ${t.substring('Name: '.length)}';
    }
    if (t == 'Primary conversation language: Vietnamese') {
      return 'Ngôn ngữ trò chuyện chính: Tiếng Việt';
    }
    if (t == 'Primary conversation language: English') {
      return 'Ngôn ngữ trò chuyện chính: Tiếng Anh';
    }
    if (t.startsWith('Frequently discussed stack: ')) {
      return 'Công nghệ thường trao đổi: ${t.substring('Frequently discussed stack: '.length)}';
    }
    if (t == 'Common focus: software engineering & debugging') {
      return 'Trọng tâm chính: Lập trình & sửa lỗi';
    }
    return t;
  }

  static const List<String> _knownTechKeywords = [
    'Flutter',
    'Dart',
    'Python',
    'TypeScript',
    'JavaScript',
    'React',
    'Next.js',
    'Node.js',
    'Rust',
    'Go',
    'C++',
    'C#',
    'Java',
    'Kotlin',
    'Swift',
    'SQL',
    'SQLite',
    'PostgreSQL',
    'Docker',
    'Git',
    'Linux',
    'Windows',
    'Firebase',
    'FastAPI',
  ];

  final DatabaseService _databaseService;
  static Future<void> _writeQueue = Future<void>.value();

  PersonalProfileService({DatabaseService? databaseService})
    : _databaseService = databaseService ?? DatabaseService();

  Future<T> _runSerialized<T>(Future<T> Function() action) {
    final completer = Future<T>.sync(() => _writeQueue.then((_) => action()));
    _writeQueue = completer.then<void>((_) {}, onError: (_, _) {});
    return completer;
  }

  Future<PersonalProfileSnapshot> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(PreferenceKeys.personalProfileData);
    if (raw == null || raw.trim().isEmpty) {
      return const PersonalProfileSnapshot();
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        return PersonalProfileSnapshot.fromMap(
          Map<String, dynamic>.from(decoded),
        );
      }
    } catch (_) {}
    return const PersonalProfileSnapshot();
  }

  Future<void> _save(PersonalProfileSnapshot snapshot) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      PreferenceKeys.personalProfileData,
      jsonEncode(snapshot.toMap()),
    );
  }

  /// Records a single app-open hour locally so Alpha can notice schedule shifts.
  Future<PersonalProfileSnapshot> recordAppOpen({DateTime? now}) {
    return _runSerialized(() async {
      final current = await load();
      final ts = now ?? DateTime.now();
      final nextHours = Map<int, int>.from(current.usageHourCounts);
      nextHours[ts.hour] = (nextHours[ts.hour] ?? 0) + 1;

      // Gentle decay when histogram grows large so recent habits dominate.
      final total = nextHours.values.fold<int>(0, (s, v) => s + v);
      if (total > 500) {
        nextHours.updateAll((_, v) => (v * 0.7).floor());
        nextHours.removeWhere((_, v) => v <= 0);
      }

      final updated = PersonalProfileSnapshot(
        items: current.items,
        usageHourCounts: nextHours,
        lastUpdatedAt: ts.millisecondsSinceEpoch,
      );
      await _save(updated);
      return updated;
    });
  }

  /// Extracts a fresh local `Memory Summary` strictly from normal conversations.
  /// **Temporary 24-hour conversations (`isTemporary == true`) are ALWAYS excluded.**
  Future<PersonalProfileSnapshot> refreshFromConversations({
    DateTime? now,
  }) {
    return _runSerialized(() async {
      final current = await load();
      final ts = now ?? DateTime.now();
      final conversations = await _databaseService.getConversations(
        includeArchived: true,
      );

      // Strictly exclude 24-hour Temporary Chats from profiling & habit summaries.
      final eligibleConversations = conversations
          .where((c) => !c.isTemporary)
          .toList(growable: false);

      final techCounts = <String, int>{};
      String? detectedName;
      var viCount = 0;
      var enCount = 0;
      var codingPrompts = 0;
      var totalUserPrompts = 0;

      final namePatterns = [
        RegExp(
          r'(?:tôi tên là|mình tên là|tên tôi là|gọi tôi là)\s+([A-Za-zÀ-ỹ][A-Za-zÀ-ỹ0-9 _-]{1,24})',
          caseSensitive: false,
        ),
        RegExp(
          r'(?:my name is|call me)\s+([A-Za-z][A-Za-z0-9 _-]{1,24})',
          caseSensitive: false,
        ),
      ];

      final viDiacritics = RegExp(
        r'[ăâđêôơưàáảãạằắẳẵặầấẩẫậèéẻẽẹềếểễệìíỉĩịòóỏõọồốổỗộờớởỡợùúủũụừứửữựỳýỷỹỵ]',
        caseSensitive: false,
      );

      final codingCue = RegExp(
        r'\b(code|bug|fix|error|flutter|dart|python|api|git|build|test|class|function|sql|deploy|refactor|lỗi|lập trình)\b',
        caseSensitive: false,
      );

      final techPatterns = {
        for (final tech in _knownTechKeywords)
          tech: tech == 'Go'
              ? RegExp(
                  r'(?<![a-z0-9_])golang(?![a-z0-9_])|\b(?:in|using|with|write|code|learn|backend|server|api)\s+go\b|\bgo\s+(?:lang|routine|module|gin|fiber|chi|sdk|concurrency)\b',
                )
              : RegExp(
                  '(?<![a-z0-9_])${RegExp.escape(tech.toLowerCase())}(?![a-z0-9_+#])',
                ),
      };

      for (final conv in eligibleConversations) {
        final messages = await _databaseService.getMessages(conv.id);
        for (final msg in messages) {
          if (msg.role != ChatRole.user) continue;
          final text = msg.content.trim();
          if (text.isEmpty) continue;
          totalUserPrompts++;

          if (viDiacritics.hasMatch(text)) {
            viCount++;
          } else {
            enCount++;
          }

          if (codingCue.hasMatch(text)) {
            codingPrompts++;
          }

          if (detectedName == null) {
            for (final pattern in namePatterns) {
              final match = pattern.firstMatch(text);
              if (match != null) {
                final rawName = (match.group(1) ?? '').trim();
                final clean = rawName
                    .split(RegExp(r'[,.;!?\n]'))
                    .first
                    .trim();
                if (clean.length >= 2 && clean.length <= 24) {
                  detectedName = clean;
                  break;
                }
              }
            }
          }

          final lower = text.toLowerCase();
          for (final entry in techPatterns.entries) {
            if (entry.value.hasMatch(lower)) {
              techCounts[entry.key] = (techCounts[entry.key] ?? 0) + 1;
            }
          }
        }
      }

      final manualItems = current.items
          .where((i) => !i.isAutoExtracted)
          .toList(growable: false);

      final extracted = <PersonalProfileItem>[];
      final nowMs = ts.millisecondsSinceEpoch;
      void addAuto(PersonalProfileCategory category, String text) {
        if (extracted.length >= _maxAutoItems) return;
        final clean = text.trim();
        if (clean.isEmpty) return;
        if (manualItems.any((m) => m.text.toLowerCase() == clean.toLowerCase())) {
          return;
        }
        if (extracted.any((e) => e.text.toLowerCase() == clean.toLowerCase())) {
          return;
        }
        final digest = sha256
            .convert(utf8.encode('${category.name}|${clean.toLowerCase()}'))
            .toString()
            .substring(0, 12);
        extracted.add(
          PersonalProfileItem(
            id: 'auto_${category.name}_$digest',
            category: category,
            text: clean,
            isAutoExtracted: true,
            updatedAt: nowMs,
          ),
        );
      }

      if (detectedName != null) {
        addAuto(PersonalProfileCategory.core, 'Name: $detectedName');
      }
      if (totalUserPrompts >= 2) {
        if (viCount > enCount) {
          addAuto(
            PersonalProfileCategory.core,
            'Primary conversation language: Vietnamese',
          );
        } else if (enCount > viCount) {
          addAuto(
            PersonalProfileCategory.core,
            'Primary conversation language: English',
          );
        }
      }

      final topTech = techCounts.entries.toList()
        ..sort((a, b) => b.value.compareTo(a.value));
      if (topTech.isNotEmpty) {
        final techList = topTech.take(5).map((e) => e.key).join(', ');
        addAuto(
          PersonalProfileCategory.coding,
          'Frequently discussed stack: $techList',
        );
      }

      if (totalUserPrompts >= 3 && codingPrompts / totalUserPrompts >= 0.45) {
        addAuto(
          PersonalProfileCategory.coding,
          'Common focus: software engineering & debugging',
        );
      }

      final domHour = current.dominantHour;
      if (domHour != null) {
        final start = domHour.toString().padLeft(2, '0');
        final end = ((domHour + 1) % 24).toString().padLeft(2, '0');
        addAuto(
          PersonalProfileCategory.habits,
          'Most active around $start:00–$end:00',
        );
      }

      final updated = PersonalProfileSnapshot(
        items: [...manualItems, ...extracted],
        usageHourCounts: current.usageHourCounts,
        lastUpdatedAt: nowMs,
      );
      await _save(updated);
      return updated;
    });
  }

  Future<PersonalProfileSnapshot> addItem({
    required PersonalProfileCategory category,
    required String text,
  }) {
    return _runSerialized(() async {
      final clean = text.trim();
      if (clean.isEmpty) return load();
      final current = await load();
      final next = PersonalProfileSnapshot(
        items: [
          PersonalProfileItem(
            id: _uuid.v4(),
            category: category,
            text: clean,
            isAutoExtracted: false,
            updatedAt: DateTime.now().millisecondsSinceEpoch,
          ),
          ...current.items,
        ],
        usageHourCounts: current.usageHourCounts,
        lastUpdatedAt: DateTime.now().millisecondsSinceEpoch,
      );
      await _save(next);
      return next;
    });
  }

  Future<PersonalProfileSnapshot> updateItem({
    required String id,
    required PersonalProfileCategory category,
    required String text,
  }) {
    return _runSerialized(() async {
      final clean = text.trim();
      if (clean.isEmpty) return load();
      final current = await load();
      final nowMs = DateTime.now().millisecondsSinceEpoch;
      final nextItems = current.items
          .map(
            (item) => item.id == id
                ? item.copyWith(
                    category: category,
                    text: clean,
                    isAutoExtracted: false,
                    updatedAt: nowMs,
                  )
                : item,
          )
          .toList(growable: false);
      final next = PersonalProfileSnapshot(
        items: nextItems,
        usageHourCounts: current.usageHourCounts,
        lastUpdatedAt: nowMs,
      );
      await _save(next);
      return next;
    });
  }

  Future<PersonalProfileSnapshot> deleteItem(String id) {
    return _runSerialized(() async {
      final current = await load();
      final next = PersonalProfileSnapshot(
        items: current.items.where((i) => i.id != id).toList(growable: false),
        usageHourCounts: current.usageHourCounts,
        lastUpdatedAt: DateTime.now().millisecondsSinceEpoch,
      );
      await _save(next);
      return next;
    });
  }

  Future<PersonalProfileSnapshot> clearProfileItems() {
    return _runSerialized(() async {
      final current = await load();
      final next = PersonalProfileSnapshot(
        items: const [],
        usageHourCounts: current.usageHourCounts,
        lastUpdatedAt: DateTime.now().millisecondsSinceEpoch,
      );
      await _save(next);
      return next;
    });
  }

  /// Returns formatted profile lines strictly when the user explicitly opted in
  /// (`useInChat == true`). When `false`, returns an empty list so chat responses
  /// are completely unaffected.
  Future<List<String>> buildPromptContext({required bool useInChat}) async {
    if (!useInChat) return const [];
    final snapshot = await load();
    return snapshot.formatForPrompt();
  }

  /// Generates a lively greeting using real-time local habit shifts (Layer 2)
  /// or curated time-of-day / weekend templates (Layer 1).
  Future<String> buildGreeting({
    required bool isVi,
    DateTime? now,
    int? seed,
    PersonalProfileSnapshot? snapshotOverride,
  }) async {
    final snapshot = snapshotOverride ?? await load();
    return generateGreetingFromSnapshot(
      snapshot,
      isVi: isVi,
      now: now,
      seed: seed,
    );
  }

  static String generateGreetingFromSnapshot(
    PersonalProfileSnapshot snapshot, {
    required bool isVi,
    DateTime? now,
    int? seed,
  }) {
    final dt = now ?? DateTime.now();
    final rng = seed != null ? Random(seed) : Random();
    final hour = dt.hour;
    final isWeekend =
        dt.weekday == DateTime.saturday || dt.weekday == DateTime.sunday;

    // Layer 2: Habit-aware real-time greeting when opening notably off-schedule.
    final domHour = snapshot.dominantHour;
    if (domHour != null) {
      final delta = (hour - domHour + 24) % 24;
      final isLater = delta >= 2 && delta <= 6;
      final isEarlier = delta >= 18 && delta <= 22;

      if (isLater) {
        final domLabel = '${domHour.toString().padLeft(2, '0')}h';
        final pool = isVi
            ? [
                'Hôm nay bạn bận gì à? Nay mở muộn hơn $domLabel mọi khi.',
                'Giờ mới thấy bạn quay lại — mình xử lý nhanh việc gì nào?',
                'Muộn hơn nhịp thường lệ rồi, cần Alpha giúp gì gọn lẹ?',
              ]
            : [
                'Busy day today? Checking in later than your usual $domLabel.',
                'Opening late tonight — what should we knock out quickly?',
                'Later than usual! Ready for a focused session?',
              ];
        return pool[rng.nextInt(pool.length)];
      }
      if (isEarlier && domHour >= 12) {
        final pool = isVi
            ? [
                'Hôm nay bạn mở app sớm bất ngờ! Bắt đầu việc gì trước nào?',
                'Khởi động sớm hơn thường lệ — Alpha đã sẵn sàng.',
              ]
            : [
                'Starting earlier than usual today! What is first on the list?',
                'Early check-in today — Alpha is ready when you are.',
              ];
        return pool[rng.nextInt(pool.length)];
      }
    }

    // Layer 1: Cold-start time-of-day & weekend templates.
    if (isWeekend) {
      final pool = isVi
          ? [
              'Cuối tuần thư thả rồi — nay bạn muốn thử ý tưởng gì mới?',
              'Chào cuối tuần! Có dự án phụ nào cần Alpha phụ không?',
              'Hôm nay nghỉ ngơi hay làm nhanh vài việc nhẹ?',
            ]
          : [
              'Happy weekend — exploring any fun ideas today?',
              'Weekend mode! Want to tackle a side project or just chat?',
              'Easy weekend check-in — what can Alpha help with?',
            ];
      return pool[rng.nextInt(pool.length)];
    }

    final List<String> pool;
    if (hour >= 5 && hour < 11) {
      pool = isVi
          ? [
              'Chào buổi sáng! Hôm nay chúng ta bắt đầu từ đâu?',
              'Sáng tốt lành! Bạn đang lên kế hoạch cho việc gì?',
              'Alpha sẵn sàng cho ngày mới — cần giải quyết gì nào?',
            ]
          : [
              'Good morning! Where should we start today?',
              'Fresh morning — what are we planning today?',
              'Morning check-in! What can Alpha help you tackle?',
            ];
    } else if (hour >= 11 && hour < 13) {
      pool = isVi
          ? [
              'Buổi trưa rồi — cần tra cứu hay xử lý nhanh việc gì nào?',
              'Tranh thủ giờ trưa một chút nhé, bạn muốn hỏi gì?',
            ]
          : [
              'Midday check-in — need a quick answer or summary?',
              'Taking a quick lunch pause? Ask Alpha anything.',
            ];
    } else if (hour >= 13 && hour < 17) {
      pool = isVi
          ? [
              'Chào buổi chiều! Nay bạn muốn hoàn thành việc gì?',
              'Chiều nay tập trung tiếp thôi — có bài toán nào khó không?',
              'Alpha đang trực sẵn, quăng việc qua đây nhé.',
            ]
          : [
              'Good afternoon! What are we pushing forward today?',
              'Afternoon focus time — anything tricky to untangle?',
              'Alpha is ready — what is next on your list?',
            ];
    } else if (hour >= 17 && hour < 22) {
      pool = isVi
          ? [
              'Chào buổi tối! Hôm nay của bạn thế nào?',
              'Buổi tối vui vẻ — muốn làm tiếp hay tổng kết ngày nào?',
              'Alpha có thể giúp gì cho bạn tối nay?',
            ]
          : [
              'Good evening! How is your day wrapping up?',
              'Evening session — picking up where you left off?',
              'What can Alpha help you build or review tonight?',
            ];
    } else {
      pool = isVi
          ? [
              'Vẫn còn thức à? Cần Alpha phụ nhanh để sớm nghỉ nhé.',
              'Đêm khuya yên tĩnh — có ý tưởng gì bất chợt sao?',
              'Cú đêm ơi, nay chúng ta giải quyết gì thật gọn nào?',
            ]
          : [
              'Still up late? Let us keep this quick so you can rest.',
              'Quiet night hours — chasing a late-night spark?',
              'Night-owl session! What should we solve quickly?',
            ];
    }
    return pool[rng.nextInt(pool.length)];
  }
}
