import 'package:alpha/models/ai_generation_config.dart';
import 'package:alpha/models/ai_provider_preset.dart';
import 'package:alpha/models/api_key_account.dart';
import 'package:alpha/models/chat_message.dart';
import 'package:alpha/services/ai_client.dart';
import 'package:alpha/services/ai_exceptions.dart';
import 'package:alpha/services/ai_manager.dart';
import 'package:alpha/services/ai_rotation_manager.dart';
import 'package:alpha/services/model_discovery_service.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/test_app_wrapper.dart';

class _ScriptedClient implements AiClient {
  final Future<List<String>> Function() run;

  _ScriptedClient(this.run);

  @override
  Stream<String> sendStream(
    List<ChatMessage> messages, {
    String? systemPrompt,
    AiGenerationConfig? generationConfig,
  }) async* {
    final chunks = await run();
    for (final c in chunks) {
      yield c;
    }
  }
}

void main() {
  setUp(() async {
    await resetTestPreferences();
  });

  const g1 = ApiKeyAccount(
    id: 'g1',
    providerId: ProviderRegistry.googleId,
    label: 'Gemini #1',
    apiKey: 'AIza-1',
    priority: 0,
  );
  const g2 = ApiKeyAccount(
    id: 'g2',
    providerId: ProviderRegistry.googleId,
    label: 'Gemini #2',
    apiKey: 'AIza-2',
    priority: 1,
  );
  const o1 = ApiKeyAccount(
    id: 'o1',
    providerId: ProviderRegistry.openaiId,
    label: 'OpenAI #1',
    apiKey: 'sk-1',
    priority: 2,
  );

  final models = const [
    AvailableAiModel(
      name: 'gemini-2.5-flash',
      displayName: 'Gemini 2.5 Flash',
      description: '',
      providerId: ProviderRegistry.googleId,
      keyIds: ['g1', 'g2'],
      category: ModelCategory.textOut,
      status: ModelStatus.available,
      methods: ['generateContent'],
    ),
    AvailableAiModel(
      name: 'gpt-4o-mini',
      displayName: 'GPT-4o Mini',
      description: '',
      providerId: ProviderRegistry.openaiId,
      keyIds: ['o1'],
      category: ModelCategory.textOut,
      status: ModelStatus.available,
      methods: ['chat.completions'],
    ),
  ];

  test('Smart fallback rotates to second key on 429, then falls back across providers', () async {
    final attempts = <String>[];
    var now = DateTime(2026, 12, 16, 12, 0);

    final manager = AiRotationManager(
      accounts: const [g1, g2, o1],
      discoveredModels: models,
      mode: AiMode.auto,
      strategy: RotationStrategy.smartFallback,
      enableParallelFreeRace: false,
      clock: () => now,
      clientBuilder: (account, modelId, {firstChunkTimeout, supportsVision = true}) {
        attempts.add('${account.id}:$modelId');
        return _ScriptedClient(() async {
          if (account.id == 'g1') {
            throw const AiProviderException(
              kind: AiErrorKind.rateLimited,
              message: '429 rate limited',
              statusCode: 429,
            );
          }
          if (account.id == 'g2') {
            return ['Response from Gemini #2'];
          }
          return ['Response from OpenAI'];
        });
      },
    );

    final reply = await manager.sendStream([
      ChatMessage(role: ChatRole.user, content: 'Hello'),
    ]).join();

    expect(reply, 'Response from Gemini #2');
    expect(attempts, ['g1:gemini-2.5-flash', 'g2:gemini-2.5-flash']);
    expect(manager.activeRoute.value?.keyId, 'g2');
    expect(manager.activeRoute.value?.didFallback, isTrue);

    // Next request skips cooling g1 and goes straight to preferred/healthy g2.
    attempts.clear();
    final reply2 = await manager.sendStream([
      ChatMessage(role: ChatRole.user, content: 'Again'),
    ]).join();
    expect(reply2, 'Response from Gemini #2');
    expect(attempts, ['g2:gemini-2.5-flash']);
  });

  test('Auth error 401 cools down whole key and routes to next provider', () async {
    final attempts = <String>[];
    final manager = AiRotationManager(
      accounts: const [g1, o1],
      discoveredModels: [models.first, models.last],
      mode: AiMode.auto,
      clientBuilder: (account, modelId, {firstChunkTimeout, supportsVision = true}) {
        attempts.add('${account.id}:$modelId');
        return _ScriptedClient(() async {
          if (account.id == 'g1') {
            throw const AiProviderException(
              kind: AiErrorKind.authInvalid,
              message: 'Invalid API key',
              statusCode: 401,
            );
          }
          return ['Fallback OpenAI OK'];
        });
      },
    );

    final reply = await manager.sendStream([
      ChatMessage(role: ChatRole.user, content: 'Hi'),
    ]).join();

    expect(reply, 'Fallback OpenAI OK');
    expect(manager.isKeyCoolingDown('g1'), isTrue);
    expect(manager.keyErrors['g1']?.kind, AiErrorKind.authInvalid);
  });

  test('Round-robin distributes requests across keys and Manual mode still rotates keys on 429', () async {
    final roundRobinHits = <String>[];
    final rrManager = AiRotationManager(
      accounts: const [g1, g2],
      discoveredModels: [models.first],
      mode: AiMode.auto,
      strategy: RotationStrategy.roundRobin,
      enableParallelFreeRace: false,
      clientBuilder: (account, modelId, {firstChunkTimeout, supportsVision = true}) {
        roundRobinHits.add(account.id);
        return _ScriptedClient(() async => ['ok']);
      },
    );

    await rrManager.sendStream([ChatMessage(role: ChatRole.user, content: '1')]).join();
    await rrManager.sendStream([ChatMessage(role: ChatRole.user, content: '2')]).join();
    await rrManager.sendStream([ChatMessage(role: ChatRole.user, content: '3')]).join();
    expect(roundRobinHits, ['g1', 'g2', 'g1']);

    // Manual mode pinned to gemini-2.5-flash still rotates g1 -> g2 when g1 is rate limited.
    final manualHits = <String>[];
    final manualManager = AiRotationManager(
      accounts: const [g1, g2],
      discoveredModels: [models.first],
      mode: AiMode.manual,
      manualModel: 'gemini-2.5-flash',
      clientBuilder: (account, modelId, {firstChunkTimeout, supportsVision = true}) {
        manualHits.add(account.id);
        return _ScriptedClient(() async {
          if (account.id == 'g1') {
            throw const AiProviderException(
              kind: AiErrorKind.rateLimited,
              message: '429',
              statusCode: 429,
            );
          }
          return ['manual rotated ok'];
        });
      },
    );

    final manualReply = await manualManager.sendStream([
      ChatMessage(role: ChatRole.user, content: 'test'),
    ]).join();
    expect(manualReply, 'manual rotated ok');
    expect(manualHits, ['g1', 'g2']);
  });
}
