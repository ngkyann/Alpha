import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/ai_skill.dart';
import 'agent_tool_service.dart';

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
      slug: 'spec-kit',
      name: 'spec-kit',
      description:
          'Structured specification-driven workflow (Specify -> Plan -> Tasks -> Verify).',
      sourceLabel: 'Curated (SKILL.md)',
      inlineMarkdown: '''---
name: spec-kit
description: Structured specification-driven workflow (Specify -> Plan -> Tasks -> Verify).
triggers: ["spec", "specification", "architecture", "roadmap", "thiết kế", "kế hoạch", "đặc tả"]
tags: ["planning", "architecture", "spec-kit"]
---
# Spec-Kit Structured Engineering Workflow
When this skill is active:
1. Clarify the exact goal, constraints, and non-goals first.
2. Break the solution into explicit sections: **Specification**, **Architecture & Data Flow**, **Actionable Tasks**, and **Acceptance & Test Criteria**.
3. Surface edge cases, platform differences, and verification steps explicitly before writing implementation details.''',
    ),
    RemoteSkillCandidate(
      slug: 'ai-memory',
      name: 'ai-memory',
      description: 'Persistent cross-session memory extraction and recall.',
      sourceLabel: 'Curated (SKILL.md)',
      inlineMarkdown: '''---
name: ai-memory
description: Persistent cross-session memory extraction and recall.
triggers: ["remember", "memory", "nhớ", "ghi nhớ", "preference", "sở thích", "stack của tôi"]
tags: ["memory", "context", "persistence"]
---
# AI Memory Protocol
When this skill is active:
1. Respect and incorporate the recalled long-term user/project memories naturally without repeating them robotically.
2. When the user shares durable facts (tech stack, coding style, project goals, preferences), acknowledge what is worth remembering concisely.
3. Flag any contradiction between current request and stored memory politely.''',
    ),
    RemoteSkillCandidate(
      slug: 'graphiti-context',
      name: 'graphiti-context',
      description:
          'Entity-relationship knowledge graph for tracking projects, tools, and dependencies.',
      sourceLabel: 'Curated (SKILL.md)',
      inlineMarkdown: '''---
name: graphiti-context
description: Entity-relationship knowledge graph for tracking projects, tools, and dependencies.
triggers: ["graph", "graphiti", "relationship", "liên kết", "dependency", "kiến trúc dự án"]
tags: ["knowledge-graph", "graphiti", "context"]
---
# Knowledge Graph Context
When this skill is active:
1. Reason explicitly over entity relationships (Project -> Uses -> Framework, Service -> DependsOn -> Database).
2. Highlight upstream/downstream impact across linked components before recommending changes.
3. Keep naming and entity references consistent across responses.''',
    ),
    RemoteSkillCandidate(
      slug: 'graphify',
      name: 'graphify',
      description:
          'Maps codebases and notes into structured knowledge graphs for clearer reasoning.',
      sourceLabel: 'Curated (SKILL.md)',
      inlineMarkdown: '''---
name: graphify
description: Maps codebases, modules, and concepts into lightweight navigable knowledge graphs.
triggers: ["graphify", "knowledge graph", "sơ đồ phụ thuộc", "code graph"]
tags: ["graphify", "architecture", "mapping"]
---
# Graphify Mapping Protocol
When this skill is active:
1. Identify core nodes (modules, services, data stores, APIs) and directed edges (calls, depends on, transforms).
2. Output compact Mermaid flowcharts or adjacency lists to make coupling obvious.
3. Flag high-fan-in hubs and circular dependencies early.''',
    ),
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

  /// Searches curated catalog and GitHub repositories WITHOUT hardcoding `SKILL.md`
  /// into the query so repositories like `graphify` and `graphiti` surface cleanly.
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
      final searchQuery = Uri.encodeQueryComponent(clean);
      final uri = Uri.parse(
        'https://api.github.com/search/repositories?q=$searchQuery&per_page=10&sort=stars',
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
        final githubHits = <RemoteSkillCandidate>[];
        final seenGitHubRepos = <String>{};
        for (final raw in items) {
          if (raw is! Map) continue;
          final fullName = (raw['full_name'] ?? '').toString();
          final name = (raw['name'] ?? fullName).toString();
          final defaultBranch = (raw['default_branch'] ?? 'main').toString();
          if (fullName.isEmpty) continue;
          if (!seenGitHubRepos.add(fullName.toLowerCase())) continue;

          final slug = AiSkill.slugify(name);

          githubHits.add(
            RemoteSkillCandidate(
              slug: slug,
              name: name,
              description: (raw['description'] ?? 'GitHub repository skill')
                  .toString(),
              sourceLabel: 'GitHub • $fullName',
              rawSkillUrl:
                  'https://raw.githubusercontent.com/$fullName/$defaultBranch/SKILL.md',
              stars: (raw['stargazers_count'] as num?)?.toInt(),
            ),
          );
        }

        // Prioritize exact name match, then substring match, then GitHub stars.
        int matchRank(RemoteSkillCandidate c) {
          final lowerName = c.name.toLowerCase();
          if (lowerName == clean || c.slug == clean) return 0;
          if (lowerName.startsWith(clean)) return 1;
          if (lowerName.contains(clean)) return 2;
          return 3;
        }

        githubHits.sort((a, b) {
          final r = matchRank(a).compareTo(matchRank(b));
          if (r != 0) return r;
          return (b.stars ?? 0).compareTo(a.stars ?? 0);
        });
        results.addAll(githubHits);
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
    return fetchSkillMarkdownFromUrl(
      candidate.rawSkillUrl!,
      fallbackName: candidate.name,
      fallbackDescription: candidate.description,
    );
  }

  Future<String> fetchSkillMarkdownFromUrl(
    String rawUrl, {
    String? fallbackName,
    String? fallbackDescription,
    Future<bool> Function(String url)? urlSafetyCheck,
  }) async {
    final normalized = normalizeGitHubUrl(rawUrl);
    final client = _injectedClient ?? http.Client();
    final ownsClient = _injectedClient == null;

    try {
      final candidateUrls = _buildProbeUrls(normalized);
      int lastStatus = 404;

      for (final url in candidateUrls) {
        final response = await AgentToolService.fetchPublicUrlSafely(
          client,
          url,
          timeout: const Duration(seconds: 12),
          urlSafetyCheck: urlSafetyCheck,
        );
        lastStatus = response.statusCode;
        if (response.statusCode == 200 && response.body.trim().isNotEmpty) {
          final body = response.body.trim();
          // If we fell back to a README.md without YAML frontmatter, wrap it
          // cleanly into a valid SKILL.md document.
          if (url.toLowerCase().endsWith('/readme.md') &&
              !body.startsWith('---')) {
            return _wrapReadmeAsSkillMarkdown(
              readme: body,
              sourceUrl: url,
              fallbackName: fallbackName,
              fallbackDescription: fallbackDescription,
            );
          }
          return body;
        }
      }

      // Check GitHub Contents API for nested `skills/*/SKILL.md` directories.
      final repoParts = _parseRawGitHubRepo(normalized);
      if (repoParts != null) {
        final nestedSkill = await _probeNestedSkillsDir(
          client: client,
          repo: repoParts.$1,
          branch: repoParts.$2,
          urlSafetyCheck: urlSafetyCheck,
        );
        if (nestedSkill != null) return nestedSkill;
      }

      throw Exception(
        'Không tải được SKILL.md (HTTP $lastStatus) từ $normalized',
      );
    } finally {
      if (ownsClient) client.close();
    }
  }

  List<String> _buildProbeUrls(String normalized) {
    final urls = <String>[normalized];
    final parsed = _parseRawGitHubRepo(normalized);
    if (parsed != null) {
      final repo = parsed.$1;
      final branch = parsed.$2;
      final repoName = repo.split('/').last;
      final extras = [
        'https://raw.githubusercontent.com/$repo/$branch/SKILL.md',
        'https://raw.githubusercontent.com/$repo/$branch/.claude/skills/SKILL.md',
        'https://raw.githubusercontent.com/$repo/$branch/skills/$repoName/SKILL.md',
        'https://raw.githubusercontent.com/$repo/$branch/skills/SKILL.md',
        'https://raw.githubusercontent.com/$repo/$branch/README.md',
      ];
      for (final extra in extras) {
        if (!urls.contains(extra)) urls.add(extra);
      }
    }
    return urls;
  }

  (String, String)? _parseRawGitHubRepo(String url) {
    final match = RegExp(
      r'^https://raw\.githubusercontent\.com/([^/]+/[^/]+)/([^/]+)/.+$',
    ).firstMatch(url);
    if (match == null) return null;
    return (match.group(1)!, match.group(2)!);
  }

  Future<String?> _probeNestedSkillsDir({
    required http.Client client,
    required String repo,
    required String branch,
    Future<bool> Function(String url)? urlSafetyCheck,
  }) async {
    try {
      final apiUrl =
          'https://api.github.com/repos/$repo/contents/skills?ref=$branch';
      final res = await AgentToolService.fetchPublicUrlSafely(
        client,
        apiUrl,
        headers: {
          'Accept': 'application/vnd.github+json',
          'User-Agent': 'Alpha-BYOK-App',
        },
        timeout: const Duration(seconds: 8),
        urlSafetyCheck: urlSafetyCheck,
      );
      if (res.statusCode != 200) return null;
      final entries = jsonDecode(res.body);
      if (entries is! List) return null;

      for (final entry in entries.take(5)) {
        if (entry is! Map || entry['type'] != 'dir') continue;
        final dirName = (entry['name'] ?? '').toString();
        if (dirName.isEmpty) continue;
        final nestedUrl =
            'https://raw.githubusercontent.com/$repo/$branch/skills/$dirName/SKILL.md';
        final skillRes = await AgentToolService.fetchPublicUrlSafely(
          client,
          nestedUrl,
          timeout: const Duration(seconds: 8),
          urlSafetyCheck: urlSafetyCheck,
        );
        if (skillRes.statusCode == 200 && skillRes.body.trim().isNotEmpty) {
          return skillRes.body.trim();
        }
      }
    } catch (_) {
      return null;
    }
    return null;
  }

  String _wrapReadmeAsSkillMarkdown({
    required String readme,
    required String sourceUrl,
    String? fallbackName,
    String? fallbackDescription,
  }) {
    final repoParts = _parseRawGitHubRepo(sourceUrl);
    final repoName = repoParts != null
        ? repoParts.$1.split('/').last
        : (fallbackName ?? 'github-skill');
    final slug = AiSkill.slugify(fallbackName ?? repoName);
    final desc = (fallbackDescription ?? 'Imported from GitHub README ($repoName)')
        .replaceAll('\\', '\\\\')
        .replaceAll('\r', ' ')
        .replaceAll('\n', ' ')
        .replaceAll('"', '\\"')
        .trim();
    final clipped = readme.length > 6000
        ? '${readme.substring(0, 6000)}\n\n...(truncated)'
        : readme;
    return '''---
name: $slug
description: "$desc"
triggers: ["$slug"]
tags: ["github", "readme-imported"]
---
# $repoName (Imported from README)
Source: $sourceUrl

$clipped''';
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
