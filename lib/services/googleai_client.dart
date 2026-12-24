import 'dart:async';
import 'dart:collection';

import 'package:googleai_dart/googleai_dart.dart' hide File;

import '../core/constants.dart';
import '../models/ai_generation_config.dart';
import '../models/attachment.dart';
import '../models/chat_message.dart';
import '../platform/file_bridge.dart';
import '../services/attachment/file_extractor.dart';
import '../services/attachment/models/extracted_file.dart';
import 'ai_client.dart';
import 'ai_exceptions.dart';

export 'ai_exceptions.dart' show AiRequestTimeoutException;

class GoogleAiClient implements AiClient {
  final String apiKey;
  final String model;
  final Duration? firstChunkTimeout;
  final FileExtractor _fileExtractor;
  static const Duration idleTimeout = AiConstants.idleTimeout;

  // Repeatedly sending a long conversation should not re-parse every small
  // attachment on every turn. Keep a bounded process-wide cache for small files.
  static const int _maxCachedFileBytes = 8 * 1024 * 1024;
  static const int _maxCacheBytes = 32 * 1024 * 1024;
  static final LinkedHashMap<String, _AttachmentCacheEntry> _attachmentCache =
      LinkedHashMap<String, _AttachmentCacheEntry>();
  static int _attachmentCacheBytes = 0;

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

  Future<ExtractedFile> _extractAttachment(Attachment attachment) async {
    final filePath = attachment.path;
    final stat = await FileBridge.stat(
      filePath,
      inlineBase64: attachment.inlineData,
    );
    final cacheKey =
        '$filePath|${attachment.id}|${stat?.size ?? 0}|${stat?.modifiedMicros ?? 0}';

    final cached = _attachmentCache.remove(cacheKey);
    if (cached != null) {
      // Reinsert to move this entry to the most-recently-used end.
      _attachmentCache[cacheKey] = cached;
      return cached.file;
    }

    final extracted = await _fileExtractor.extract(
      filePath,
      inlineBase64: attachment.inlineData,
      fallbackFileName: attachment.name,
    );
    final int statSize = stat?.size ?? extracted.size;
    final int byteCount = extracted.bytes?.length ?? 0;
    final int textLength = (extracted.text?.length ?? 0) * 2;
    final int estimatedWeight = statSize >= byteCount
        ? (statSize >= textLength ? statSize : textLength)
        : (byteCount >= textLength ? byteCount : textLength);
    if (estimatedWeight <= _maxCachedFileBytes &&
        estimatedWeight <= _maxCacheBytes) {
      // Remove older versions of the same path so edits do not retain stale
      // text/bytes until the entire cache is evicted.
      final staleKeys = _attachmentCache.keys
          .where((key) => key.startsWith('$filePath|'))
          .toList(growable: false);
      for (final key in staleKeys) {
        _attachmentCacheBytes -= _attachmentCache.remove(key)!.weight;
      }

      while (_attachmentCache.isNotEmpty &&
          _attachmentCacheBytes + estimatedWeight > _maxCacheBytes) {
        final oldestKey = _attachmentCache.keys.first;
        _attachmentCacheBytes -= _attachmentCache.remove(oldestKey)!.weight;
      }

      _attachmentCache[cacheKey] = _AttachmentCacheEntry(
        file: extracted,
        weight: estimatedWeight.toInt(),
      );
      _attachmentCacheBytes += estimatedWeight.toInt();
    }
    return extracted;
  }

  Future<Content?> _buildContent(ChatMessage message) async {
    final parts = <Part>[];
    for (final attachment in message.attachments) {
      if (attachment.path.trim().isEmpty &&
          (attachment.inlineData == null || attachment.inlineData!.isEmpty)) {
        throw Exception('Không có đường dẫn của tệp "${attachment.name}".');
      }

      final extracted = await _extractAttachment(attachment);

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
    AiGenerationConfig? generationConfig,
  }) async* {
    final cfg = generationConfig?.normalized();
    final contents = <Content>[];
    for (final message in messages) {
      final content = await _buildContent(message);

      if (content != null) {
        contents.add(content);
      }
    }

    if (contents.isEmpty) {
      throw Exception('Không có nội dung để gửi đến Gemini.');
    }

    final systemInstruction =
        systemPrompt != null && systemPrompt.trim().isNotEmpty
        ? Content(parts: [Part.text(systemPrompt.trim())])
        : null;

    final useGoogleSearch = cfg?.webSearchMode == true;

    Stream<GenerateContentResponse> openStream({required bool withSearch}) {
      return _client.models.streamGenerateContent(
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

    try {
      while (true) {
        final Duration? timeout = receivedFirstChunk
            ? idleTimeout
            : firstChunkTimeout;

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
                );
              },
            );
          } else {
            hasNext = await iterator.moveNext();
          }
        } catch (error) {
          final msg = error.toString().toLowerCase();
          final looksUnsupportedTool =
              useGoogleSearch &&
              !receivedFirstChunk &&
              !searchFallbackUsed &&
              (msg.contains('400') ||
                  msg.contains('tool') ||
                  msg.contains('search') ||
                  msg.contains('grounding') ||
                  msg.contains('unsupported') ||
                  msg.contains('invalid'));
          if (!looksUnsupportedTool) rethrow;
          searchFallbackUsed = true;
          await iterator.cancel();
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
      await iterator.cancel();
    }
  }
}

class _AttachmentCacheEntry {
  final ExtractedFile file;
  final int weight;

  const _AttachmentCacheEntry({required this.file, required this.weight});
}
