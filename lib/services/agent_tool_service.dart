import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:http/http.dart' as http;

import '../models/ai_skill.dart';
import '../platform/ssrf_guard.dart';
import 'skill_discovery_service.dart';
import 'skill_service.dart';

/// Parsed tool invocation emitted by an LLM via Alpha's portable tool protocol.
class AgentToolCall {
  final String tool;
  final Map<String, dynamic> args;

  const AgentToolCall({required this.tool, required this.args});
}

/// Pending skill installation passed to the UI confirmation card before saving.
class PendingSkillInstall {
  final String slug;
  final String name;
  final String description;
  final String sourceUrl;
  final String rawMarkdown;

  const PendingSkillInstall({
    required this.slug,
    required this.name,
    required this.description,
    required this.sourceUrl,
    required this.rawMarkdown,
  });
}

/// Executes lightweight portable agent tools (`web_search`, `fetch_url`,
/// `search_skills`, `install_skill`) for any BYOK provider with strict SSRF and
/// user-confirmation guardrails.
class AgentToolService {
  static const String callStart = '<<<ALPHA_TOOL_CALL';
  static const String callEnd = 'ALPHA_TOOL_CALL>>>';
  static const int maxToolRounds = 3;
  static const int maxFetchedChars = 6000;
  static const int maxRedirects = 3;

  final SkillService _skillService;
  final SkillDiscoveryService _discoveryService;
  final http.Client? _injectedClient;
  final Future<bool> Function(String url)? _urlSafetyCheck;

  AgentToolService({
    SkillService? skillService,
    SkillDiscoveryService? discoveryService,
    http.Client? httpClient,
    Future<bool> Function(String url)? urlSafetyCheck,
  }) : _skillService = skillService ?? SkillService(),
       _discoveryService = discoveryService ?? SkillDiscoveryService(),
       _injectedClient = httpClient,
       _urlSafetyCheck = urlSafetyCheck;

  /// Compact system instruction appended only when Web Search or `find-skills` is active.
  static String buildToolPromptInstruction({
    required bool allowWebTools,
    required bool allowSkillTools,
  }) {
    final tools = <String>[
      if (allowWebTools) ...[
        '- `web_search`: `{"tool":"web_search","args":{"query":"..."}}` — Search live web results.',
        '- `fetch_url`: `{"tool":"fetch_url","args":{"url":"https://..."}}` — Fetch readable text from a public URL.',
      ],
      if (allowSkillTools) ...[
        '- `search_skills`: `{"tool":"search_skills","args":{"query":"..."}}` — Search curated catalog & GitHub repos for skills.',
        '- `install_skill`: `{"tool":"install_skill","args":{"url":"https://github.com/owner/repo","slug":"optional"}}` — Download a real SKILL.md and ask the user for confirmation before saving.',
      ],
    ];
    if (tools.isEmpty) return '';
    return '''
AVAILABLE ALPHA TOOLS:
${tools.join('\n')}

When you need real-time data or want to find/install a real skill, emit ONE JSON call wrapped strictly between `$callStart` and `$callEnd`, then stop and wait for Alpha to return the result. Do NOT fabricate tool outputs or claim a skill was installed without calling `install_skill`.
Example:
$callStart {"tool":"search_skills","args":{"query":"graphify"}} $callEnd''';
  }

  /// Extracts the first valid [AgentToolCall] block from [assistantText], or null.
  static AgentToolCall? extractToolCall(String assistantText) {
    final startIdx = assistantText.indexOf(callStart);
    if (startIdx < 0) return null;
    final bodyStart = startIdx + callStart.length;
    final endIdx = assistantText.indexOf(callEnd, bodyStart);
    if (endIdx < 0) return null;

    final rawJson = assistantText.substring(bodyStart, endIdx).trim();
    if (rawJson.isEmpty) return null;
    try {
      final decoded = jsonDecode(rawJson);
      if (decoded is! Map) return null;
      final tool = (decoded['tool'] ?? '').toString().trim();
      if (tool.isEmpty) return null;
      final rawArgs = decoded['args'];
      final args = rawArgs is Map
          ? Map<String, dynamic>.from(rawArgs)
          : <String, dynamic>{};
      return AgentToolCall(tool: tool, args: args);
    } catch (_) {
      return null;
    }
  }

  /// Removes tool-call markers from visible assistant text.
  static String stripToolCallBlocks(String text) {
    final pattern = RegExp(
      '${RegExp.escape(callStart)}.*?${RegExp.escape(callEnd)}',
      dotAll: true,
    );
    return text.replaceAll(pattern, '').trim();
  }

  /// Rejects non-HTTP(S), localhost, non-canonical IPv4, IPv6 private/link-local,
  /// and IPv4-mapped internal addresses.
  static bool isSafePublicUrl(String rawUrl) =>
      SsrfGuard.isSafePublicUrlSync(rawUrl);

  /// Performs a GET request with `followRedirects = false`, validating every
  /// hop against SSRF rules (DNS + IP ranges) up to [maxRedirects] hops.
  static Future<http.Response> fetchPublicUrlSafely(
    http.Client client,
    String rawUrl, {
    Map<String, String>? headers,
    Duration timeout = const Duration(seconds: 12),
    Future<bool> Function(String url)? urlSafetyCheck,
  }) async {
    final check = urlSafetyCheck ?? SsrfGuard.isSafePublicUrlResolved;
    var currentUri = Uri.parse(rawUrl.trim());

    for (var hop = 0; hop <= maxRedirects; hop++) {
      final allowed = await check(currentUri.toString());
      if (!allowed) {
        throw StateError('Blocked unsafe or non-public URL "$currentUri".');
      }

      final request = http.Request('GET', currentUri)..followRedirects = false;
      if (headers != null) request.headers.addAll(headers);
      final streamed = await client.send(request).timeout(timeout);
      final response = await http.Response.fromStream(streamed).timeout(timeout);

      final isRedirect =
          response.statusCode == 301 ||
          response.statusCode == 302 ||
          response.statusCode == 303 ||
          response.statusCode == 307 ||
          response.statusCode == 308;
      if (!isRedirect) {
        return response;
      }

      final location = response.headers['location']?.trim() ?? '';
      if (location.isEmpty) {
        throw StateError('Redirect missing Location header.');
      }
      if (hop == maxRedirects) {
        throw StateError('Too many redirects (max $maxRedirects).');
      }
      currentUri = currentUri.resolve(location);
    }

    throw StateError('Too many redirects (max $maxRedirects).');
  }

  /// Converts HTML into readable plain text truncated to [maxFetchedChars].
  static String htmlToReadableText(String raw) {
    var cleaned = raw
        .replaceAll(RegExp(r'<script[^>]*>.*?</script>', caseSensitive: false, dotAll: true), ' ')
        .replaceAll(RegExp(r'<style[^>]*>.*?</style>', caseSensitive: false, dotAll: true), ' ')
        .replaceAll(RegExp(r'<!--.*?-->', dotAll: true), ' ')
        .replaceAll(RegExp(r'<[^>]+>'), ' ');
    cleaned = cleaned
        .replaceAll('&amp;', '&')
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('&quot;', '"')
        .replaceAll('&#39;', "'")
        .replaceAll('&nbsp;', ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (cleaned.length > maxFetchedChars) {
      return '${cleaned.substring(0, maxFetchedChars)}...';
    }
    return cleaned;
  }

  Future<String> executeToolCall(
    AgentToolCall call, {
    required Future<bool> Function(PendingSkillInstall pending) onConfirmInstall,
    void Function(String statusLabel)? onStatus,
    bool isVi = true,
  }) async {
    switch (call.tool) {
      case 'web_search':
        final query = (call.args['query'] ?? '').toString().trim();
        if (query.isEmpty) return 'Error: missing search query.';
        onStatus?.call(
          isVi ? 'Đang tìm trên web: $query' : 'Searching web: $query',
        );
        return _executeWebSearch(query);

      case 'fetch_url':
        final url = (call.args['url'] ?? '').toString().trim();
        onStatus?.call(isVi ? 'Đang đọc trang: $url' : 'Fetching URL: $url');
        return _executeFetchUrl(url);

      case 'search_skills':
        final query = (call.args['query'] ?? '').toString().trim();
        onStatus?.call(
          isVi
              ? 'Đang tìm skills trên GitHub: $query'
              : 'Searching skills on GitHub: $query',
        );
        return _executeSearchSkills(query);

      case 'install_skill':
        final url = (call.args['url'] ?? '').toString().trim();
        final fallbackSlug = call.args['slug']?.toString().trim();
        onStatus?.call(
          isVi ? 'Đang tải SKILL.md để xác nhận...' : 'Downloading SKILL.md...',
        );
        return _executeInstallSkill(
          url: url,
          fallbackSlug: fallbackSlug,
          onConfirmInstall: onConfirmInstall,
        );

      default:
        return 'Error: unknown tool "${call.tool}".';
    }
  }

  Future<String> _executeWebSearch(String query) async {
    if (kIsWeb && _injectedClient == null) {
      return 'Note: Direct client-side web search is blocked by browser CORS policies. Enable a native web-search model (Gemini / OpenAI / OpenRouter :online) or use Alpha desktop/mobile.';
    }
    final client = _injectedClient ?? http.Client();
    final ownsClient = _injectedClient == null;
    try {
      final uri = Uri.parse(
        'https://lite.duckduckgo.com/lite/?q=${Uri.encodeQueryComponent(query)}',
      );
      final response = await client
          .get(
            uri,
            headers: {'User-Agent': 'Alpha-BYOK-App/1.1'},
          )
          .timeout(const Duration(seconds: 12));
      if (response.statusCode != 200) {
        return 'Web search returned HTTP ${response.statusCode}.';
      }
      final linkRegex = RegExp(
        r'<a[^>]+href="([^"]+)"[^>]*class=.?result-link.?[^>]*>(.*?)</a>',
        caseSensitive: false,
        dotAll: true,
      );
      final lines = <String>[];
      for (final match in linkRegex.allMatches(response.body).take(6)) {
        final href = match.group(1) ?? '';
        final title = htmlToReadableText(match.group(2) ?? '');
        if (title.isNotEmpty) {
          lines.add('- $title ($href)');
        }
      }
      if (lines.isNotEmpty) {
        return 'Web search results for "$query":\n${lines.join('\n')}';
      }
      final fallbackText = htmlToReadableText(response.body);
      return fallbackText.isEmpty
          ? 'No web results found for "$query".'
          : 'Web results snippet for "$query":\n${fallbackText.substring(0, fallbackText.length.clamp(0, 1800))}';
    } catch (e) {
      return 'Web search failed: $e';
    } finally {
      if (ownsClient) client.close();
    }
  }

  Future<String> _executeFetchUrl(String url) async {
    if (!isSafePublicUrl(url)) {
      return 'Error: blocked unsafe or non-public URL "$url".';
    }
    final client = _injectedClient ?? http.Client();
    final ownsClient = _injectedClient == null;
    try {
      final res = await fetchPublicUrlSafely(
        client,
        url,
        headers: {'User-Agent': 'Alpha-BYOK-App/1.1'},
        urlSafetyCheck: _urlSafetyCheck,
      );
      if (res.statusCode != 200) {
        return 'Error: HTTP ${res.statusCode} fetching $url';
      }
      return htmlToReadableText(res.body);
    } on StateError catch (e) {
      return 'Error: ${e.message}';
    } catch (e) {
      return 'Error fetching URL: $e';
    } finally {
      if (ownsClient) client.close();
    }
  }

  Future<String> _executeSearchSkills(String query) async {
    final hits = await _discoveryService.searchSkills(query);
    if (hits.isEmpty) return 'No skills found for "$query".';
    final lines = hits.take(8).map((c) {
      final stars = c.stars != null ? ' • ★${c.stars}' : '';
      final url = c.rawSkillUrl ?? 'curated:${c.slug}';
      return '- ${c.name} (slug: ${c.slug}$stars) — ${c.description} [url: $url]';
    });
    return 'Skill search results for "$query":\n${lines.join('\n')}';
  }

  Future<String> _executeInstallSkill({
    required String url,
    String? fallbackSlug,
    required Future<bool> Function(PendingSkillInstall pending) onConfirmInstall,
  }) async {
    if (url.isEmpty) return 'Error: missing skill url.';
    String rawMarkdown;
    String resolvedSource = url;

    if (url.startsWith('curated:')) {
      final slug = url.substring('curated:'.length).trim();
      final hit = SkillDiscoveryService.curatedCatalog.where(
        (c) => c.slug == slug,
      );
      if (hit.isEmpty || hit.first.inlineMarkdown == null) {
        return 'Error: curated skill "$slug" not found.';
      }
      rawMarkdown = hit.first.inlineMarkdown!;
      resolvedSource = 'curated:$slug';
    } else {
      final allowed = await (_urlSafetyCheck ?? SsrfGuard.isSafePublicUrlResolved)(
        url,
      );
      if (!allowed) {
        return 'Error: blocked unsafe URL "$url".';
      }
      try {
        rawMarkdown = await _discoveryService.fetchSkillMarkdownFromUrl(
          url,
          fallbackName: fallbackSlug,
          urlSafetyCheck: _urlSafetyCheck,
        );
      } catch (e) {
        return 'Error downloading skill: $e';
      }
    }

    final parsed = AiSkill.parseSkillMarkdown(
      rawMarkdown,
      fallbackSlug: fallbackSlug,
      sourceUrl: resolvedSource,
    );
    final approved = await onConfirmInstall(
      PendingSkillInstall(
        slug: parsed.slug,
        name: parsed.name,
        description: parsed.description,
        sourceUrl: resolvedSource,
        rawMarkdown: rawMarkdown,
      ),
    );

    if (!approved) {
      return 'User cancelled installing skill "${parsed.name}".';
    }

    final installed = await _skillService.installFromMarkdown(
      rawMarkdown,
      fallbackSlug: fallbackSlug,
      sourceUrl: resolvedSource,
    );
    return 'Successfully installed skill "/${installed.slug}" (${installed.name}) into SQLite.';
  }
}
