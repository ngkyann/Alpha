import 'dart:async';

import '../models/chat_message.dart';
import 'ai_client.dart';
import 'googleai_client.dart';

enum AiMode { auto, manual }

class AiManager implements AiClient {
  static const List<String> freeModels = [
    'gemini-3.5-flash-lite',
    'gemini-3.1-flash-lite',
    'gemini-2.5-flash-lite',
    'gemini-3-flash',
    'gemini-3.6-flash',
    'gemini-3.7-flash',
    'gemini-3.8-flash',
    'gemini-4-hydrogen',
  ];

  final String apiKey;
  final AiMode mode;
  final String? manualModel;

  final List<GoogleAiClient> _clients;

  // Chỉ khởi tạo khi dùng Manual.
  late final GoogleAiClient _manualClient = GoogleAiClient(
    apiKey: apiKey,
    model: manualModel!,
    firstChunkTimeout: const Duration(seconds: 10),
  );

  String? _activeModel;
  String? _preferredModel;

  AiManager({
    required this.apiKey,
    this.mode = AiMode.auto,
    this.manualModel,
  }) : _clients = freeModels
            .map(
              (model) => GoogleAiClient(
                apiKey: apiKey,
                model: model,
              ),
            )
            .toList() {
    if (mode == AiMode.manual &&
        (manualModel == null || manualModel!.isEmpty)) {
      throw ArgumentError('Manual mode requires a model name.');
    }
  }

  String? get activeModel => _activeModel;

  List<String> get availableModels => List.unmodifiable(freeModels);

  int get modelCount => freeModels.length;

  // Giữ nguyên điều kiện fallback cũ.
  bool _shouldFallback(Object error) {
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

  List<int> _getAttemptOrder() {
    final preferredIndex = freeModels.indexOf(_preferredModel ?? '');

    if (preferredIndex <= 0) {
      return List.generate(_clients.length, (index) => index);
    }

    return [
      preferredIndex,
      ...List.generate(_clients.length, (index) => index)
          .where((index) => index != preferredIndex),
    ];
  }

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

      print(
        '[AI] $manualModel - Completed: '
        '${stopwatch.elapsedMilliseconds} ms',
      );
    } catch (error) {
      print(
        '[AI] $manualModel - Failed after '
        '${stopwatch.elapsedMilliseconds} ms: $error',
      );

      rethrow;
    }
  }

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

            print(
              '[AI] $model - First token: '
              '${stopwatch.elapsedMilliseconds} ms',
            );
          }

          yield chunk;
        }

        print(
          '[AI] $model - Completed: '
          '${stopwatch.elapsedMilliseconds} ms',
        );

        return;
      } catch (error) {
        print(
          '[AI] $model - Failed after '
          '${stopwatch.elapsedMilliseconds} ms: $error',
        );

        errors.add('$model: $error');

        // Không fallback nếu đã có một phần câu trả lời.
        if (receivedChunk) rethrow;

        // Giữ nguyên logic fallback cũ.
        if (!_shouldFallback(error)) rethrow;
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
      return _sendManual(
        messages,
        systemPrompt: systemPrompt,
      );
    }

    return _sendAuto(
      messages,
      systemPrompt: systemPrompt,
    );
  }
}
