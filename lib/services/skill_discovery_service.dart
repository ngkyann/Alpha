import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/ai_skill.dart';

/// Discoverable skill entry from Alpha's curated open-source catalog or GitHub.
class RemoteSkillCandidate {
  final String slug;
  final String name;
  final String description;
  final String sourceLabel;
  final String? rawSkillUrl;
  final String? inlineMarkdown;
  final int? stars;

  const RemoteSkillCandidate({
    required this.slug,
    required this.name,
    required this.description,
    required this.sourceLabel,
    this.rawSkillUrl,
    this.inlineMarkdown,
    this.stars,
  });
}

/// Discovers and downloads Claude-compatible `SKILL.md` files from curated catalogs & GitHub.
class SkillDiscoveryService {
  final http.Client? _injectedClient;

  SkillDiscoveryService({http.Client? httpClient})
    : _injectedClient = httpClient;

  static const List<RemoteSkillCandidate> curatedCatalog = [
    RemoteSkillCandidate(
      slug: 'code-reviewer',
      name: 'Code Reviewer Pro',
      description:
          'Deep diff & architecture review focusing on correctness, edge cases, and security.',
      sourceLabel: 'Curated (SKILL.md)',
      inlineMarkdown: '''---
name: code-reviewer
description: Senior code review focused on correctness, security, and maintainability.
triggers: ["review code", "kiểm tra code", "audit code", "refactor"]
tags: ["code-review", "quality", "security"]
---
# Code Reviewer Protocol
1. Check correctness bugs, race conditions, and null/resource leaks before style nitpicks.
2. Flag security issues (injection, hardcoded secrets, unsafe deserialization).
3. Suggest concrete minimal patches rather than vague advice.''',
    ),
    RemoteSkillCandidate(
      slug: 'flutter-cross-platform',
      name: 'Flutter Multi-Platform Expert',
      description:
          'Cross-platform Flutter patterns across Android, iOS, Web, Windows, and Linux.',
      sourceLabel: 'Curated (SKILL.md)',
      inlineMarkdown: '''---
name: flutter-cross-platform
description: Best practices for Flutter Web, Mobile, and Desktop conditional IO and responsive UI.
triggers: ["flutter", "widget", "responsive", "dart", "đa nền tảng"]
tags: ["flutter", "dart", "ui"]
---
# Flutter Multi-Platform Guidelines
1. Never import `dart:io` in shared UI; isolate IO vs Web via conditional exports.
2. Support compact (<600px), medium (600-1024px), and expanded (>=1024px) breakpoints.
3. Always provide widget tests alongside layout changes.''',
    ),
    RemoteSkillCandidate(
      slug: 'prompt-engineer',
      name: 'Prompt Optimizer',
      description:
          'Transforms rough user goals into crisp structured prompts with examples and constraints.',
      sourceLabel: 'Curated (SKILL.md)',
      inlineMarkdown: '''---
name: prompt-engineer
description: Sharpens prompts into high-signal structured instructions with lower token waste.
triggers: ["tối ưu prompt", "viết prompt", "improve prompt"]
tags: ["prompting", "efficiency"]
---
# Prompt Optimization Rules
1. Eliminate filler words while preserving strict output format requirements.
2. Separate System Role, Context, Task, and Output Schema clearly.
3. Recommend the lowest-cost model tier capable of satisfying the constraints.''',
    ),
    RemoteSkillCandidate(
      slug: 'test-driven-builder',
      name: 'TDD & Verification Loop',
      description:
          'Guides Plan -> Code -> Test -> Audit against Plan -> Repeat engineering workflow.',
      sourceLabel: 'Curated (SKILL.md)',
      inlineMarkdown: '''---
name: test-driven-builder
description: Enforces plan-first, test-verified iterative delivery.
triggers: ["tdd", "viết test", "unit test", "widget test", "kiểm thử"]
tags: ["testing", "quality"]
---
# Test-Driven Iteration Protocol
1. Define testable acceptance criteria before editing implementation files.
2. Cover happy path, boundary conditions, and error recovery paths.
3. Re-audit test results directly against the plan before moving forward.''',
    ),
  ];

  /// Searches both the curated catalog and GitHub repositories for `SKILL.md` skills.
  Future<List<RemoteSkillCandidate>> searchSkills(String query) async {
    final clean = query.trim().toLowerCase();
    final results = <RemoteSkillCandidate>[];
    final seenSlugs = <String>{};

    for (final item in curatedCatalog) {
      if (clean.isEmpty ||
          item.name.toLowerCase().contains(clean) ||
          item.description.toLowerCase().contains(clean) ||
          item.slug.contains(clean)) {
        if (seenSlugs.add(item.slug)) results.add(item);
      }
    }

    if (clean.isEmpty) return results;

    final client = _injectedClient ?? http.Client();
    final ownsClient = _injectedClient == null;
    try {
      final searchQuery = Uri.encodeQueryComponent('$clean SKILL.md');
      final uri = Uri.parse(
        'https://api.github.com/search/repositories?q=$searchQuery&per_page=8&sort=stars',
      );
      final response = await client
          .get(
            uri,
            headers: {
              'Accept': 'application/vnd.github+json',
              'User-Agent': 'Alpha-BYOK-App',
            },
          )
          .timeout(const Duration(seconds: 12));

      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body) as Map<String, dynamic>;
        final items = decoded['items'] as List<dynamic>? ?? const [];
        for (final raw in items) {
          if (raw is! Map) continue;
          final fullName = (raw['full_name'] ?? '').toString();
          final name = (raw['name'] ?? fullName).toString();
          final defaultBranch = (raw['default_branch'] ?? 'main').toString();
          if (fullName.isEmpty) continue;

          final slug = AiSkill.slugify(name);
          if (!seenSlugs.add(slug)) continue;

          results.add(
            RemoteSkillCandidate(
              slug: slug,
              name: name,
              description:
                  (raw['description'] ?? 'GitHub repository skill').toString(),
              sourceLabel: 'GitHub • $fullName',
              rawSkillUrl:
                  'https://raw.githubusercontent.com/$fullName/$defaultBranch/SKILL.md',
              stars: (raw['stargazers_count'] as num?)?.toInt(),
            ),
          );
        }
      }
    } catch (_) {
      // Network/rate-limit errors still return curated catalog matches gracefully.
    } finally {
      if (ownsClient) client.close();
    }

    return results;
  }

  /// Resolves a remote candidate or arbitrary GitHub/raw URL into `SKILL.md` text.
  Future<String> fetchCandidateMarkdown(RemoteSkillCandidate candidate) async {
    if (candidate.inlineMarkdown != null &&
        candidate.inlineMarkdown!.trim().isNotEmpty) {
      return candidate.inlineMarkdown!;
    }
    if (candidate.rawSkillUrl == null || candidate.rawSkillUrl!.isEmpty) {
      throw Exception('Skill candidate has no downloadable URL.');
    }
    return fetchSkillMarkdownFromUrl(candidate.rawSkillUrl!);
  }

  Future<String> fetchSkillMarkdownFromUrl(String rawUrl) async {
    final normalized = normalizeGitHubUrl(rawUrl);
    final client = _injectedClient ?? http.Client();
    final ownsClient = _injectedClient == null;

    try {
      final response = await client
          .get(Uri.parse(normalized))
          .timeout(const Duration(seconds: 15));
      if (response.statusCode == 200 && response.body.trim().isNotEmpty) {
        return response.body;
      }

      // If user pasted a GitHub repo root URL, try common SKILL.md paths.
      if (normalized.endsWith('/SKILL.md')) {
        final alt = normalized.replaceFirst('/SKILL.md', '/.claude/skills/SKILL.md');
        final altRes = await client
            .get(Uri.parse(alt))
            .timeout(const Duration(seconds: 10));
        if (altRes.statusCode == 200 && altRes.body.trim().isNotEmpty) {
          return altRes.body;
        }
      }

      throw Exception(
        'Không tải được SKILL.md (HTTP ${response.statusCode}) từ $normalized',
      );
    } finally {
      if (ownsClient) client.close();
    }
  }

  static String normalizeGitHubUrl(String input) {
    final trimmed = input.trim();
    if (trimmed.isEmpty) return trimmed;

    // Convert github.com/owner/repo/blob/branch/path -> raw.githubusercontent.com
    final blobRegex = RegExp(
      r'^https?://github\.com/([^/]+/[^/]+)/blob/(.+)$',
    );
    final blobMatch = blobRegex.firstMatch(trimmed);
    if (blobMatch != null) {
      return 'https://raw.githubusercontent.com/${blobMatch.group(1)}/${blobMatch.group(2)}';
    }

    // Convert github.com/owner/repo -> raw.githubusercontent.com/owner/repo/main/SKILL.md
    final repoRegex = RegExp(r'^https?://github\.com/([^/]+/[^/]+)/?$');
    final repoMatch = repoRegex.firstMatch(trimmed);
    if (repoMatch != null) {
      return 'https://raw.githubusercontent.com/${repoMatch.group(1)}/main/SKILL.md';
    }

    return trimmed;
  }
}
