import 'dart:convert';

import 'package:alpha/models/ai_provider_preset.dart';
import 'package:alpha/models/api_key_account.dart';
import 'package:alpha/services/ai_exceptions.dart';
import 'package:alpha/services/model_discovery_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import '../helpers/test_app_wrapper.dart';

void main() {
  setUp(() async {
    await resetTestPreferences();
  });

  test('Google model discovery uses 0 completion POST calls and filters non-chat models', () async {
    var postCalls = 0;
    var getCalls = 0;

    final client = MockClient((request) async {
      if (request.method == 'POST') {
        postCalls++;
        return http.Response('Should never probe!', 500);
      }
      getCalls++;
      return http.Response(
        jsonEncode({
          'models': [
            {
              'name': 'models/gemini-2.5-flash',
              'displayName': 'Gemini 2.5 Flash',
              'supportedGenerationMethods': ['generateContent'],
              'inputTokenLimit': 1048576,
            },
            {
              'name': 'models/imagen-3.0-generate-002',
              'displayName': 'Imagen 3',
              'supportedGenerationMethods': ['predict'],
            },
            {
              'name': 'models/veo-2.0-generate-001',
              'displayName': 'Veo 2',
              'supportedGenerationMethods': ['generateVideos'],
            },
            {
              'name': 'models/text-embedding-004',
              'displayName': 'Text Embedding 004',
              'supportedGenerationMethods': ['embedContent'],
            },
            {
              'name': 'models/gemini-2.5-flash-native-audio-dialog',
              'displayName': 'Gemini Audio',
              'supportedGenerationMethods': ['bidiGenerateContent'],
            },
          ],
        }),
        200,
      );
    });

    final service = ModelDiscoveryService(httpClient: client);
    final account = const ApiKeyAccount(
      id: 'g1',
      providerId: ProviderRegistry.googleId,
      label: 'Google 1',
      apiKey: 'AIzaSyMock123',
    );

    final models = await service.getModelsForAccount(account, forceRefresh: true);

    expect(postCalls, 0);
    expect(getCalls, 1);

    final chatModels = models.where((m) => m.isUsableChatModel).toList();
    expect(chatModels.map((m) => m.name), ['gemini-2.5-flash']);
    expect(chatModels.first.status, ModelStatus.available);
    expect(chatModels.first.contextLength, 1048576);
    expect(chatModels.first.verificationSource, ModelVerificationSource.metadata);
  });

  test('OpenRouter & OpenAI discovery filters chat models, free tier, vision, and reasoning with 0 POSTs', () async {
    var postCalls = 0;

    final client = MockClient((request) async {
      if (request.method == 'POST') {
        postCalls++;
        return http.Response('No probing allowed', 500);
      }
      if (request.url.host.contains('openrouter.ai')) {
        return http.Response(
          jsonEncode({
            'data': [
              {
                'id': 'deepseek/deepseek-r1:free',
                'name': 'DeepSeek R1 Free',
                'context_length': 64000,
                'architecture': {
                  'input_modalities': ['text'],
                  'output_modalities': ['text'],
                },
                'pricing': {'prompt': '0', 'completion': '0'},
              },
              {
                'id': 'openai/gpt-4o',
                'name': 'GPT-4o',
                'context_length': 128000,
                'architecture': {
                  'input_modalities': ['text', 'image'],
                  'output_modalities': ['text'],
                },
                'pricing': {'prompt': '0.0000025', 'completion': '0.00001'},
              },
              {
                'id': 'black-forest-labs/flux-pro',
                'name': 'FLUX Pro',
                'architecture': {
                  'input_modalities': ['text'],
                  'output_modalities': ['image'],
                },
              },
            ],
          }),
          200,
        );
      }
      return http.Response(
        jsonEncode({
          'data': [
            {'id': 'gpt-4o-mini'},
            {'id': 'o4-mini'},
            {'id': 'whisper-1'},
            {'id': 'tts-1'},
            {'id': 'dall-e-3'},
            {'id': 'text-embedding-3-small'},
          ],
        }),
        200,
      );
    });

    final service = ModelDiscoveryService(httpClient: client);
    final openRouter = const ApiKeyAccount(
      id: 'or1',
      providerId: ProviderRegistry.openrouterId,
      label: 'OpenRouter',
      apiKey: 'sk-or-v1-abc',
      priority: 0,
    );
    final openAi = const ApiKeyAccount(
      id: 'oa1',
      providerId: ProviderRegistry.openaiId,
      label: 'OpenAI',
      apiKey: 'sk-proj-abc',
      priority: 1,
    );

    final poolModels = await service.getModelsForPool(
      [openRouter, openAi],
      forceRefresh: true,
    );

    expect(postCalls, 0);

    final chatModels = poolModels.where((m) => m.isUsableChatModel).toList();
    expect(
      chatModels.map((m) => m.name),
      containsAll(['deepseek/deepseek-r1:free', 'openai/gpt-4o', 'gpt-4o-mini', 'o4-mini']),
    );
    expect(
      chatModels.map((m) => m.name),
      isNot(contains('black-forest-labs/flux-pro')),
    );
    expect(chatModels.map((m) => m.name), isNot(contains('whisper-1')));
    expect(chatModels.map((m) => m.name), isNot(contains('tts-1')));
    expect(chatModels.map((m) => m.name), isNot(contains('dall-e-3')));
    expect(
      chatModels.map((m) => m.name),
      isNot(contains('text-embedding-3-small')),
    );

    final r1 = chatModels.firstWhere((m) => m.name == 'deepseek/deepseek-r1:free');
    expect(r1.isFree, isTrue);
    expect(r1.supportsReasoning, isTrue);

    final gpt4o = chatModels.firstWhere((m) => m.name == 'openai/gpt-4o');
    expect(gpt4o.isFree, isFalse);
    expect(gpt4o.supportsVision, isTrue);
    expect(gpt4o.contextLength, 128000);
  });

  test('validateAccountZeroToken and passive runtime health work with 0 wasted tokens', () async {
    var postCalls = 0;
    final client = MockClient((request) async {
      if (request.method == 'POST') postCalls++;
      if (request.headers['Authorization'] == 'Bearer sk-bad') {
        return http.Response('{"error":{"message":"Invalid key"}}', 401);
      }
      return http.Response(
        jsonEncode({
          'data': [
            {'id': 'gpt-4o-mini'},
            {'id': 'gpt-4.1-mini'},
          ],
        }),
        200,
      );
    });

    final service = ModelDiscoveryService(httpClient: client);
    const badAccount = ApiKeyAccount(
      id: 'bad',
      providerId: ProviderRegistry.openaiId,
      label: 'Bad',
      apiKey: 'sk-bad',
    );
    const goodAccount = ApiKeyAccount(
      id: 'good',
      providerId: ProviderRegistry.openaiId,
      label: 'Good',
      apiKey: 'sk-good',
    );

    final badRes = await service.validateAccountZeroToken(badAccount);
    expect(badRes.ok, isFalse);
    expect(badRes.errorKind, AiErrorKind.authInvalid);

    final goodRes = await service.validateAccountZeroToken(goodAccount);
    expect(goodRes.ok, isTrue);
    expect(goodRes.chatModelCount, 2);

    // Simulate passive runtime 404 learned during real chat turn.
    await service.recordRuntimeStatus(
      goodAccount,
      'gpt-4.1-mini',
      ModelStatus.unavailable,
    );

    final cached = await service.getModelsForAccount(goodAccount);
    final usable = cached.where((m) => m.isUsableChatModel).map((m) => m.name);
    expect(usable, ['gpt-4o-mini']);
    expect(postCalls, 0);
  });
}
