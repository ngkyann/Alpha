import 'dart:async';

import 'package:googleai_dart/googleai_dart.dart';

import '../core/constants.dart';
import '../models/chat_message.dart';
import '../services/attachment/file_extractor.dart';
import 'ai_client.dart';

class AiRequestTimeoutException implements Exception {
  final String message;
  final Duration timeout;

  const AiRequestTimeoutException({
    required this.message,
    required this.timeout,
  });

  @override
  String toString() => message;
}

class GoogleAiClient implements AiClient {
  final String apiKey;
  final String model;
  final Duration? firstChunkTimeout;
  final FileExtractor _fileExtractor;
  static const Duration idleTimeout = AiConstants.idleTimeout;

  late final GoogleAIClient _client;

  GoogleAiClient({
    required this.apiKey,
    this.model = AiConstants.defaultGeminiModel,
    this.firstChunkTimeout,
    FileExtractor? fileExtractor,
  }) : _fileExtractor = fileExtractor ?? FileExtractor() {
    _client = GoogleAIClient(
      config: GoogleAIConfig(authProvider: ApiKeyProvider(apiKey)),
    );
  }

  Future<Content?> _buildContent(ChatMessage message) async {
    final parts = <Part>[];
    for (final attachment in message.attachments) {
      if (attachment.path.trim().isEmpty) {
        throw Exception('Không có đường dẫn của tệp "${attachment.name}".');
      }

      final extracted = await _fileExtractor.extract(attachment.path);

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

  @override
  Stream<String> sendStream(
    List<ChatMessage> messages, {
    String? systemPrompt,
  }) async* {
    final contents = <Content>[];
    if (systemPrompt != null && systemPrompt.isNotEmpty) {
      contents.add(Content(role: 'user', parts: [Part.text(systemPrompt)]));

      contents.add(
        Content(
          role: 'model',
          parts: [Part.text('Đã hiểu quy tắc ATL. Tôi sẽ tuân thủ.')],
        ),
      );
    }
    for (final message in messages) {
      final content = await _buildContent(message);

      if (content != null) {
        contents.add(content);
      }
    }

    if (contents.isEmpty) {
      throw Exception('Không có nội dung để gửi đến Gemini.');
    }

    final responseStream = _client.models.streamGenerateContent(
      model: model,
      request: GenerateContentRequest(
        contents: contents,
        generationConfig: GenerationConfig(),
      ),
    );

    final textStream = responseStream
        .map((response) => response.text)
        .where((text) => text != null && text.isNotEmpty)
        .cast<String>();

    final iterator = StreamIterator<String>(textStream);

    var receivedFirstChunk = false;

    try {
      while (true) {
        final Duration? timeout = receivedFirstChunk
            ? idleTimeout
            : firstChunkTimeout;

        final bool hasNext;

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
              );
            },
          );
        } else {
          hasNext = await iterator.moveNext();
        }

        if (!hasNext) break;

        receivedFirstChunk = true;

        yield iterator.current;
      }
    } finally {
      await iterator.cancel();
    }
  }
}
