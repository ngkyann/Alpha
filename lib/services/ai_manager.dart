import '../models/chat_message.dart';
import 'ai_client.dart';
import 'googleai_client.dart';

class AiManager implements AiClient {
  // ==========================================
  // MODEL CONFIGURATION
  // ==========================================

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

  final List<GoogleAiClient> _clients;

  String? _activeModel;

  AiManager({required String apiKey})
      : _clients = freeModels
            .map(
              (model) => GoogleAiClient(
                apiKey: apiKey,
                model: model,
              ),
            )
            .toList();

  // ==========================================
  // PUBLIC GETTERS
  // ==========================================

  String? get activeModel => _activeModel;

  List<String> get availableModels => List.unmodifiable(freeModels);

  int get modelCount => freeModels.length;

  // ==========================================
  // ERROR HANDLING
  // ==========================================

  bool _shouldFallback(Object error) {
    final message = error.toString().toLowerCase();

    // Quota / rate limit
    if (message.contains('429') ||
        message.contains('resource_exhausted') ||
        message.contains('quota exceeded') ||
        message.contains('rate_limit')) {
      return true;
    }

    // Temporary server errors
    if (message.contains('500') ||
        message.contains('502') ||
        message.contains('503') ||
        message.contains('504') ||
        message.contains('unavailable') ||
        message.contains('overloaded')) {
      return true;
    }

    // Unsupported / unavailable model
    if (message.contains('404') ||
        message.contains('model not found') ||
        message.contains('not supported')) {
      return true;
    }

    return false;
  }

  // ==========================================
  // STREAMING WITH AUTOMATIC FALLBACK
  // ==========================================

  @override
  Stream<String> sendStream(
    List<ChatMessage> messages, {
    String? systemPrompt,
  }) async* {
    final errors = <String>[];

    _activeModel = null;

    for (int i = 0; i < _clients.length; i++) {
      final client = _clients[i];
      final model = freeModels[i];

      bool receivedChunk = false;

      try {
        await for (final chunk in client.sendStream(
          messages,
          systemPrompt: systemPrompt,
        )) {
          if (chunk.isNotEmpty) {
            receivedChunk = true;
            _activeModel = model;

            yield chunk;
          }
        }

        // Model completed successfully.
        return;
      } catch (error) {
        errors.add('$model: $error');

        // Do not restart after partial output.
        if (receivedChunk) {
          rethrow;
        }

        // Only fallback for recoverable errors.
        if (!_shouldFallback(error)) {
          rethrow;
        }

        // Try next model.
        continue;
      }
    }

    _activeModel = null;

    throw Exception(
      'All configured AI models are unavailable.\n'
      '${errors.join('\n')}',
    );
  }
}
