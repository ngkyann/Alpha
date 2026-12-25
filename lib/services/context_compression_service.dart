import 'dart:math' as math;

import '../models/chat_message.dart';
import '../models/conversation.dart';
import 'database_service.dart';

/// Current token/prompt load status relative to the active context budget.
class ContextCompressionStatus {
  final int estimatedTokens;
  final int budgetTokens;
  final int activeUserPrompts;
  final int maxKeepPrompts;
  final bool needsCompressionPrompt;
  final bool isDeclined;
  final bool hasCompressedContext;

  const ContextCompressionStatus({
    required this.estimatedTokens,
    required this.budgetTokens,
    required this.activeUserPrompts,
    required this.maxKeepPrompts,
    required this.needsCompressionPrompt,
    required this.isDeclined,
    required this.hasCompressedContext,
  });

  double get ratio =>
      budgetTokens <= 0 ? 0 : (estimatedTokens / budgetTokens).clamp(0.0, 2.0);

  int get percent => (ratio * 100).round().clamp(0, 200);
}

/// Manages context window tracking, max-10% prompt retention, AI/extractive
/// summarization, and opt-out continuation when context becomes heavy.
class ContextCompressionService {
  static const int defaultContextBudgetTokens = 24000;
  static const double heavyThresholdRatio = 0.78;

  final DatabaseService _db;

  ContextCompressionService({DatabaseService? databaseService})
    : _db = databaseService ?? DatabaseService();

  /// Rough multilingual token estimator (~3.2 chars/token works well for VI + EN + code).
  static int estimateTokensForText(String text) {
    if (text.isEmpty) return 0;
    return (text.length / 3.2).ceil();
  }

  /// Strict rule: user may keep at most 10% of the prompts sent before overflow
  /// (at least 1 when >= 1 prompt was sent).
  static int computeMaxKeepPrompts(int totalUserPrompts) {
    if (totalUserPrompts <= 0) return 0;
    return math.max(1, (totalUserPrompts * 0.10).floor());
  }

  /// Slices [messages] to ONLY the uncompressed window after `compressedUpToMessageId`.
  static List<ChatMessage> activeMessagesForPayload({
    required List<ChatMessage> messages,
    Conversation? conversation,
  }) {
    final boundaryId = conversation?.compressedUpToMessageId;
    if (boundaryId == null || boundaryId.isEmpty) return messages;
    final idx = messages.indexWhere((m) => m.id == boundaryId);
    if (idx < 0) return messages;
    if (idx >= messages.length - 1) return const [];
    return messages.sublist(idx + 1);
  }

  ContextCompressionStatus evaluateLoad({
    required List<ChatMessage> messages,
    Conversation? conversation,
    int? modelContextWindow,
    int systemPromptChars = 1200,
    int pendingInputChars = 0,
  }) {
    final effectiveBudget =
        (modelContextWindow != null && modelContextWindow >= 4096)
        ? modelContextWindow
        : defaultContextBudgetTokens;

    final activeSlice = activeMessagesForPayload(
      messages: messages,
      conversation: conversation,
    );

    var totalChars = systemPromptChars + pendingInputChars;
    if (conversation?.hasCompressedContext == true) {
      totalChars += conversation!.contextSummary!.length;
    }

    var userPromptCount = 0;
    for (final msg in activeSlice) {
      totalChars += msg.content.length;
      for (final att in msg.attachments) {
        totalChars += att.isImage ? 1024 : ((att.size ?? 0) ~/ 4).clamp(0, 80000);
      }
      if (msg.role == ChatRole.user) {
        userPromptCount++;
      }
    }

    final estimatedTokens = (totalChars / 3.2).ceil();
    final maxKeep = computeMaxKeepPrompts(userPromptCount);
    final declined = conversation?.compressionDeclined ?? false;
    final heavy =
        estimatedTokens >= (effectiveBudget * heavyThresholdRatio).round();

    return ContextCompressionStatus(
      estimatedTokens: estimatedTokens,
      budgetTokens: effectiveBudget,
      activeUserPrompts: userPromptCount,
      maxKeepPrompts: maxKeep,
      needsCompressionPrompt: !declined && heavy && userPromptCount >= 2,
      isDeclined: declined,
      hasCompressedContext: conversation?.hasCompressedContext ?? false,
    );
  }

  /// Compresses older messages into [Conversation.contextSummary] while keeping
  /// at most [keepLastPrompts] (clamped to [1 .. 10%]) of the most recent user prompts.
  Future<Conversation> compressConversation({
    required Conversation conversation,
    required List<ChatMessage> messages,
    required int keepLastPrompts,
    Future<String> Function(String prompt)? aiSummarizer,
  }) async {
    final activeSlice = activeMessagesForPayload(
      messages: messages,
      conversation: conversation,
    );
    final userIndices = <int>[];
    for (var i = 0; i < activeSlice.length; i++) {
      if (activeSlice[i].role == ChatRole.user) {
        userIndices.add(i);
      }
    }

    if (userIndices.isEmpty) return conversation;

    final maxKeep = computeMaxKeepPrompts(userIndices.length);
    final int safeKeep = keepLastPrompts.clamp(1, math.max(1, maxKeep)).toInt();

    // Find split index in `activeSlice`: keep everything from the `safeKeep`-th
    // most recent user prompt onward verbatim; summarize everything BEFORE it.
    final startKeepUserOrdinal = math.max(0, userIndices.length - safeKeep);
    final int splitIndexInActive = userIndices[startKeepUserOrdinal];

    if (splitIndexInActive <= 0) {
      // Edge case: everything is within the kept tail, nothing older to compress.
      return conversation;
    }

    final messagesToSummarize = activeSlice.sublist(0, splitIndexInActive);
    final boundaryMessage = messagesToSummarize.last;

    const maxSummaryChars = 12000;
    const maxTranscriptChars = 48000;
    String clipMiddle(String text, int maxLen) {
      if (text.length <= maxLen) return text;
      final headLen = (maxLen * 0.45).floor();
      final tailLen = maxLen - headLen - 32;
      return '${text.substring(0, headLen)}\n... [truncated] ...\n${text.substring(text.length - tailLen)}';
    }

    final transcriptBuffer = StringBuffer();
    if (conversation.hasCompressedContext) {
      final prev = clipMiddle(conversation.contextSummary!.trim(), maxSummaryChars);
      transcriptBuffer.writeln('Previous summary:\n$prev\n');
    }
    for (final m in messagesToSummarize) {
      final speaker = m.role == ChatRole.user ? 'User' : 'Assistant';
      transcriptBuffer.writeln('$speaker: ${m.content.trim()}');
    }
    final boundedTranscript = clipMiddle(
      transcriptBuffer.toString(),
      maxTranscriptChars,
    );

    String summaryText = '';
    if (aiSummarizer != null) {
      try {
        final prompt = '''
Tóm tắt ngắn gọn, súc tích toàn bộ ngữ cảnh hội thoại sau thành gạch đầu dòng các sự kiện, quyết định, mã nguồn/tên file, và yêu cầu quan trọng để AI tiếp tục trả lời chính xác mà không sót dữ kiện:

$boundedTranscript
''';
        summaryText = (await aiSummarizer(prompt)).trim();
      } catch (_) {
        summaryText = '';
      }
    }

    if (summaryText.isEmpty) {
      summaryText = _buildDeterministicSummary(
        previousSummary: conversation.contextSummary,
        messages: messagesToSummarize,
      );
    }

    await _db.updateConversationCompression(
      conversationId: conversation.id,
      contextSummary: summaryText,
      compressedUpToMessageId: boundaryMessage.id,
      compressionDeclined: false,
    );

    return conversation.copyWith(
      contextSummary: summaryText,
      compressedUpToMessageId: boundaryMessage.id,
      compressionDeclined: false,
    );
  }

  /// Summarizes [priorMessages] (before the selected prompt) for an independent
  /// conversation branch. Falls back to deterministic bullet points when no AI
  /// summarizer is supplied or when the summarizer errors.
  Future<String> buildBranchSummary({
    required Conversation source,
    required List<ChatMessage> priorMessages,
    Future<String> Function(String prompt)? aiSummarizer,
  }) async {
    const maxBranchSummaryChars = 2400;
    const maxBranchTranscriptChars = 10000;
    final rawExisting = source.contextSummary?.trim() ?? '';
    final existing = rawExisting.length > maxBranchSummaryChars
        ? rawExisting.substring(rawExisting.length - maxBranchSummaryChars)
        : rawExisting;
    if (priorMessages.isEmpty) return existing;

    final transcriptBuffer = StringBuffer();
    if (existing.isNotEmpty) {
      transcriptBuffer.writeln('Previous summary:\n$existing\n');
    }
    for (final m in priorMessages) {
      final clean = m.content.trim();
      if (clean.isEmpty) continue;
      final remaining = maxBranchTranscriptChars - transcriptBuffer.length;
      if (remaining <= 64) {
        transcriptBuffer.writeln('... [truncated]');
        break;
      }
      final speaker = m.role == ChatRole.user ? 'User' : 'Assistant';
      final body = clean.length > remaining - 24
          ? '${clean.substring(0, remaining - 24)}...'
          : clean;
      transcriptBuffer.writeln('$speaker: $body');
    }

    if (aiSummarizer != null && transcriptBuffer.isNotEmpty) {
      try {
        final prompt = '''
Tóm tắt ngắn gọn ngữ cảnh hội thoại sau thành gạch đầu dòng các dữ kiện, quyết định, tên tệp/mã nguồn và yêu cầu quan trọng để bắt đầu một nhánh chủ đề mới:

${transcriptBuffer.toString()}
''';
        final aiResult = (await aiSummarizer(prompt)).trim();
        if (aiResult.isNotEmpty) return aiResult;
      } catch (_) {
        // Fall back to deterministic summary below so branching stays instant.
      }
    }

    return _buildDeterministicSummary(
      previousSummary: existing.isEmpty ? null : existing,
      messages: priorMessages,
    );
  }

  /// Records that the user declined compression so they can keep chatting immediately.
  Future<Conversation> declineCompression(Conversation conversation) async {
    await _db.updateConversationCompression(
      conversationId: conversation.id,
      contextSummary: conversation.contextSummary,
      compressedUpToMessageId: conversation.compressedUpToMessageId,
      compressionDeclined: true,
    );
    return conversation.copyWith(compressionDeclined: true);
  }

  String _buildDeterministicSummary({
    String? previousSummary,
    required List<ChatMessage> messages,
  }) {
    const maxPrevChars = 6000;
    final bullets = <String>[];
    if (previousSummary != null && previousSummary.trim().isNotEmpty) {
      final prev = previousSummary.trim();
      bullets.add(
        prev.length > maxPrevChars
            ? prev.substring(prev.length - maxPrevChars)
            : prev,
      );
    }
    for (final msg in messages) {
      final clean = msg.content.replaceAll(RegExp(r'\s+'), ' ').trim();
      if (clean.isEmpty) continue;
      final prefix = msg.role == ChatRole.user ? 'User' : 'AI';
      final clipped = clean.length > 220 ? '${clean.substring(0, 220)}...' : clean;
      bullets.add('- $prefix: $clipped');
    }
    // Keep summary compact while preserving chronological milestones.
    if (bullets.length > 24) {
      return [
        ...bullets.take(6),
        '- ... (${bullets.length - 18} lượt trao đổi giữa đã tóm lược)',
        ...bullets.skip(bullets.length - 12),
      ].join('\n');
    }
    return bullets.join('\n');
  }
}
