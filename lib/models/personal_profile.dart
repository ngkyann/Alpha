import 'package:flutter/foundation.dart';

/// Structured local sections for Alpha's privacy-first `Memory Summary`.
enum PersonalProfileCategory {
  core,
  coding,
  habits;

  String label({required bool isVi}) => switch (this) {
    PersonalProfileCategory.core => isVi ? 'Cốt lõi' : 'Core',
    PersonalProfileCategory.coding =>
      isVi ? 'Lập trình & Dự án' : 'Coding & Projects',
    PersonalProfileCategory.habits =>
      isVi ? 'Thói quen & Lịch trình' : 'Habits & Schedule',
  };
}

/// A single editable/deletable fact inside the user's local `Memory Summary`.
@immutable
class PersonalProfileItem {
  final String id;
  final PersonalProfileCategory category;
  final String text;
  final bool isAutoExtracted;
  final int updatedAt;

  const PersonalProfileItem({
    required this.id,
    required this.category,
    required this.text,
    this.isAutoExtracted = true,
    required this.updatedAt,
  });

  PersonalProfileItem copyWith({
    PersonalProfileCategory? category,
    String? text,
    bool? isAutoExtracted,
    int? updatedAt,
  }) {
    return PersonalProfileItem(
      id: id,
      category: category ?? this.category,
      text: text ?? this.text,
      isAutoExtracted: isAutoExtracted ?? this.isAutoExtracted,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toMap() => {
    'id': id,
    'category': category.name,
    'text': text,
    'isAutoExtracted': isAutoExtracted,
    'updatedAt': updatedAt,
  };

  factory PersonalProfileItem.fromMap(Map<String, dynamic> map) {
    final rawCat = (map['category'] ?? 'core').toString();
    final category = PersonalProfileCategory.values.firstWhere(
      (c) => c.name == rawCat,
      orElse: () => PersonalProfileCategory.core,
    );
    return PersonalProfileItem(
      id: (map['id'] ?? '').toString(),
      category: category,
      text: (map['text'] ?? '').toString().trim(),
      isAutoExtracted: map['isAutoExtracted'] as bool? ?? true,
      updatedAt: (map['updatedAt'] as num?)?.toInt() ?? 0,
    );
  }
}

/// Snapshot persisted 100% locally on-device.
@immutable
class PersonalProfileSnapshot {
  final List<PersonalProfileItem> items;
  final Map<int, int> usageHourCounts;
  final int lastUpdatedAt;

  const PersonalProfileSnapshot({
    this.items = const [],
    this.usageHourCounts = const {},
    this.lastUpdatedAt = 0,
  });

  int get totalOpens =>
      usageHourCounts.values.fold<int>(0, (sum, count) => sum + count);

  /// The hour (0..23) when the user most frequently opens Alpha, if enough data exists.
  int? get dominantHour {
    if (totalOpens < 3 || usageHourCounts.isEmpty) return null;
    int? bestHour;
    var bestCount = 0;
    usageHourCounts.forEach((hour, count) {
      if (count > bestCount) {
        bestCount = count;
        bestHour = hour;
      }
    });
    return bestCount >= 2 ? bestHour : null;
  }

  List<String> formatForPrompt() => items
      .where((item) => item.text.trim().isNotEmpty)
      .map((item) => '[${item.category.name}] ${item.text.trim()}')
      .toList(growable: false);

  Map<String, dynamic> toMap() => {
    'items': items.map((i) => i.toMap()).toList(growable: false),
    'usageHourCounts': {
      for (final e in usageHourCounts.entries) '${e.key}': e.value,
    },
    'lastUpdatedAt': lastUpdatedAt,
  };

  factory PersonalProfileSnapshot.fromMap(Map<String, dynamic> map) {
    final rawItems = map['items'] as List<dynamic>? ?? const [];
    final items = rawItems
        .whereType<Map>()
        .map((m) => PersonalProfileItem.fromMap(Map<String, dynamic>.from(m)))
        .where((i) => i.id.isNotEmpty && i.text.isNotEmpty)
        .toList(growable: false);

    final rawHours = map['usageHourCounts'] as Map? ?? const {};
    final hours = <int, int>{};
    rawHours.forEach((k, v) {
      final h = int.tryParse(k.toString());
      final c = (v as num?)?.toInt() ?? 0;
      if (h != null && h >= 0 && h <= 23 && c > 0) {
        hours[h] = c;
      }
    });

    return PersonalProfileSnapshot(
      items: items,
      usageHourCounts: hours,
      lastUpdatedAt: (map['lastUpdatedAt'] as num?)?.toInt() ?? 0,
    );
  }
}
