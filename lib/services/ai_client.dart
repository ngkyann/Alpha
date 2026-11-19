import '../models/chat_message.dart';

abstract class AiClient {
  Stream<String> sendStream(
    List<ChatMessage> messages, {
    String? systemPrompt,
  });
}
