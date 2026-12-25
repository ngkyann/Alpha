import 'package:alpha/models/ai_generation_config.dart';
import 'package:alpha/models/chat_message.dart';
import 'package:alpha/models/conversation.dart';
import 'package:alpha/services/ai_client.dart';
import 'package:alpha/services/context_compression_service.dart';
import 'package:alpha/services/topic_title_service.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/test_app_wrapper.dart';

class _FakeTitleClient implements AiClient {
  final List<String> replies;
  final List<String> receivedPrompts = [];
  int callCount = 0;

  _FakeTitleClient(this.replies);

  @override
  Stream<String> sendStream(
    List<ChatMessage> messages, {
    String? systemPrompt,
    AiGenerationConfig? generationConfig,
  }) async* {
    receivedPrompts.add(messages.first.content);
    final idx = callCount < replies.length ? callCount : replies.length - 1;
    callCount++;
    yield replies[idx];
  }
}

void main() {
  setUp(() async {
    await resetTestPreferences();
  });

  test('enforces strict 10-prompt cooldown per conversation', () async {
    final service = TopicTitleService();

    expect(
      await service.remainingPromptsUntilRetitle(
        conversationId: 'c1',
        userPromptCount: 0,
      ),
      1,
    );
    expect(
      await service.remainingPromptsUntilRetitle(
        conversationId: 'c1',
        userPromptCount: 2,
      ),
      0,
    );

    await service.markRetitled(conversationId: 'c1', userPromptCount: 2);

    expect(
      await service.remainingPromptsUntilRetitle(
        conversationId: 'c1',
        userPromptCount: 11,
      ),
      1,
    );
    expect(
      await service.remainingPromptsUntilRetitle(
        conversationId: 'c1',
        userPromptCount: 12,
      ),
      0,
    );
  });

  test('sanitizes AI titles and strips filler prefixes cleanly', () {
    expect(
      TopicTitleService.sanitizeTitle('  # "Title: Flutter State Guide."\nExtra line'),
      'Flutter State Guide',
    );
    expect(
      TopicTitleService.sanitizeTitle('Cuộc trò chuyện về tối ưu tốc độ stream.'),
      'tối ưu tốc độ stream',
    );
    expect(
      TopicTitleService.sanitizeTitle(
        '```Tối ưu hiệu năng ứng dụng Flutter trên web rất dài và vượt quá giới hạn ký tự cho phép```',
      ),
      endsWith('...'),
    );
  });

  test('compresses full conversation context first on long chats before titling', () async {
    final client = _FakeTitleClient([
      '- Người dùng xây dựng ứng dụng Flutter đa nền tảng Alpha.\n- Đang tối ưu tốc độ stream và tạo tên hội thoại tự động.',
      '"Tối ưu stream & đặt tên AI"',
    ]);
    final conv = Conversation(
      id: 'c-long',
      title: 'Cuộc trò chuyện mới',
      createdAt: 1,
      updatedAt: 2,
      contextSummary: 'Khởi đầu dự án Alpha BYOK.',
    );
    final longMessages = [
      for (var i = 0; i < 8; i++)
        ChatMessage(
          id: 'm$i',
          role: i.isEven ? ChatRole.user : ChatRole.assistant,
          content: 'Lượt trao đổi số $i về thiết kế ứng dụng Flutter Alpha và tối ưu stream.',
        ),
    ];

    final generated = await TopicTitleService().generateTitle(
      messages: longMessages,
      client: client,
      isVi: true,
      conversation: conv,
      compressionService: ContextCompressionService(),
    );

    // Stage 1 compressed full context; Stage 2 generated the title from summary.
    expect(client.callCount, 2);
    expect(client.receivedPrompts.first, contains('Khởi đầu dự án Alpha BYOK.'));
    expect(client.receivedPrompts[1], contains('ứng dụng Flutter đa nền tảng Alpha'));
    expect(generated, 'Tối ưu stream & đặt tên AI');
  });
}
