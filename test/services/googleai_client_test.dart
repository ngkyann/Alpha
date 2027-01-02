import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:alpha/models/ai_generation_config.dart';
import 'package:alpha/models/attachment.dart';
import 'package:alpha/models/chat_message.dart';
import 'package:alpha/platform/web_attachment_store.dart';
import 'package:alpha/services/ai_exceptions.dart';
import 'package:alpha/services/googleai_client.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  tearDown(WebAttachmentStore.clear);

  test('Streams Gemini SSE chunks with x-goog-api-key, config, and image attachment', () async {
    late Uri capturedUri;
    late String capturedApiKeyHeader;
    late Map<String, dynamic> capturedBody;

    final imageBytes = Uint8List.fromList([0x89, 0x50, 0x4E, 0x47]);
    const virtualPath = 'web://attachments/gemini_img.png';
    WebAttachmentStore.put(virtualPath, imageBytes);

    final mockHttp = MockClient.streaming((request, bodyStream) async {
      capturedUri = request.url;
      capturedApiKeyHeader = request.headers['x-goog-api-key'] ?? '';
      capturedBody =
          jsonDecode(await bodyStream.bytesToString()) as Map<String, dynamic>;

      // Split multi-byte UTF-8 Vietnamese text across arbitrary byte boundaries.
      final fullPayload = utf8.encode(
        ': keep-alive\n'
        'data: {"candidates":[{"content":{"parts":[{"text":"Xin "}]}}]}\n\n'
        'data: not-valid-json\n\n'
        'data: {"candidates":[{"content":{"parts":[{"text":"chào Alpha!"}]}}]}\n\n'
        'data: [DONE]\n\n',
      );
      final chunks = <List<int>>[];
      for (var i = 0; i < fullPayload.length; i += 7) {
        final end = (i + 7 < fullPayload.length) ? i + 7 : fullPayload.length;
        chunks.add(fullPayload.sublist(i, end));
      }
      return http.StreamedResponse(Stream.fromIterable(chunks), 200);
    });

    final client = GoogleAiClient(
      apiKey: 'AIza-test-secret-key',
      model: 'gemini-2.5-flash',
      httpClient: mockHttp,
    );

    final output = await client.sendStream(
      [
        ChatMessage(role: ChatRole.assistant, content: 'Previous answer'),
        ChatMessage(
          role: ChatRole.user,
          content: 'Describe this',
          attachments: const [
            Attachment(
              id: 'a1',
              name: 'gemini_img.png',
              path: virtualPath,
              type: AttachmentType.image,
              mimeType: 'image/png',
            ),
          ],
        ),
      ],
      systemPrompt: 'Stay concise.',
      generationConfig: const AiGenerationConfig(
        temperature: 0.4,
        topP: 0.9,
        topK: 32,
        maxOutputTokens: 2048,
      ),
    ).toList();

    expect(
      capturedUri.toString(),
      'https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash:streamGenerateContent?alt=sse',
    );
    expect(capturedUri.queryParameters.containsKey('key'), isFalse);
    expect(capturedApiKeyHeader, 'AIza-test-secret-key');

    expect(capturedBody['systemInstruction']['parts'][0]['text'], 'Stay concise.');
    expect(capturedBody['generationConfig'], {
      'temperature': 0.4,
      'topP': 0.9,
      'topK': 32,
      'maxOutputTokens': 2048,
    });

    final contents = capturedBody['contents'] as List<dynamic>;
    expect(contents[0]['role'], 'model');
    expect(contents[1]['role'], 'user');
    final userParts = contents[1]['parts'] as List<dynamic>;
    expect(userParts.any((p) => p is Map && p.containsKey('inlineData')), isTrue);
    expect(output.join(), 'Xin chào Alpha!');
  });

  test('Retries once without google_search tool when model rejects grounding', () async {
    final payloads = <Map<String, dynamic>>[];

    final mockHttp = MockClient.streaming((request, bodyStream) async {
      final body =
          jsonDecode(await bodyStream.bytesToString()) as Map<String, dynamic>;
      payloads.add(body);

      if (payloads.length == 1) {
        return http.StreamedResponse(
          Stream.value(
            utf8.encode(
              jsonEncode({
                'error': {
                  'message': 'google_search tool is not supported for this model',
                },
              }),
            ),
          ),
          400,
        );
      }
      return http.StreamedResponse(
        Stream.value(
          utf8.encode(
            'data: {"candidates":[{"content":{"parts":[{"text":"Fallback OK"}]}}]}\n\n',
          ),
        ),
        200,
      );
    });

    final client = GoogleAiClient(
      apiKey: 'AIza-key',
      model: 'gemini-custom',
      httpClient: mockHttp,
    );

    final result = await client
        .sendStream(
          [ChatMessage(role: ChatRole.user, content: 'Latest news?')],
          generationConfig: const AiGenerationConfig(webSearchMode: true),
        )
        .join();

    expect(result, 'Fallback OK');
    expect(payloads.length, 2);
    expect(payloads[0].containsKey('tools'), isTrue);
    expect(payloads[1].containsKey('tools'), isFalse);
  });

  test('Does not retry google_search fallback on invalid API key error', () async {
    var callCount = 0;
    final mockHttp = MockClient.streaming((request, _) async {
      callCount++;
      return http.StreamedResponse(
        Stream.value(
          utf8.encode(
            jsonEncode({'error': {'message': 'API_KEY_INVALID'}}),
          ),
        ),
        400,
      );
    });

    final client = GoogleAiClient(
      apiKey: 'bad-key',
      model: 'gemini-2.5-flash',
      httpClient: mockHttp,
    );

    await expectLater(
      client
          .sendStream(
            [ChatMessage(role: ChatRole.user, content: 'Hi')],
            generationConfig: const AiGenerationConfig(webSearchMode: true),
          )
          .toList(),
      throwsA(isA<AiProviderException>()),
    );
    expect(callCount, 1);
  });

  test('Classifies 429 rate limit, 401 auth invalid, and 503 overload', () async {
    final rateLimitClient = GoogleAiClient(
      apiKey: 'AIza-rl',
      model: 'gemini-2.5-flash',
      httpClient: MockClient(
        (_) async => http.Response(
          jsonEncode({'error': {'message': 'Quota exceeded'}}),
          429,
          headers: {'retry-after': '12'},
        ),
      ),
    );
    await expectLater(
      rateLimitClient
          .sendStream([ChatMessage(role: ChatRole.user, content: 'Hi')])
          .toList(),
      throwsA(
        isA<AiProviderException>()
            .having((e) => e.kind, 'kind', AiErrorKind.rateLimited)
            .having(
              (e) => e.retryAfter,
              'retryAfter',
              const Duration(seconds: 12),
            ),
      ),
    );

    final authClient = GoogleAiClient(
      apiKey: 'AIza-bad',
      model: 'gemini-2.5-flash',
      httpClient: MockClient(
        (_) async => http.Response(
          jsonEncode({'error': {'message': 'Unauthenticated'}}),
          401,
        ),
      ),
    );
    await expectLater(
      authClient
          .sendStream([ChatMessage(role: ChatRole.user, content: 'Hi')])
          .toList(),
      throwsA(
        isA<AiProviderException>()
            .having((e) => e.kind, 'kind', AiErrorKind.authInvalid),
      ),
    );

    final serverClient = GoogleAiClient(
      apiKey: 'AIza-ok',
      model: 'gemini-2.5-flash',
      httpClient: MockClient(
        (_) async => http.Response(
          jsonEncode({'error': {'message': 'Service unavailable'}}),
          503,
        ),
      ),
    );
    await expectLater(
      serverClient
          .sendStream([ChatMessage(role: ChatRole.user, content: 'Hi')])
          .toList(),
      throwsA(isA<AiProviderException>()),
    );
  });

  test('Throws AiRequestTimeoutException when firstChunkTimeout expires', () async {
    final stalledController = StreamController<List<int>>();
    addTearDown(stalledController.close);

    final mockHttp = MockClient.streaming((_, _) async {
      return http.StreamedResponse(stalledController.stream, 200);
    });

    final client = GoogleAiClient(
      apiKey: 'AIza-timeout',
      model: 'gemini-2.5-flash',
      firstChunkTimeout: const Duration(milliseconds: 50),
      httpClient: mockHttp,
    );

    await expectLater(
      client
          .sendStream([ChatMessage(role: ChatRole.user, content: 'Hello')])
          .toList(),
      throwsA(isA<AiRequestTimeoutException>()),
    );
  });

  test('Throws immediately when there is no content to send', () async {
    final client = GoogleAiClient(
      apiKey: 'AIza-empty',
      httpClient: MockClient((_) async => throw StateError('Should not call HTTP')),
    );

    await expectLater(
      client.sendStream([ChatMessage(role: ChatRole.user, content: '   ')]).toList(),
      throwsA(isA<Exception>()),
    );
  });
}
