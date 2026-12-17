import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:alpha/models/attachment.dart';
import 'package:alpha/models/chat_message.dart';
import 'package:alpha/platform/web_attachment_store.dart';
import 'package:alpha/services/ai_exceptions.dart';
import 'package:alpha/services/openai_compatible_client.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  tearDown(WebAttachmentStore.clear);

  test('Streams OpenAI SSE chunks including reasoning_content and attachments', () async {
    late Map<String, dynamic> capturedBody;
    late String capturedAuth;
    late Uri capturedUri;

    final imageBytes = Uint8List.fromList([0x89, 0x50, 0x4E, 0x47]);
    const virtualPath = 'web://attachments/img1.png';
    WebAttachmentStore.put(virtualPath, imageBytes);

    final mockHttp = MockClient.streaming((request, bodyStream) async {
      capturedUri = request.url;
      capturedAuth = request.headers['Authorization'] ?? '';
      final rawBody = await bodyStream.bytesToString();
      capturedBody = jsonDecode(rawBody) as Map<String, dynamic>;

      final sse = [
        'data: {"choices":[{"delta":{"reasoning_content":"Thinking..."}}]}\n\n',
        'data: {"choices":[{"delta":{"content":"Hello "}}]}\n\n',
        'data: {"choices":[{"delta":{"content":"world!"}}]}\n\n',
        'data: [DONE]\n\n',
      ];
      final stream = Stream<List<int>>.fromIterable(
        sse.map((event) => utf8.encode(event)),
      );
      return http.StreamedResponse(stream, 200);
    });

    final client = OpenAiCompatibleClient(
      apiKey: 'sk-test-123',
      baseUrl: 'https://api.openai.com/v1/',
      model: 'gpt-4o-mini',
      providerId: 'openai',
      httpClient: mockHttp,
    );

    final chunks = await client.sendStream(
      [
        ChatMessage(
          role: ChatRole.user,
          content: 'Inspect this image',
          attachments: const [
            Attachment(
              id: 'img1',
              name: 'img1.png',
              path: virtualPath,
              type: AttachmentType.image,
              mimeType: 'image/png',
            ),
          ],
        ),
      ],
      systemPrompt: 'Be helpful.',
    ).toList();

    expect(capturedUri.toString(), 'https://api.openai.com/v1/chat/completions');
    expect(capturedAuth, 'Bearer sk-test-123');
    expect(capturedBody['model'], 'gpt-4o-mini');
    expect(capturedBody['stream'], isTrue);

    final messages = capturedBody['messages'] as List<dynamic>;
    expect(messages[0]['role'], 'system');
    expect(messages[0]['content'], 'Be helpful.');

    final userParts = messages[1]['content'] as List<dynamic>;
    expect(userParts.any((p) => p['type'] == 'image_url'), isTrue);

    expect(chunks.join(), '<think>Thinking...</think>\n\nHello world!');
  });

  test('Classifies 429 rate limit with Retry-After and 401 auth errors', () async {
    final rateLimitClient = OpenAiCompatibleClient(
      apiKey: 'sk-limit',
      baseUrl: 'https://openrouter.ai/api/v1',
      model: 'openai/gpt-4o-mini',
      providerId: 'openrouter',
      keyId: 'key-1',
      httpClient: MockClient(
        (_) async => http.Response(
          jsonEncode({'error': {'message': 'Rate limit exceeded'}}),
          429,
          headers: {'retry-after': '15'},
        ),
      ),
    );

    await expectLater(
      rateLimitClient.sendStream([
        ChatMessage(role: ChatRole.user, content: 'Hi'),
      ]).toList(),
      throwsA(
        isA<AiProviderException>()
            .having((e) => e.kind, 'kind', AiErrorKind.rateLimited)
            .having((e) => e.retryAfter, 'retryAfter', const Duration(seconds: 15))
            .having((e) => e.coolsDownPair, 'coolsDownPair', isTrue),
      ),
    );

    final authClient = OpenAiCompatibleClient(
      apiKey: 'sk-bad',
      baseUrl: 'https://api.openai.com/v1',
      model: 'gpt-4o-mini',
      providerId: 'openai',
      keyId: 'key-2',
      httpClient: MockClient(
        (_) async => http.Response(
          jsonEncode({'error': {'message': 'Incorrect API key'}}),
          401,
        ),
      ),
    );

    await expectLater(
      authClient.sendStream([
        ChatMessage(role: ChatRole.user, content: 'Hi'),
      ]).toList(),
      throwsA(
        isA<AiProviderException>()
            .having((e) => e.kind, 'kind', AiErrorKind.authInvalid)
            .having((e) => e.disablesWholeKey, 'disablesWholeKey', isTrue),
      ),
    );
  });
}
