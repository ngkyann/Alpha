import 'package:flutter/foundation.dart';

import '../core/constants.dart';
import '../models/chat_message.dart';
import 'ai_client.dart';
import 'googleai_client.dart';

enum AiMode { auto, manual }

class AiManager implements AiClient {
  static const List<String> freeModels = AiConstants.freeModels;

  final String apiKey;
  final AiMode mode;
  final String? manualModel;

  final List<GoogleAiClient> _clients;

  // Chỉ sử dụng trong Manual mode.
  late final GoogleAiClient _manualClient = GoogleAiClient(
    apiKey: apiKey,
    model: manualModel!,
    firstChunkTimeout: AiConstants.manualFirstChunkTimeout,
  );

  String? _activeModel;
  String? _preferredModel;

  AiManager({required this.apiKey, this.mode = AiMode.auto, this.manualModel})
    : _clients = freeModels
          .map((model) => GoogleAiClient(apiKey: apiKey, model: model))
          .toList() {
    if (apiKey.trim().isEmpty) {
      throw ArgumentError('API key must not be empty.');
    }

    if (mode == AiMode.manual &&
        (manualModel == null || manualModel!.trim().isEmpty)) {
      throw ArgumentError('Manual mode requires a model name.');
    }
  }

  String? get activeModel => _activeModel;

  List<String> get availableModels => List.unmodifiable(freeModels);

  int get modelCount => freeModels.length;

  /// Xác định các lỗi cho phép Auto chuyển sang model tiếp theo.
  bool _shouldFallback(Object error) {
    // Timeout riêng từ GoogleAiClient.
    if (error is AiRequestTimeoutException) {
      return true;
    }

    final message = error.toString().toLowerCase();

    return message.contains('429') ||
        message.contains('resource_exhausted') ||
        message.contains('quota exceeded') ||
        message.contains('rate_limit') ||
        message.contains('500') ||
        message.contains('502') ||
        message.contains('503') ||
        message.contains('504') ||
        message.contains('unavailable') ||
        message.contains('overloaded') ||
        message.contains('404') ||
        message.contains('model not found') ||
        message.contains('not supported');
  }

  /// Đưa model thành công gần nhất lên đầu danh sách thử.
  List<int> _getAttemptOrder() {
    final preferredIndex = freeModels.indexOf(_preferredModel ?? '');

    if (preferredIndex <= 0) {
      return List.generate(_clients.length, (index) => index);
    }

    return [
      preferredIndex,
      ...List.generate(
        _clients.length,
        (index) => index,
      ).where((index) => index != preferredIndex),
    ];
  }

  /// Gửi yêu cầu bằng model được chọn thủ công.
  Stream<String> _sendManual(
    List<ChatMessage> messages, {
    String? systemPrompt,
  }) async* {
    final stopwatch = Stopwatch()..start();

    _activeModel = null;

    try {
      await for (final chunk in _manualClient.sendStream(
        messages,
        systemPrompt: systemPrompt,
      )) {
        if (chunk.isEmpty) continue;

        _activeModel = manualModel;
        yield chunk;
      }

      debugPrint(
        '[AI] $manualModel - Completed: '
        '${stopwatch.elapsedMilliseconds} ms',
      );
    } catch (error) {
      _activeModel = null;

      debugPrint(
        '[AI] $manualModel - Failed after '
        '${stopwatch.elapsedMilliseconds} ms: $error',
      );

      rethrow;
    }
  }

  /// Tự động thử lần lượt các model.
  Stream<String> _sendAuto(
    List<ChatMessage> messages, {
    String? systemPrompt,
  }) async* {
    final errors = <String>[];

    _activeModel = null;

    for (final index in _getAttemptOrder()) {
      final client = _clients[index];
      final model = freeModels[index];

      final stopwatch = Stopwatch()..start();

      var receivedChunk = false;
      var loggedFirstChunk = false;

      try {
        await for (final chunk in client.sendStream(
          messages,
          systemPrompt: systemPrompt,
        )) {
          if (chunk.isEmpty) continue;

          receivedChunk = true;
          _activeModel = model;
          _preferredModel = model;

          if (!loggedFirstChunk) {
            loggedFirstChunk = true;

            debugPrint(
              '[AI] $model - First token: '
              '${stopwatch.elapsedMilliseconds} ms',
            );
          }

          yield chunk;
        }

        debugPrint(
          '[AI] $model - Completed: '
          '${stopwatch.elapsedMilliseconds} ms',
        );

        return;
      } catch (error) {
        debugPrint(
          '[AI] $model - Failed after '
          '${stopwatch.elapsedMilliseconds} ms: $error',
        );

        errors.add('$model: $error');

        // Không fallback nếu đã nhận một phần nội dung.
        if (receivedChunk) {
          rethrow;
        }

        // Chỉ fallback với các lỗi được cho phép.
        if (!_shouldFallback(error)) {
          _activeModel = null;
          rethrow;
        }

        // Chuẩn bị thử model tiếp theo.
        _activeModel = null;
      }
    }

    _activeModel = null;

    throw Exception(
      'All configured AI models are unavailable.\n'
      '${errors.join('\n')}',
    );
  }

  @override
  Stream<String> sendStream(
    List<ChatMessage> messages, {
    String? systemPrompt,
  }) {
    if (mode == AiMode.manual) {
      return _sendManual(messages, systemPrompt: systemPrompt);
    }

    return _sendAuto(messages, systemPrompt: systemPrompt);
  }
}
