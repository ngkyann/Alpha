import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../core/constants.dart';
import '../models/ai_generation_config.dart';
import '../models/ai_provider_preset.dart';
import '../models/chat_message.dart';
import '../services/attachment/attachment_payload_cache.dart';
import '../services/attachment/file_extractor.dart';
import 'ai_client.dart';
import 'ai_exceptions.dart';

export 'ai_exceptions.dart' show AiRequestTimeoutException;

/// Lightweight Gemini REST/SSE streaming client using `package:http` directly
/// (replaces the heavy `googleai_dart` generated SDK).
class GoogleAiClient implements AiClient {
  static const String _baseUrl =
      'https://generativelanguage.googleapis.com/v1beta/models';
  static const Duration idleTimeout = AiConstants.idleTimeout;

  final String apiKey;
  final String model;
  final Duration? firstChunkTimeout;
  final FileExtractor _fileExtractor;
  final http.Client? _injectedClient;

  GoogleAiClient({
    required this.apiKey,
    this.model = AiConstants.defaultGeminiModel,
    this.firstChunkTimeout,
    FileExtractor? fileExtractor,
    http.Client? httpClient,
  }) : _fileExtractor = fileExtractor ?? FileExtractor(),
       _injectedClient = httpClient;

  Future<Map<String, dynamic>?> _buildContent(ChatMessage message) async {
    final parts = <Map<String, dynamic>>[];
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
        parts.add({
          'inlineData': {
            'mimeType': extracted.mimeType,
            'data': base64Encode(extracted.bytes!),
          },
        });
      } else if (extracted.hasText) {
        parts.add({
          'text':
              '[Nội dung tệp: ${extracted.fileName}]\n${extracted.text}',
        });
        if (extracted.hasWarning) {
          parts.add({'text': '[Cảnh báo khi đọc tệp: ${extracted.warning}]'});
        }
      } else if (extracted.hasWarning) {
        parts.add({
          'text':
              '[Không trích xuất được nội dung tệp ${extracted.fileName}: ${extracted.warning}]',
        });
      }
    }

    if (message.content.trim().isNotEmpty) {
      parts.add({'text': message.content});
    }
    if (parts.isEmpty) return null;

    return {
      'role': message.role == ChatRole.user ? 'user' : 'model',
      'parts': parts,
    };
  }

  bool _looksLikeUnsupportedSearchError(Object error) {
    final msg = error.toString().toLowerCase();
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

  String _extractErrorMessage(String body, int statusCode) {
    final trimmed = body.trim();
    if (trimmed.isEmpty) return 'HTTP $statusCode';
    try {
      final decoded = jsonDecode(trimmed);
      if (decoded is Map) {
        final err = decoded['error'];
        if (err is Map && err['message'] is String) {
          return err['message'] as String;
        }
      }
    } catch (_) {}
    return trimmed.length > 400 ? trimmed.substring(0, 400) : trimmed;
  }

  Future<String> _readBoundedBody(
    http.ByteStream stream,
    Duration timeout,
  ) async {
    final buffer = StringBuffer();
    final iter = StreamIterator<String>(
      stream.transform(const Utf8Decoder(allowMalformed: true)),
    );
    try {
      while (await iter.moveNext().timeout(timeout)) {
        buffer.write(iter.current);
        if (buffer.length >= 16 * 1024) break;
      }
    } catch (_) {
    } finally {
      await iter.cancel();
    }
    return buffer.toString();
  }

  String? _extractChunkText(String jsonPayload) {
    final decoded = jsonDecode(jsonPayload);
    if (decoded is! Map) return null;
    final candidates = decoded['candidates'];
    if (candidates is! List || candidates.isEmpty) return null;
    final first = candidates.first;
    if (first is! Map) return null;
    final content = first['content'];
    if (content is! Map) return null;
    final parts = content['parts'];
    if (parts is! List || parts.isEmpty) return null;

    final out = StringBuffer();
    for (final part in parts) {
      if (part is Map && part['text'] is String) {
        out.write(part['text'] as String);
      }
    }
    return out.isEmpty ? null : out.toString();
  }

  @override
  Stream<String> sendStream(
    List<ChatMessage> messages, {
    String? systemPrompt,
    AiGenerationConfig? generationConfig,
  }) async* {
    final cfg = generationConfig?.normalized();
    final contents = <Map<String, dynamic>>[];
    for (final message in messages) {
      final content = await _buildContent(message);
      if (content != null) contents.add(content);
    }

    if (contents.isEmpty) {
      throw Exception('Không có nội dung để gửi đến Gemini.');
    }

    final genConfig = <String, dynamic>{
      if (cfg?.temperature != null) 'temperature': cfg!.temperature,
      if (cfg?.topP != null) 'topP': cfg!.topP,
      if (cfg?.topK != null) 'topK': cfg!.topK,
      if (cfg?.maxOutputTokens != null) 'maxOutputTokens': cfg!.maxOutputTokens,
    };

    Map<String, dynamic> buildPayload({required bool withSearch}) => {
      'contents': contents,
      if (systemPrompt != null && systemPrompt.trim().isNotEmpty)
        'systemInstruction': {
          'parts': [
            {'text': systemPrompt.trim()},
          ],
        },
      if (withSearch)
        'tools': const [
          {'google_search': <String, dynamic>{}},
        ],
      if (genConfig.isNotEmpty) 'generationConfig': genConfig,
    };

    final uri = Uri.parse(
      '$_baseUrl/${Uri.encodeComponent(model)}:streamGenerateContent?alt=sse',
    );
    final client = _injectedClient ?? http.Client();
    final ownsClient = _injectedClient == null;
    final useGoogleSearch = cfg?.webSearchMode == true;
    final deadline = Stopwatch()..start();

    Duration? remainingFirstChunk() {
      if (firstChunkTimeout == null) return null;
      final rem = firstChunkTimeout! - deadline.elapsed;
      return rem > Duration.zero ? rem : const Duration(milliseconds: 1);
    }

    Future<http.StreamedResponse> dispatch({required bool withSearch}) {
      final req = http.Request('POST', uri)
        ..headers['Content-Type'] = 'application/json'
        ..headers['x-goog-api-key'] = apiKey
        ..body = jsonEncode(buildPayload(withSearch: withSearch));
      final future = client.send(req);
      final budget = remainingFirstChunk();
      if (budget == null) return future;
      return future.timeout(
        budget,
        onTimeout: () => throw AiRequestTimeoutException(
          message:
              'Model $model không phản hồi trong ${firstChunkTimeout!.inSeconds} giây.',
          timeout: firstChunkTimeout!,
          providerId: ProviderRegistry.googleId,
          modelId: model,
        ),
      );
    }

    try {
      var streamed = await dispatch(withSearch: useGoogleSearch);

      if (useGoogleSearch &&
          (streamed.statusCode == 400 || streamed.statusCode == 404)) {
        final probeBody = await _readBoundedBody(
          streamed.stream,
          const Duration(seconds: 6),
        );
        if (_looksLikeUnsupportedSearchError(probeBody)) {
          deadline
            ..reset()
            ..start();
          streamed = await dispatch(withSearch: false);
        } else {
          final msg = _extractErrorMessage(probeBody, streamed.statusCode);
          throw AiErrorClassifier.fromHttpStatus(
            statusCode: streamed.statusCode,
            bodyMessage: msg,
            retryAfter: AiErrorClassifier.parseRetryAfter(
              streamed.headers['retry-after'],
            ),
            providerId: ProviderRegistry.googleId,
            modelId: model,
          );
        }
      }

      if (streamed.statusCode < 200 || streamed.statusCode >= 300) {
        final errBody = await _readBoundedBody(
          streamed.stream,
          const Duration(seconds: 8),
        );
        final msg = _extractErrorMessage(errBody, streamed.statusCode);
        throw AiErrorClassifier.fromHttpStatus(
          statusCode: streamed.statusCode,
          bodyMessage: msg,
          retryAfter: AiErrorClassifier.parseRetryAfter(
            streamed.headers['retry-after'],
          ),
          providerId: ProviderRegistry.googleId,
          modelId: model,
        );
      }

      final lineIter = StreamIterator<String>(
        streamed.stream
            .transform(const Utf8Decoder(allowMalformed: true))
            .transform(const LineSplitter()),
      );
      var receivedFirstChunk = false;
      try {
        while (true) {
          final timeout = receivedFirstChunk
              ? idleTimeout
              : remainingFirstChunk();
          final bool hasNext;
          if (timeout != null) {
            hasNext = await lineIter.moveNext().timeout(
              timeout,
              onTimeout: () => throw AiRequestTimeoutException(
                message: receivedFirstChunk
                    ? 'Model $model không gửi dữ liệu mới trong ${timeout.inSeconds} giây.'
                    : 'Model $model không phản hồi trong ${timeout.inSeconds} giây.',
                timeout: timeout,
                providerId: ProviderRegistry.googleId,
                modelId: model,
              ),
            );
          } else {
            hasNext = await lineIter.moveNext();
          }
          if (!hasNext) break;
          final line = lineIter.current.trim();
          if (!line.startsWith('data:')) continue;
          final payload = line.substring(5).trim();
          if (payload.isEmpty || payload == '[DONE]') continue;
          String? text;
          try {
            text = _extractChunkText(payload);
          } catch (_) {
            continue;
          }
          if (text != null && text.isNotEmpty) {
            receivedFirstChunk = true;
            yield text;
          }
        }
      } finally {
        await lineIter.cancel();
      }
    } finally {
      if (ownsClient) client.close();
    }
  }
}
