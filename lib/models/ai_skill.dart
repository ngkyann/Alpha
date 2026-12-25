import 'dart:convert';

import 'package:yaml/yaml.dart';

/// Claude-compatible `SKILL.md` skill definition (YAML frontmatter + Markdown body).
class AiSkill {
  final String slug;
  final String name;
  final String description;
  final String instructions;
  final String rawMarkdown;
  final List<String> triggers;
  final List<String> tags;
  final String? sourceUrl;
  final bool isBuiltIn;
  final bool enabled;
  final bool autoActivate;
  final int updatedAt;

  const AiSkill({
    required this.slug,
    required this.name,
    required this.description,
    required this.instructions,
    required this.rawMarkdown,
    this.triggers = const [],
    this.tags = const [],
    this.sourceUrl,
    this.isBuiltIn = false,
    this.enabled = true,
    this.autoActivate = true,
    this.updatedAt = 0,
  });

  AiSkill copyWith({
    String? name,
    String? description,
    String? instructions,
    String? rawMarkdown,
    List<String>? triggers,
    List<String>? tags,
    String? sourceUrl,
    bool? isBuiltIn,
    bool? enabled,
    bool? autoActivate,
    int? updatedAt,
  }) {
    return AiSkill(
      slug: slug,
      name: name ?? this.name,
      description: description ?? this.description,
      instructions: instructions ?? this.instructions,
      rawMarkdown: rawMarkdown ?? this.rawMarkdown,
      triggers: triggers ?? this.triggers,
      tags: tags ?? this.tags,
      sourceUrl: sourceUrl ?? this.sourceUrl,
      isBuiltIn: isBuiltIn ?? this.isBuiltIn,
      enabled: enabled ?? this.enabled,
      autoActivate: autoActivate ?? this.autoActivate,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  /// Parses a standard Claude `SKILL.md` document (`---` YAML frontmatter + Markdown body).
  static AiSkill parseSkillMarkdown(
    String rawContent, {
    String? fallbackSlug,
    String? sourceUrl,
    bool isBuiltIn = false,
    bool enabled = true,
    bool autoActivate = true,
  }) {
    final trimmed = rawContent.trim();
    if (trimmed.isEmpty) {
      throw const FormatException('SKILL.md content cannot be empty.');
    }

    String? name;
    String description = '';
    var triggers = <String>[];
    var tags = <String>[];
    var body = trimmed;

    final frontmatterMatch = RegExp(
      r'^---\s*\r?\n([\s\S]*?)\r?\n---\s*(?:\r?\n)?([\s\S]*)$',
    ).firstMatch(trimmed);

    if (frontmatterMatch != null) {
      final yamlPart = frontmatterMatch.group(1) ?? '';
      body = (frontmatterMatch.group(2) ?? '').trim();

      final parsedYaml = loadYaml(yamlPart);
      if (parsedYaml is YamlMap) {
        name = parsedYaml['name']?.toString().trim();
        description = parsedYaml['description']?.toString().trim() ?? '';
        triggers = _readStringList(parsedYaml['triggers']);
        tags = _readStringList(parsedYaml['tags']);
      }
    } else {
      // Fallback: extract H1 heading if YAML frontmatter is omitted.
      final h1 = RegExp(r'^#\s+(.+)$', multiLine: true).firstMatch(trimmed);
      if (h1 != null) {
        name = h1.group(1)?.trim();
      }
    }

    final fallback = (fallbackSlug ?? '').trim();
    final resolvedName = (name != null && name.isNotEmpty)
        ? name
        : (fallback.isNotEmpty ? fallback : 'custom-skill');
    final resolvedSlug = slugify(fallback.isNotEmpty ? fallback : resolvedName);

    if (description.isEmpty && body.isNotEmpty) {
      final firstLine = body
          .split('\n')
          .map((l) => l.replaceAll(RegExp(r'^[#>*-\s]+'), '').trim())
          .firstWhere((l) => l.isNotEmpty, orElse: () => resolvedName);
      final descRunes = firstLine.runes.toList(growable: false);
      description = descRunes.length > 140
          ? '${String.fromCharCodes(descRunes.take(140))}...'
          : firstLine;
    }

    return AiSkill(
      slug: resolvedSlug,
      name: resolvedName,
      description: description,
      instructions: body,
      rawMarkdown: serializeSkillMarkdown(
        name: resolvedName,
        description: description,
        instructions: body,
        triggers: triggers,
        tags: tags,
      ),
      triggers: triggers,
      tags: tags,
      sourceUrl: sourceUrl,
      isBuiltIn: isBuiltIn,
      enabled: enabled,
      autoActivate: autoActivate,
      updatedAt: DateTime.now().millisecondsSinceEpoch,
    );
  }

  static String serializeSkillMarkdown({
    required String name,
    required String description,
    required String instructions,
    List<String> triggers = const [],
    List<String> tags = const [],
  }) {
    final buffer = StringBuffer()
      ..writeln('---')
      ..writeln('name: ${_yamlEscape(name)}')
      ..writeln('description: ${_yamlEscape(description)}');
    if (triggers.isNotEmpty) {
      buffer.writeln('triggers: [${triggers.map(_yamlEscape).join(', ')}]');
    }
    if (tags.isNotEmpty) {
      buffer.writeln('tags: [${tags.map(_yamlEscape).join(', ')}]');
    }
    buffer
      ..writeln('---')
      ..writeln()
      ..write(instructions.trim());
    return buffer.toString();
  }

  static String _yamlEscape(String value) {
    final clean = value
        .replaceAll(r'\', r'\\')
        .replaceAll('\r', ' ')
        .replaceAll('\n', ' ')
        .replaceAll('\t', ' ')
        .replaceAll(RegExp(r'[\x00-\x08\x0B\x0C\x0E-\x1F\x7F]'), '')
        .replaceAll('"', r'\"')
        .trim();
    return '"$clean"';
  }

  static List<String> _readStringList(Object? value) {
    if (value is YamlList) {
      return value
          .map((e) => e.toString().trim())
          .where((e) => e.isNotEmpty)
          .toList(growable: false);
    }
    if (value is String) {
      return value
          .split(',')
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList(growable: false);
    }
    return const [];
  }

  static String slugify(String raw) {
    final trimmed = raw.trim();
    final normalized = trimmed
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9_-]+'), '-')
        .replaceAll(RegExp(r'-{2,}'), '-')
        .replaceAll(RegExp(r'^-|-$'), '');
    if (normalized.isNotEmpty) return normalized;
    if (trimmed.isEmpty) return 'skill';
    // Deterministic ASCII fallback so distinct non-Latin names do not collide.
    var hash = 0x811C9DC5 & 0x7FFFFFFF;
    for (final unit in trimmed.codeUnits) {
      final aLo = (hash ^ unit) & 0xFFFF;
      final aHi = ((hash ^ unit) >> 16) & 0x7FFF;
      final mid = (aLo * 0x0193 + aHi * 0x0100) & 0x7FFF;
      hash = (aLo * 0x0193 + (mid << 16)) & 0x7FFFFFFF;
    }
    return 'skill-${hash.toRadixString(16).padLeft(8, '0')}';
  }

  Map<String, dynamic> toMap() => {
    'slug': slug,
    'name': name,
    'description': description,
    'instructions': instructions,
    'rawMarkdown': rawMarkdown,
    'triggers': jsonEncode(triggers),
    'tags': jsonEncode(tags),
    'sourceUrl': sourceUrl,
    'isBuiltIn': isBuiltIn ? 1 : 0,
    'enabled': enabled ? 1 : 0,
    'autoActivate': autoActivate ? 1 : 0,
    'updatedAt': updatedAt,
  };

  factory AiSkill.fromMap(Map<String, dynamic> map) {
    List<String> decodeList(Object? raw) {
      if (raw is String && raw.isNotEmpty) {
        try {
          final decoded = jsonDecode(raw);
          if (decoded is List) {
            return decoded.map((e) => e.toString()).toList(growable: false);
          }
        } catch (_) {}
      }
      return const [];
    }

    return AiSkill(
      slug: map['slug'] as String,
      name: map['name'] as String,
      description: map['description'] as String? ?? '',
      instructions: map['instructions'] as String? ?? '',
      rawMarkdown: map['rawMarkdown'] as String? ?? '',
      triggers: decodeList(map['triggers']),
      tags: decodeList(map['tags']),
      sourceUrl: map['sourceUrl'] as String?,
      isBuiltIn: (map['isBuiltIn'] as int? ?? 0) == 1,
      enabled: (map['enabled'] as int? ?? 1) == 1,
      autoActivate: (map['autoActivate'] as int? ?? 1) == 1,
      updatedAt: (map['updatedAt'] as num?)?.toInt() ?? 0,
    );
  }
}
