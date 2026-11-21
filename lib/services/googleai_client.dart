import 'dart:async';

import 'package:googleai_dart/googleai_dart.dart';

import '../models/chat_message.dart';
import 'ai_client.dart';

/// Exception timeout riêng, tránh xung đột với googleai_dart.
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

  /// Chỉ Manual mới truyền giá trị này.
  final Duration? firstChunkTimeout;

  /// Áp dụng cho cả Auto và Manual.
  static const Duration idleTimeout = Duration(minutes: 1);

  late final GoogleAIClient _client;

  GoogleAiClient({
    required this.apiKey,
    this.model = 'gemini-3.5-flash-lite',
    this.firstChunkTimeout,
  }) {
    _client = GoogleAIClient(
      config: GoogleAIConfig(
        authProvider: ApiKeyProvider(apiKey),
      ),
    );
  }

  @override
  Stream<String> sendStream(
    List<ChatMessage> messages, {
    String? systemPrompt,
  }) async* {
    final contents = <Content>[];

    if (systemPrompt != null && systemPrompt.isNotEmpty) {
      contents.add(
        Content(
          role: 'user',
          parts: [Part.text(systemPrompt)],
        ),
      );

      contents.add(
        Content(
          role: 'model',
          parts: [
            Part.text('Đã hiểu quy tắc ATL. Tôi sẽ tuân thủ.'),
          ],
        ),
      );
    }

    for (final message in messages) {
      contents.add(
        Content(
          role: message.role == ChatRole.user ? 'user' : 'model',
          parts: [Part.text(message.content)],
        ),
      );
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
        // Manual: 10 giây cho chunk đầu tiên.
        // Auto: không giới hạn thời gian chờ chunk đầu tiên.
        final Duration? timeout =
            receivedFirstChunk ? idleTimeout : firstChunkTimeout;

        final Future<bool> nextChunk = iterator.moveNext();

        final bool hasNext;

        if (timeout != null) {
          hasNext = await nextChunk.timeout(
            timeout,
            onTimeout: () {
              final isFirstChunk = !receivedFirstChunk;

              throw AiRequestTimeoutException(
                message: isFirstChunk
                    ? 'Model $model không phản hồi trong 10 giây.'
                    : 'Model $model không gửi dữ liệu mới trong 60 giây.',
                timeout: timeout,
              );
            },
          );
        } else {
          // Auto vẫn giữ nguyên cơ chế chờ và fallback hiện tại.
          hasNext = await nextChunk;
        }

        if (!hasNext) break;

        receivedFirstChunk = true;
        yield iterator.current;
      }
    } finally {
      // Hủy stream khi hoàn tất hoặc timeout.
      await iterator.cancel();
    }
  }
}
