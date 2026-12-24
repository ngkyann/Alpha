import '../models/ai_generation_config.dart';
import '../models/chat_message.dart';

abstract class AiClient {
  Stream<String> sendStream(
    List<ChatMessage> messages, {
    String? systemPrompt,
    AiGenerationConfig? generationConfig,
  });
}
