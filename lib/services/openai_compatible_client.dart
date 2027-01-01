import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../core/constants.dart';
import '../models/ai_generation_config.dart';
import '../models/ai_provider_preset.dart';
import '../models/chat_message.dart';
import 'ai_client.dart';
import 'ai_exceptions.dart';
import 'attachment/attachment_payload_cache.dart';
import 'attachment/file_extractor.dart';

/// Streaming client for any OpenAI-compatible `/chat/completions` endpoint
/// (OpenAI, OpenRouter, Groq, DeepSeek, xAI, Mistral, Anthropic, Ollama, Custom).
class OpenAiCompatibleClient implements AiClient {
  final String apiKey;
  final String baseUrl;
  final String model;
  final String providerId;
  final String? keyId;
  final Duration? firstChunkTimeout;
  final Duration idleTimeout;
  final bool supportsVision;
  final FileExtractor _fileExtractor;
  final http.Client? _injectedClient;

  OpenAiCompatibleClient({
    required this.apiKey,
    required this.baseUrl,
    required this.model,
    this.providerId = ProviderRegistry.customId,
    this.keyId,
    this.firstChunkTimeout,
    this.idleTimeout = AiConstants.idleTimeout,
    this.supportsVision = true,
    FileExtractor? fileExtractor,
    http.Client? httpClient,
  }) : _fileExtractor = fileExtractor ?? FileExtractor(),
       _injectedClient = httpClient;

  bool _isReasoningModel(String modelName) {
    final lower = modelName.toLowerCase();
    return RegExp(r'(^|[/:\-_])(o1|o3|o4|gpt-5)([\-_.:]|$)').hasMatch(lower);
  }

  bool _looksLikeSearchParamError(String errorBody) {
    final lower = errorBody.toLowerCase();
    return lower.contains('web_search') ||
        lower.contains('online') ||
        lower.contains('search_options') ||
        lower.contains('unknown parameter') ||
        lower.contains('unsupported parameter') ||
        lower.contains('no endpoints found');
  }

  Future<Map<String, dynamic>?> _buildMessagePayload(
    ChatMessage message,
  ) async {
    final role = message.role == ChatRole.user ? 'user' : 'assistant';
    final textChunks = <String>[];
    final imageParts = <Map<String, dynamic>>[];

    for (final attachment in message.attachments) {
      if (attachment.path.trim().isEmpty &&
          (attachment.inlineData == null || attachment.inlineData!.isEmpty)) {
        continue;
      }

      final extracted = await AttachmentPayloadCache.extract(
        attachment,
        _fileExtractor,
      );
      if (extracted.isImage) {
        if (supportsVision && extracted.hasBytes) {
          final b64 = base64Encode(extracted.bytes!);
          imageParts.add({
            'type': 'image_url',
            'image_url': {'url': 'data:${extracted.mimeType};base64,$b64'},
          });
        } else {
          textChunks.add(
            '[Tệp ảnh: ${extracted.fileName}. Model hiện tại không hỗ trợ đọc ảnh.]',
          );
        }
      } else if (extracted.hasText) {
        textChunks.add(
          '[Nội dung tệp: ${extracted.fileName}]\n${extracted.text}',
        );
        if (extracted.hasWarning) {
          textChunks.add('[Cảnh báo khi đọc tệp: ${extracted.warning}]');
        }
      } else if (extracted.hasWarning) {
        textChunks.add(
          '[Không trích xuất được nội dung tệp ${extracted.fileName}: ${extracted.warning}]',
        );
      }
    }

    if (message.content.trim().isNotEmpty) {
      textChunks.add(message.content);
    }

    if (textChunks.isEmpty && imageParts.isEmpty) return null;

    if (imageParts.isEmpty) {
      return {'role': role, 'content': textChunks.join('\n\n')};
    }

    final parts = <Map<String, dynamic>>[
      if (textChunks.isNotEmpty)
        {'type': 'text', 'text': textChunks.join('\n\n')},
      ...imageParts,
    ];
    return {'role': role, 'content': parts};
  }

  Duration? _remainingFirstChunkBudget(Stopwatch deadline) {
    final limit = firstChunkTimeout;
    if (limit == null) return null;
    final rem = limit - deadline.elapsed;
    return rem <= Duration.zero ? Duration.zero : rem;
  }

  @override
  Stream<String> sendStream(
    List<ChatMessage> messages, {
    String? systemPrompt,
    AiGenerationConfig? generationConfig,
  }) async* {
    final cfg = generationConfig?.normalized();
    final normalizedBase = ProviderRegistry.normalizeOpenAiBaseUrl(baseUrl);
    if (normalizedBase.isEmpty) {
      throw AiProviderException(
        kind: AiErrorKind.badRequest,
        message: 'Base URL không hợp lệ.',
        providerId: providerId,
        modelId: model,
        keyId: keyId,
      );
    }

    final contentMessages = <Map<String, dynamic>>[];
    for (final msg in messages) {
      final item = await _buildMessagePayload(msg);
      if (item != null) contentMessages.add(item);
    }

    if (contentMessages.isEmpty) {
      throw AiProviderException(
        kind: AiErrorKind.badRequest,
        message: 'Không có nội dung để gửi.',
        providerId: providerId,
        modelId: model,
        keyId: keyId,
      );
    }

    final payloadMessages = <Map<String, dynamic>>[
      if (systemPrompt != null && systemPrompt.trim().isNotEmpty)
        {'role': 'system', 'content': systemPrompt.trim()},
      ...contentMessages,
    ];

    final preset = ProviderRegistry.byId(providerId);
    final headers = <String, String>{
      'Content-Type': 'application/json',
      'Accept': 'text/event-stream',
      ...preset.buildHeaders(apiKey: apiKey),
    };

    final wantsWebSearch = cfg?.webSearchMode == true;
    final useOpenRouterOnline =
        wantsWebSearch &&
        providerId == ProviderRegistry.openrouterId &&
        !model.endsWith(':online');
    final useOpenAiWebSearch =
        wantsWebSearch && providerId == ProviderRegistry.openaiId;
    final isReasoning = _isReasoningModel(model);

    Map<String, dynamic> buildBody({required bool withWebSearch}) {
      return <String, dynamic>{
        'model': withWebSearch && useOpenRouterOnline
            ? '$model:online'
            : model,
        'messages': payloadMessages,
        'stream': true,
        if (withWebSearch && useOpenAiWebSearch)
          'web_search_options': const <String, dynamic>{},
        if (!isReasoning && cfg?.temperature != null)
          'temperature': cfg!.temperature,
        if (!isReasoning && cfg?.topP != null) 'top_p': cfg!.topP,
        if (cfg?.maxOutputTokens != null)
          (isReasoning ? 'max_completion_tokens' : 'max_tokens'):
              cfg!.maxOutputTokens,
      };
    }

    final uri = Uri.parse('$normalizedBase/chat/completions');
    final client = _injectedClient ?? http.Client();
    final ownsClient = _injectedClient == null;
    final deadline = Stopwatch()..start();
    var openedReasoningBlock = false;
    var closedReasoningBlock = false;

    try {
      Future<http.StreamedResponse> dispatch({required bool withWebSearch}) {
        final req = http.Request('POST', uri)
          ..headers.addAll(headers)
          ..body = jsonEncode(buildBody(withWebSearch: withWebSearch));
        final sendFuture = client.send(req);
        final budget = _remainingFirstChunkBudget(deadline);
        if (budget == null) return sendFuture;
        return sendFuture.timeout(
          budget,
          onTimeout: () => throw AiRequestTimeoutException(
            message:
                'Model $model không phản hồi trong ${firstChunkTimeout!.inSeconds} giây.',
            timeout: firstChunkTimeout!,
            providerId: providerId,
            modelId: model,
            keyId: keyId,
          ),
        );
      }

      var streamedResponse = await dispatch(
        withWebSearch: useOpenRouterOnline || useOpenAiWebSearch,
      );

      // Safe fallback when a provider/model rejects native web search parameters.
      if ((useOpenRouterOnline || useOpenAiWebSearch) &&
          (streamedResponse.statusCode == 400 ||
              streamedResponse.statusCode == 404)) {
        final probeBody = await _readResponseTextBounded(
          streamedResponse.stream,
          const Duration(seconds: 6),
        );
        if (_looksLikeSearchParamError(probeBody)) {
          deadline
            ..reset()
            ..start();
          streamedResponse = await dispatch(withWebSearch: false);
        } else {
          final extractedMessage = _extractErrorMessage(
            probeBody,
            streamedResponse.statusCode,
          );
          throw AiErrorClassifier.fromHttpStatus(
            statusCode: streamedResponse.statusCode,
            bodyMessage: extractedMessage,
            retryAfter: AiErrorClassifier.parseRetryAfter(
              streamedResponse.headers['retry-after'],
            ),
            providerId: providerId,
            modelId: model,
            keyId: keyId,
          );
        }
      }

      if (streamedResponse.statusCode < 200 ||
          streamedResponse.statusCode >= 300) {
        final errorBody = await _readResponseTextBounded(
          streamedResponse.stream,
          const Duration(seconds: 8),
        );
        final extractedMessage = _extractErrorMessage(
          errorBody,
          streamedResponse.statusCode,
        );
        throw AiErrorClassifier.fromHttpStatus(
          statusCode: streamedResponse.statusCode,
          bodyMessage: extractedMessage,
          retryAfter: AiErrorClassifier.parseRetryAfter(
            streamedResponse.headers['retry-after'],
          ),
          providerId: providerId,
          modelId: model,
          keyId: keyId,
        );
      }

      final lineStream = streamedResponse.stream
          .transform(const Utf8Decoder(allowMalformed: true))
          .transform(const LineSplitter());
      final iterator = StreamIterator<String>(lineStream);

      var receivedFirstChunk = false;

      try {
        while (true) {
          final Duration? timeout = receivedFirstChunk
              ? idleTimeout
              : _remainingFirstChunkBudget(deadline);
          final bool hasNext = timeout != null
              ? await iterator.moveNext().timeout(
                  timeout,
                  onTimeout: () => throw AiRequestTimeoutException(
                    message: receivedFirstChunk
                        ? 'Model $model không gửi dữ liệu mới trong ${idleTimeout.inSeconds} giây.'
                        : 'Model $model không phản hồi trong ${firstChunkTimeout!.inSeconds} giây.',
                    timeout: receivedFirstChunk
                        ? idleTimeout
                        : firstChunkTimeout!,
                    providerId: providerId,
                    modelId: model,
                    keyId: keyId,
                  ),
                )
              : await iterator.moveNext();

          if (!hasNext) break;

          final line = iterator.current.trim();
          if (line.isEmpty || line.startsWith(':')) continue;
          if (!line.startsWith('data:')) continue;

          final data = line.substring(5).trim();
          if (data.isEmpty) continue;
          if (data == '[DONE]') break;

          final decoded = _tryDecodeJson(data);
          if (decoded == null) continue;

          if (decoded['error'] != null) {
            final errStatus = _extractErrorStatusCode(decoded);
            final errMsg = _extractErrorFromJson(decoded);
            if (errStatus != null) {
              throw AiErrorClassifier.fromHttpStatus(
                statusCode: errStatus,
                bodyMessage: errMsg,
                providerId: providerId,
                modelId: model,
                keyId: keyId,
              );
            }
            throw AiErrorClassifier.classify(
              errMsg,
              providerId: providerId,
              modelId: model,
              keyId: keyId,
            );
          }

          final choices = decoded['choices'];
          if (choices is! List || choices.isEmpty) continue;
          final first = choices.first;
          if (first is! Map) continue;
          final delta = first['delta'] ?? first['message'];
          if (delta is! Map) continue;

          final reasoning = _readTextField(
            delta['reasoning_content'] ?? delta['reasoning'],
          );
          if (reasoning.isNotEmpty) {
            receivedFirstChunk = true;
            if (!openedReasoningBlock) {
              openedReasoningBlock = true;
              yield '<think>';
            }
            yield reasoning;
          }

          final content = _readTextField(delta['content']);
          if (content.isNotEmpty) {
            receivedFirstChunk = true;
            if (openedReasoningBlock && !closedReasoningBlock) {
              closedReasoningBlock = true;
              yield '</think>\n\n';
            }
            yield content;
          }
        }

        if (openedReasoningBlock && !closedReasoningBlock) {
          closedReasoningBlock = true;
          yield '</think>';
        }
      } finally {
        await iterator.cancel();
      }
    } finally {
      if (ownsClient) {
        client.close();
      }
    }
  }

  String _readTextField(Object? value) {
    if (value is String) return value;
    if (value is List) {
      final buffer = StringBuffer();
      for (final item in value) {
        if (item is Map && item['text'] is String) {
          buffer.write(item['text'] as String);
        } else if (item is String) {
          buffer.write(item);
        }
      }
      return buffer.toString();
    }
    return '';
  }

  int? _extractErrorStatusCode(Map<String, dynamic> decoded) {
    final err = decoded['error'];
    if (err is Map) {
      final code = err['code'] ?? err['status'];
      if (code is int && code >= 400 && code <= 599) return code;
      final parsed = int.tryParse(code?.toString() ?? '');
      if (parsed != null && parsed >= 400 && parsed <= 599) return parsed;
    }
    return null;
  }

  Future<String> _readResponseTextBounded(
    http.ByteStream stream,
    Duration timeout,
  ) async {
    final iterator = StreamIterator<List<int>>(stream);
    final deadline = Stopwatch()..start();
    final bytes = <int>[];
    try {
      while (true) {
        final remaining = timeout - deadline.elapsed;
        if (remaining <= Duration.zero) break;
        final hasNext = await iterator.moveNext().timeout(
          remaining,
          onTimeout: () => false,
        );
        if (!hasNext) break;
        bytes.addAll(iterator.current);
        if (bytes.length >= 65536) break;
      }
    } catch (_) {
      // Return whatever partial error text was collected safely.
    } finally {
      try {
        await iterator.cancel();
      } catch (_) {}
    }
    return utf8.decode(bytes, allowMalformed: true);
  }

  Map<String, dynamic>? _tryDecodeJson(String raw) {
    try {
      final decoded = jsonDecode(raw);
      return decoded is Map<String, dynamic> ? decoded : null;
    } catch (_) {
      return null;
    }
  }

  String _extractErrorMessage(String body, int statusCode) {
    final decoded = _tryDecodeJson(body);
    if (decoded != null) {
      return _extractErrorFromJson(decoded, fallbackStatus: statusCode);
    }
    final trimmed = body.trim();
    return trimmed.isEmpty
        ? 'HTTP $statusCode'
        : 'HTTP $statusCode: $trimmed';
  }

  String _extractErrorFromJson(
    Map<String, dynamic> decoded, {
    int? fallbackStatus,
  }) {
    final err = decoded['error'];
    if (err is Map) {
      final msg = err['message']?.toString();
      if (msg != null && msg.trim().isNotEmpty) {
        return fallbackStatus == null ? msg : 'HTTP $fallbackStatus: $msg';
      }
    }
    final detail = decoded['message'] ?? decoded['detail'];
    if (detail != null && detail.toString().trim().isNotEmpty) {
      return fallbackStatus == null
          ? detail.toString()
          : 'HTTP $fallbackStatus: $detail';
    }
    return fallbackStatus == null ? 'Unknown error' : 'HTTP $fallbackStatus';
  }
}
