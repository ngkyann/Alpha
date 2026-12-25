import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../core/constants.dart';
import '../models/ai_generation_config.dart';
import '../models/chat_message.dart';
import '../models/conversation.dart';
import 'ai_client.dart';
import 'ai_exceptions.dart';
import 'context_compression_service.dart';

/// Generates concise conversation topic titles by compressing the full
/// conversation context first, gated by a 10-prompt cooldown per conversation.
class TopicTitleService {
  static const int promptCooldown = 10;
  static const int maxTitleLength = 48;
  static const int maxCompressedSummaryChars = 900;
  static const int aiCompressionThresholdChars = 900;
  static const int _maxTrackedConversations = 300;

  static int countUserPrompts(List<ChatMessage> messages) {
    var count = 0;
    for (final m in messages) {
      if (m.role == ChatRole.user) count++;
    }
    return count;
  }

  Future<Map<String, int>> _loadMap() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(PreferenceKeys.topicRetitleCounts);
    if (raw == null || raw.isEmpty) return {};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return {};
      final result = <String, int>{};
      decoded.forEach((key, value) {
        if (value is num) {
          result[key.toString()] = value.toInt();
        }
      });
      return result;
    } catch (_) {
      return {};
    }
  }

  Future<void> _saveMap(Map<String, int> map) async {
    if (map.length > _maxTrackedConversations) {
      final keysToDrop =
          map.keys.take(map.length - _maxTrackedConversations).toList();
      for (final k in keysToDrop) {
        map.remove(k);
      }
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(PreferenceKeys.topicRetitleCounts, jsonEncode(map));
  }

  Future<int?> getLastRetitlePromptCount(String conversationId) async {
    final map = await _loadMap();
    return map[conversationId];
  }

  /// Returns `0` when retitling is allowed, otherwise the number of additional
  /// user prompts required before the next AI title regeneration.
  Future<int> remainingPromptsUntilRetitle({
    required String conversationId,
    required int userPromptCount,
  }) async {
    if (userPromptCount <= 0) return 1;
    final last = await getLastRetitlePromptCount(conversationId);
    if (last == null) return 0;
    final nextAllowed = last + promptCooldown;
    return userPromptCount >= nextAllowed ? 0 : (nextAllowed - userPromptCount);
  }

  Future<void> markRetitled({
    required String conversationId,
    required int userPromptCount,
  }) async {
    final map = await _loadMap();
    // Move updated key to the end so eviction behaves as true LRU.
    map.remove(conversationId);
    map[conversationId] = userPromptCount;
    await _saveMap(map);
  }

  /// Builds a concise digest covering the full conversation (used when falling
  /// back from AI compression or for small chats).
  static String buildCompactContext(
    List<ChatMessage> messages, {
    String? existingSummary,
  }) {
    final lines = <String>[];
    final prev = existingSummary?.trim() ?? '';
    if (prev.isNotEmpty) {
      lines.add(
        prev.length <= 360 ? prev : '${prev.substring(0, 360)}...',
      );
    }

    final nonEmpty = messages
        .where((m) => !AiErrorPayload.isErrorContent(m.content))
        .map((m) => (
          role: m.role,
          text: m.content.trim().replaceAll(RegExp(r'\s+'), ' '),
        ))
        .where((e) => e.text.isNotEmpty)
        .toList();

    final selected = nonEmpty.length <= 8
        ? nonEmpty
        : [
            ...nonEmpty.take(3),
            ...nonEmpty.skip(nonEmpty.length - 5),
          ];

    for (final item in selected) {
      final clipped = item.text.length <= 160
          ? item.text
          : '${item.text.substring(0, 160)}...';
      lines.add('${item.role == ChatRole.user ? "User" : "AI"}: $clipped');
    }

    final joined = lines.join('\n');
    if (joined.length <= maxCompressedSummaryChars) return joined;
    return '${joined.substring(0, maxCompressedSummaryChars)}...';
  }

  /// Strips `<think>` blocks, quotes, markdown prefixes, generic filler
  /// phrases, and caps length.
  static String sanitizeTitle(String raw) {
    final withoutThink = raw
        .replaceAll(
          RegExp(r'<think>.*?</think>', caseSensitive: false, dotAll: true),
          '',
        )
        .replaceAll(
          RegExp(r'<think>.*$', caseSensitive: false, dotAll: true),
          '',
        );
    final lines = withoutThink
        .split(RegExp(r'[\r\n]+'))
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toList();
    if (lines.isEmpty) return '';

    var cleaned = lines.first;
    cleaned = cleaned.replaceFirst(RegExp(r'^[#*\-•\d.)\s]+'), '');
    cleaned = cleaned.replaceAll(
      RegExp(r'^[`"' "'" r'“”]+|[`"' "'" r'“”.,;:!?]+$'),
      '',
    );
    cleaned = cleaned.replaceAll(
      RegExp(
        r'^(title|topic|chủ đề|tiêu đề|cuộc trò chuyện về|thảo luận về|discussion about|chat about)\s*:?\s*',
        caseSensitive: false,
      ),
      '',
    );
    cleaned = cleaned.replaceAll(
      RegExp(r'^[`"' "'" r'“”]+|[`"' "'" r'“”.,;:!?]+$'),
      '',
    );
    cleaned = cleaned.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (cleaned.length <= maxTitleLength) return cleaned;
    return '${cleaned.substring(0, maxTitleLength - 3).trimRight()}...';
  }

  /// Compresses the conversation context first via [ContextCompressionService]
  /// (using AI compression when the chat is long, with deterministic fallback),
  /// then requests a sharp 3–7 word title from the compressed digest.
  Future<String> generateTitle({
    required List<ChatMessage> messages,
    required AiClient client,
    required bool isVi,
    Conversation? conversation,
    ContextCompressionService? compressionService,
  }) async {
    final totalChars = messages.fold<int>(0, (sum, m) => sum + m.content.length);
    if (totalChars == 0 && !(conversation?.hasCompressedContext ?? false)) {
      return '';
    }

    final shouldAiCompress =
        messages.length > 6 || totalChars > aiCompressionThresholdChars;

    String compressedDigest;
    final cleanMessages = messages
        .where((m) => !AiErrorPayload.isErrorContent(m.content))
        .toList(growable: false);
    final sampledMessages = cleanMessages.length <= 16
        ? cleanMessages
        : [
            ...cleanMessages.take(4),
            ...cleanMessages.skip(cleanMessages.length - 12),
          ];

    if (compressionService != null && conversation != null) {
      compressedDigest = await compressionService.buildBranchSummary(
        source: conversation,
        priorMessages: sampledMessages,
        aiSummarizer: shouldAiCompress
            ? (prompt) => _collectStream(
                client,
                prompt: prompt.length <= 4000
                    ? prompt
                    : '${prompt.substring(0, 4000)}...',
                systemPrompt: isVi
                    ? 'Tóm tắt ngắn gọn mục tiêu chính và các chủ đề xuyên suốt của hội thoại trong tối đa 4 gạch đầu dòng súc tích.'
                    : 'Summarize the core goal and recurring topics of this conversation in at most 4 concise bullet points.',
                maxOutputTokens: 256,
              )
            : null,
      );
      if (compressedDigest.length > maxCompressedSummaryChars) {
        compressedDigest =
            '${compressedDigest.substring(0, maxCompressedSummaryChars)}...';
      }
    } else if (shouldAiCompress) {
      final rawContext = buildCompactContext(
        sampledMessages,
        existingSummary: conversation?.contextSummary,
      );
      try {
        final summary = await _collectStream(
          client,
          prompt: rawContext,
          systemPrompt: isVi
              ? 'Tóm tắt mục tiêu chính và các chủ đề trọng tâm của đoạn hội thoại sau thành tối đa 4 gạch đầu dòng ngắn gọn.'
              : 'Summarize the core goal and main topics of this conversation in at most 4 short bullet points.',
          maxOutputTokens: 256,
        );
        compressedDigest = summary.trim().isNotEmpty ? summary.trim() : rawContext;
      } catch (_) {
        compressedDigest = rawContext;
      }
    } else {
      compressedDigest = buildCompactContext(
        sampledMessages,
        existingSummary: conversation?.contextSummary,
      );
    }

    if (compressedDigest.trim().isEmpty) return '';

    final titleSystemPrompt = isVi
        ? 'Từ bản tóm tắt ngữ cảnh dưới đây, hãy đặt MỘT tiêu đề chủ đề thật chính xác, ngắn gọn (3 đến 7 từ) nêu bật mục tiêu chính của cuộc trò chuyện. Không mở đầu bằng "Cuộc trò chuyện về" hay "Chủ đề:". Chỉ trả về đúng tiêu đề, không dấu ngoặc kép, không dấu chấm cuối.'
        : 'Based on the compressed context summary below, write ONE sharp, accurate topic title (3 to 7 words) capturing the main goal of the conversation. Do not start with "Chat about" or "Title:". Output ONLY the title with no quotes or trailing period.';

    final rawTitle = await _collectStream(
      client,
      prompt: compressedDigest,
      systemPrompt: titleSystemPrompt,
      maxOutputTokens: 96,
    );

    return sanitizeTitle(rawTitle);
  }

  Future<String> _collectStream(
    AiClient client, {
    required String prompt,
    required String systemPrompt,
    required int maxOutputTokens,
  }) async {
    final buffer = StringBuffer();
    await for (final chunk in client.sendStream(
      [ChatMessage(role: ChatRole.user, content: prompt)],
      systemPrompt: systemPrompt,
      generationConfig: AiGenerationConfig(
        preset: AiGenerationPreset.precise,
        temperature: 0.2,
        maxOutputTokens: maxOutputTokens,
      ),
    )) {
      buffer.write(chunk);
      if (buffer.length > maxCompressedSummaryChars) break;
    }
    return buffer.toString();
  }
}
