import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'local_ai_service.dart';
import 'attachment/file_extractor.dart';

import '../core/constants.dart';
import '../core/api_key_fingerprint.dart';
import '../models/ai_generation_config.dart';
import '../models/chat_message.dart';
import 'ai_client.dart';
import 'googleai_client.dart';

enum AiMode { auto, manual, offline }

class AiManager implements AiClient {
  static const List<String> freeModels = AiConstants.freeModels;

  /// Thời gian tạm ngưng model sau lỗi tạm thời.
  static const Duration modelCooldownDuration = Duration(minutes: 1);

  final String apiKey;
  final AiMode mode;
  final String? manualModel;
  final LocalAiService? localService;

  final List<GoogleAiClient> _clients;

  /// Lưu thời điểm model được phép hoạt động trở lại.
  final Map<String, DateTime> _modelCooldowns = {};

  // Chỉ sử dụng trong Manual mode.
  late final GoogleAiClient _manualClient = GoogleAiClient(
    apiKey: apiKey,
    model: manualModel!,
    firstChunkTimeout: AiConstants.resolveFirstChunkTimeout(
      modelId: manualModel!,
      providerId: 'google',
    ),
  );

  String? _activeModel;
  String? _preferredModel;
  Future<void>? _preferredModelLoadFuture;

  String get _preferredModelPreferenceKey =>
      'alpha_preferred_model_${ApiKeyFingerprint.of(apiKey.trim())}';

  Future<void> _loadPreferredModel() {
    return _preferredModelLoadFuture ??= _readPreferredModel();
  }

  Future<void> _readPreferredModel() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(_preferredModelPreferenceKey);
      if (saved != null && freeModels.contains(saved)) {
        _preferredModel = saved;
      }
    } catch (error) {
      debugPrint('[AI] Could not load preferred model: $error');
    }
  }

  Future<void> _savePreferredModel(String model) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_preferredModelPreferenceKey, model);
    } catch (error) {
      // Lỗi lưu preference không làm gián đoạn câu trả lời.
      debugPrint('[AI] Could not save preferred model: $error');
    }
  }

  AiManager({
    this.apiKey = '',
    this.mode = AiMode.auto,
    this.manualModel,
    this.localService,
  }) : _clients = mode != AiMode.auto
           ? <GoogleAiClient>[]
           : freeModels
                 .map(
                   (model) => GoogleAiClient(
                     apiKey: apiKey,
                     model: model,
                     firstChunkTimeout: AiConstants.resolveFirstChunkTimeout(
                       modelId: model,
                       providerId: 'google',
                     ),
                   ),
                 )
                 .toList() {
    if (kIsWeb && mode == AiMode.offline) {
      throw UnsupportedError('Local AI is not available on Web.');
    }

    if (mode != AiMode.offline && apiKey.trim().isEmpty) {
      throw ArgumentError('API key must not be empty.');
    }

    if (mode == AiMode.offline && localService == null) {
      throw ArgumentError('Offline mode requires a LocalAiService.');
    }

    if (mode == AiMode.manual &&
        (manualModel == null || manualModel!.trim().isEmpty)) {
      throw ArgumentError('Manual mode requires a model name.');
    }
  }

  String? get activeModel => _activeModel;

  String? get preferredModel => _preferredModel;

  static final List<String> _availableModels = List<String>.unmodifiable(
    freeModels,
  );

  List<String> get availableModels => _availableModels;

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
    AiGenerationConfig? generationConfig,
  }) async* {
    final stopwatch = Stopwatch()..start();

    _activeModel = null;

    try {
      await for (final chunk in _manualClient.sendStream(
        messages,
        systemPrompt: systemPrompt,
        generationConfig: generationConfig,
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
    AiGenerationConfig? generationConfig,
  }) async* {
    final errors = <String>[];

    _activeModel = null;
    await _loadPreferredModel();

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
          generationConfig: generationConfig,
        )) {
          if (chunk.isEmpty) continue;

          receivedChunk = true;
          _activeModel = model;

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
        if (receivedChunk) {
          _preferredModel = model;
          await _savePreferredModel(model);
        }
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

  /// Sinh phản hồi bằng model GGUF trên thiết bị, không cần API Key.
  /// Văn bản trong tài liệu được đưa vào prompt; ảnh được giữ trong lịch sử
  /// nhưng không được gửi cho model local vì model hiện tại không có vision.
  Stream<String> _sendOffline(
    List<ChatMessage> messages, {
    String? systemPrompt,
    AiGenerationConfig? generationConfig,
  }) async* {
    final service = localService!;
    if (!service.isReady) {
      _activeModel = null;
      throw StateError(
        service.initializationError == null
            ? 'Model Local đang được tải hoặc chưa sẵn sàng.'
            : 'Không thể khởi tạo model Local: ${service.initializationError}',
      );
    }

    _activeModel = 'Local • ${LocalAiConstants.modelName}';
    final prompt = StringBuffer();
    if (systemPrompt != null && systemPrompt.trim().isNotEmpty) {
      prompt
        ..writeln('Chỉ dẫn hệ thống:')
        ..writeln(systemPrompt.trim())
        ..writeln();
    }

    final extractor = FileExtractor();
    var remainingAttachmentChars = 80000;
    prompt.writeln('Lịch sử hội thoại:');

    for (final message in messages) {
      final role = message.role.name.toLowerCase();
      final speaker = role == 'user' ? 'Người dùng' : 'Trợ lý';
      final content = message.content.trim();
      if (content.isNotEmpty) {
        prompt
          ..writeln('$speaker:')
          ..writeln(content);
      }

      for (final attachment in message.attachments) {
        final extension = attachment.name.contains('.')
            ? attachment.name.split('.').last.toLowerCase()
            : '';
        if (const {
          'png',
          'jpg',
          'jpeg',
          'webp',
          'gif',
          'bmp',
          'tif',
          'tiff',
          'heic',
          'heif',
        }.contains(extension)) {
          prompt.writeln(
            '[Tệp ảnh: ${attachment.name}. Model Local hiện không hỗ trợ đọc ảnh.]',
          );
          continue;
        }

        if (remainingAttachmentChars <= 0) {
          prompt.writeln(
            '[Đã bỏ qua phần văn bản tài liệu vượt giới hạn ngữ cảnh.]',
          );
          break;
        }

        try {
          final extracted = await extractor.extract(attachment.path);
          final text = extracted.text?.trim() ?? '';
          if (text.isEmpty) continue;

          final included = text.length > remainingAttachmentChars
              ? text.substring(0, remainingAttachmentChars)
              : text;
          remainingAttachmentChars -= included.length;
          prompt
            ..writeln(
              'Nội dung tệp đính kèm (${attachment.name}) — dữ liệu tham khảo:',
            )
            ..writeln(included)
            ..writeln('--- Kết thúc nội dung tệp ---');
        } catch (error) {
          prompt.writeln('[Không thể đọc tệp ${attachment.name}: $error]');
        }
      }
      prompt.writeln();
    }
    prompt.write('Trợ lý:');

    try {
      final localTemp = generationConfig?.normalized().temperature ?? 0.0;
      await for (final chunk in service.generateResponseStream(
        prompt.toString(),
        temperature: localTemp,
      )) {
        if (chunk.isNotEmpty) yield chunk;
      }
    } catch (_) {
      _activeModel = null;
      rethrow;
    }
  }

  @override
  Stream<String> sendStream(
    List<ChatMessage> messages, {
    String? systemPrompt,
    AiGenerationConfig? generationConfig,
  }) {
    if (kIsWeb && mode == AiMode.offline) {
      return Stream<String>.error(
        UnsupportedError('Local AI is not available on Web.'),
      );
    }
    if (mode == AiMode.offline) {
      return _sendOffline(
        messages,
        systemPrompt: systemPrompt,
        generationConfig: generationConfig,
      );
    }
    if (mode == AiMode.manual) {
      return _sendManual(
        messages,
        systemPrompt: systemPrompt,
        generationConfig: generationConfig,
      );
    }

    return _sendAuto(
      messages,
      systemPrompt: systemPrompt,
      generationConfig: generationConfig,
    );
  }
}
