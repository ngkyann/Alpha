import 'package:flutter/foundation.dart';

import '../core/constants.dart';
import '../models/chat_message.dart';
import 'ai_client.dart';
import 'googleai_client.dart';

enum AiMode { auto, manual }

class AiManager implements AiClient {
  static const List<String> freeModels = AiConstants.freeModels;

  /// Thời gian tạm ngưng model sau lỗi tạm thời.
  static const Duration modelCooldownDuration = Duration(minutes: 1);

  final String apiKey;
  final AiMode mode;
  final String? manualModel;

  final List<GoogleAiClient> _clients;

  /// Lưu thời điểm model được phép hoạt động trở lại.
  final Map<String, DateTime> _modelCooldowns = {};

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

  /// Kiểm tra model có đang trong thời gian cooldown không.
  bool isModelCoolingDown(String model) {
    final until = _modelCooldowns[model];

    if (until == null) return false;

    if (!DateTime.now().isBefore(until)) {
      _modelCooldowns.remove(model);
      return false;
    }

    return true;
  }

  /// Thời gian còn lại của cooldown.
  Duration? getModelCooldownRemaining(String model) {
    final until = _modelCooldowns[model];

    if (until == null) return null;

    final remaining = until.difference(DateTime.now());

    if (remaining <= Duration.zero) {
      _modelCooldowns.remove(model);
      return null;
    }

    return remaining;
  }

  /// Đánh dấu model lỗi và tạm ngưng trong một khoảng thời gian.
  void _markModelError(String model) {
    final until = DateTime.now().add(modelCooldownDuration);

    _modelCooldowns[model] = until;

    debugPrint(
      '[AI] $model - Cooldown for '
      '${modelCooldownDuration.inSeconds}s',
    );
  }

  /// Xóa trạng thái cooldown khi model hoạt động thành công.
  void _clearModelError(String model) {
    if (_modelCooldowns.remove(model) != null) {
      debugPrint('[AI] $model - Cooldown cleared');
    }
  }

  /// Xác định lỗi có cho phép Auto chuyển sang model tiếp theo không.
  bool _shouldFallback(Object error) {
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

  /// Chỉ cooldown các lỗi có khả năng tạm thời.
  bool _shouldCooldown(Object error) {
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
        message.contains('timeout') ||
        message.contains('socketexception') ||
        message.contains('connection reset') ||
        message.contains('connection refused');
  }

  /// Xác định thứ tự thử model.
  /// Model đang cooldown sẽ bị loại khỏi danh sách.
  List<int> _getAttemptOrder() {
    final now = DateTime.now();

    // Dọn các cooldown đã hết hạn.
    _modelCooldowns.removeWhere((model, until) => !now.isBefore(until));

    final availableIndexes = List.generate(_clients.length, (index) => index)
        .where((index) => !_modelCooldowns.containsKey(freeModels[index]))
        .toList();

    final preferredIndex = freeModels.indexOf(_preferredModel ?? '');

    if (preferredIndex < 0 || !availableIndexes.contains(preferredIndex)) {
      return availableIndexes;
    }

    return [
      preferredIndex,
      ...availableIndexes.where((index) => index != preferredIndex),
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

    final attemptOrder = _getAttemptOrder();

    if (attemptOrder.isEmpty) {
      final coolingModels = _modelCooldowns.entries
          .map((entry) {
            final seconds = entry.value
                .difference(DateTime.now())
                .inSeconds
                .clamp(0, 999999);

            return '${entry.key}: ${seconds}s remaining';
          })
          .join('\n');

      throw Exception(
        'All AI models are currently in cooldown.\n'
        '$coolingModels',
      );
    }

    for (final index in attemptOrder) {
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

          // Model hoạt động thành công.
          _clearModelError(model);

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

        _clearModelError(model);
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

        // Đưa model lỗi tạm thời vào cooldown.
        if (_shouldCooldown(error)) {
          _markModelError(model);
        }

        // Chuẩn bị thử model tiếp theo.
        _activeModel = null;
      }
    }

    _activeModel = null;

    throw Exception(
      'All available AI models failed.\n'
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
