import 'dart:async';

import 'package:googleai_dart/googleai_dart.dart' hide File;

import '../core/constants.dart';
import '../models/ai_generation_config.dart';
import '../models/ai_provider_preset.dart';
import '../models/chat_message.dart';
import '../services/attachment/attachment_payload_cache.dart';
import '../services/attachment/file_extractor.dart';
import 'ai_client.dart';
import 'ai_exceptions.dart';

export 'ai_exceptions.dart' show AiRequestTimeoutException;

class GoogleAiClient implements AiClient {
  final String apiKey;
  final String model;
  final Duration? firstChunkTimeout;
  final FileExtractor _fileExtractor;
  static const Duration idleTimeout = AiConstants.idleTimeout;

  GoogleAiClient({
    required this.apiKey,
    this.model = AiConstants.defaultGeminiModel,
    this.firstChunkTimeout,
    FileExtractor? fileExtractor,
  }) : _fileExtractor = fileExtractor ?? FileExtractor();

  Future<Content?> _buildContent(ChatMessage message) async {
    final parts = <Part>[];
    for (final attachment in message.attachments) {
      if (attachment.path.trim().isEmpty &&
          (attachment.inlineData == null || attachment.inlineData!.isEmpty)) {
        throw Exception('Không có đường dẫn của tệp "${attachment.name}".');
      }

      final extracted = await AttachmentPayloadCache.extract(
        attachment,
        _fileExtractor,
      );

      if (extracted.isImage || extracted.isPdf) {
        if (!extracted.hasBytes) {
          throw Exception('Không đọc được dữ liệu tệp "${attachment.name}".');
        }

        parts.add(Part.bytes(extracted.bytes!, extracted.mimeType));
      } else if (extracted.hasText) {
        parts.add(
          Part.text(
            '[Nội dung tệp: ${extracted.fileName}]\n'
            '${extracted.text}',
          ),
        );

        if (extracted.hasWarning) {
          parts.add(Part.text('[Cảnh báo khi đọc tệp: ${extracted.warning}]'));
        }
      } else if (extracted.hasWarning) {
        parts.add(
          Part.text(
            '[Không trích xuất được nội dung '
            'tệp ${extracted.fileName}: ${extracted.warning}]',
          ),
        );
      }
    }

    if (message.content.trim().isNotEmpty) {
      parts.add(Part.text(message.content));
    }

    if (parts.isEmpty) return null;

    return Content(
      role: message.role == ChatRole.user ? 'user' : 'model',
      parts: parts,
    );
  }

  bool _looksLikeUnsupportedSearchError(Object error) {
    final msg = error.toString().toLowerCase();
    // Never treat auth, quota, rate-limit, server, or timeout errors as unsupported search tools.
    if (msg.contains('api_key_invalid') ||
        msg.contains('api key not valid') ||
        msg.contains('unauthorized') ||
        msg.contains('permission_denied') ||
        msg.contains('unauthenticated') ||
        msg.contains('429') ||
        msg.contains('resource_exhausted') ||
        msg.contains('quota') ||
        msg.contains('rate limit') ||
        msg.contains('500') ||
        msg.contains('503') ||
        msg.contains('timeout') ||
        msg.contains('timed out')) {
      return false;
    }
    return msg.contains('google_search') ||
        msg.contains('googlesearch') ||
        msg.contains('grounding') ||
        msg.contains('search tool') ||
        (msg.contains('tool') && msg.contains('not supported'));
  }

  @override
  Stream<String> sendStream(
    List<ChatMessage> messages, {
    String? systemPrompt,
    AiGenerationConfig? generationConfig,
  }) async* {
    final cfg = generationConfig?.normalized();
    final contents = <Content>[];
    for (final message in messages) {
      final content = await _buildContent(message);
      if (content != null) contents.add(content);
    }

    if (contents.isEmpty) {
      throw Exception('Không có nội dung để gửi đến Gemini.');
    }

    final systemInstruction =
        systemPrompt != null && systemPrompt.trim().isNotEmpty
        ? Content(parts: [Part.text(systemPrompt.trim())])
        : null;

    final useGoogleSearch = cfg?.webSearchMode == true;

    // Own the HTTP client strictly for the lifetime of this stream so sockets
    // are always closed on completion, error, fallback, or race cancellation.
    final client = GoogleAIClient(
      config: GoogleAIConfig(authProvider: ApiKeyProvider(apiKey)),
    );

    Stream<GenerateContentResponse> openStream({required bool withSearch}) {
      return client.models.streamGenerateContent(
        model: model,
        request: GenerateContentRequest(
          contents: contents,
          systemInstruction: systemInstruction,
          tools: withSearch ? const [Tool(googleSearch: GoogleSearch())] : null,
          generationConfig: GenerationConfig(
            temperature: cfg?.temperature,
            topP: cfg?.topP,
            topK: cfg?.topK,
            maxOutputTokens: cfg?.maxOutputTokens,
          ),
        ),
      );
    }

    var searchFallbackUsed = false;
    var responseStream = openStream(withSearch: useGoogleSearch);
    var iterator = StreamIterator<String>(
      responseStream
          .map((response) => response.text)
          .where((text) => text != null && text.isNotEmpty)
          .cast<String>(),
    );

    var receivedFirstChunk = false;
    final deadline = Stopwatch()..start();

    Duration? remainingFirstChunk() {
      if (firstChunkTimeout == null) return null;
      final rem = firstChunkTimeout! - deadline.elapsed;
      return rem > Duration.zero ? rem : const Duration(milliseconds: 1);
    }

    try {
      while (true) {
        final Duration? timeout = receivedFirstChunk
            ? idleTimeout
            : remainingFirstChunk();

        bool hasNext;
        try {
          if (timeout != null) {
            hasNext = await iterator.moveNext().timeout(
              timeout,
              onTimeout: () {
                final isFirstChunk = !receivedFirstChunk;
                throw AiRequestTimeoutException(
                  message: isFirstChunk
                      ? 'Model $model không phản hồi trong '
                            '${timeout.inSeconds} giây.'
                      : 'Model $model không gửi dữ liệu mới trong '
                            '${timeout.inSeconds} giây.',
                  timeout: timeout,
                  providerId: ProviderRegistry.googleId,
                  modelId: model,
                );
              },
            );
          } else {
            hasNext = await iterator.moveNext();
          }
        } catch (error) {
          if (!useGoogleSearch ||
              receivedFirstChunk ||
              searchFallbackUsed ||
              !_looksLikeUnsupportedSearchError(error)) {
            rethrow;
          }
          searchFallbackUsed = true;
          await iterator.cancel();
          deadline
            ..reset()
            ..start();
          responseStream = openStream(withSearch: false);
          iterator = StreamIterator<String>(
            responseStream
                .map((response) => response.text)
                .where((text) => text != null && text.isNotEmpty)
                .cast<String>(),
          );
          continue;
        }

        if (!hasNext) break;
        receivedFirstChunk = true;
        yield iterator.current;
      }
    } finally {
      try {
        await iterator.cancel();
      } finally {
        client.close();
      }
    }
  }
}
