import 'package:googleai_dart/googleai_dart.dart';
import '../models/chat_message.dart';
import 'ai_client.dart';

class GoogleAiClient implements AiClient {
  final String apiKey;
  final String model;
  late final GoogleAIClient _client;

  GoogleAiClient({required this.apiKey, this.model = 'gemini-2.5-flash-lite'}) {
    _client = GoogleAIClient(
      config: GoogleAIConfig(authProvider: ApiKeyProvider(apiKey)),
    );
  }

  @override
  Stream<String> sendStream(
    List<ChatMessage> messages, {
    String? systemPrompt,
  }) async* {
    final contents = <Content>[];

    // 1. Chèn System Prompt nếu có (dành cho ATL)
    if (systemPrompt != null && systemPrompt.isNotEmpty) {
      contents.add(Content(
        role: 'user',
        parts: [Part.text(systemPrompt)],
      ));
      contents.add(Content(
        role: 'model',
        parts: [Part.text('Đã hiểu quy tắc ATL. Tôi sẽ tuân thủ.')],
      ));
    }

    // 2. Chèn lịch sử chat
    for (final m in messages) {
      contents.add(Content(
        role: m.role == ChatRole.user ? 'user' : 'model',
        parts: [Part.text(m.content)],
      ));
    }

    // 3. Gọi API (phần còn lại giữ nguyên)
    final stream = _client.models.streamGenerateContent(
      model: model,
      request: GenerateContentRequest(
        contents: contents,
        generationConfig: GenerationConfig(
          thinkingConfig:
              ThinkingConfig(thinkingBudget: 0, includeThoughts: false),
        ),
      ),
    );

    await for (final response in stream) {
      final text = response.text;
      if (text != null && text.isNotEmpty) {
        yield text;
      }
    }
  }
}
