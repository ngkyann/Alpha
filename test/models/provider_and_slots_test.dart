import 'package:alpha/models/ai_generation_config.dart';
import 'package:alpha/models/ai_provider_preset.dart';
import 'package:alpha/models/api_key_account.dart';
import 'package:alpha/models/chat_message.dart';
import 'package:alpha/services/ai_client.dart';
import 'package:alpha/services/ai_exceptions.dart';
import 'package:alpha/services/ai_manager.dart';
import 'package:alpha/services/ai_rotation_manager.dart';
import 'package:alpha/services/api_key_pool_service.dart';
import 'package:alpha/services/model_discovery_service.dart';
import 'package:alpha/services/orchestrator.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/test_app_wrapper.dart';

class _FakeClient implements AiClient {
  final String reply;

  _FakeClient(this.reply);

  @override
  Stream<String> sendStream(
    List<ChatMessage> messages, {
    String? systemPrompt,
    AiGenerationConfig? generationConfig,
  }) async* {
    yield reply;
  }
}

void main() {
  setUp(() async {
    await resetTestPreferences();
  });

  test('NVIDIA and major Free-first providers require no URL and auto-detect prefixes', () {
    expect(
      ProviderRegistry.resolveBaseUrl(providerId: ProviderRegistry.nvidiaId),
      'https://integrate.api.nvidia.com/v1',
    );
    expect(
      ProviderRegistry.resolveBaseUrl(providerId: ProviderRegistry.cerebrasId),
      'https://api.cerebras.ai/v1',
    );
    expect(
      ProviderRegistry.resolveBaseUrl(providerId: ProviderRegistry.githubId),
      'https://models.inference.ai.azure.com',
    );
    expect(
      ProviderRegistry.resolveBaseUrl(providerId: ProviderRegistry.huggingfaceId),
      'https://router.huggingface.co/v1',
    );

    expect(
      ProviderRegistry.detectFromApiKey('nvapi-test123')?.id,
      ProviderRegistry.nvidiaId,
    );
    expect(
      ProviderRegistry.detectFromApiKey('csk-test123')?.id,
      ProviderRegistry.cerebrasId,
    );
    expect(
      ProviderRegistry.detectFromApiKey('hf_test123')?.id,
      ProviderRegistry.huggingfaceId,
    );
    expect(
      ProviderRegistry.detectFromApiKey('github_pat_test123')?.id,
      ProviderRegistry.githubId,
    );
    expect(
      ProviderRegistry.detectFromApiKey('pplx-test123')?.id,
      ProviderRegistry.perplexityId,
    );
  });

  test('Two-slot key constraint requires Slot 1 before Slot 2 and promotes cleanly on delete', () {
    const paidFirst = ApiKeyAccount(
      id: 'k_paid',
      providerId: ProviderRegistry.googleId,
      label: 'Gemini Paid',
      apiKey: 'AIzaPaid1',
      tierSlot: KeyTierSlot.paidOnly,
    );

    // Reject Paid Slot 2 when Slot 1 has no key for Google.
    final err = ApiKeyPoolService.validateSlotMutation(
      existingAccounts: const [],
      candidate: paidFirst,
      isVietnamese: false,
    );
    expect(err, isNotNull);

    // Paid key CAN be saved into Slot 1 when user only has a Paid key.
    const openaiPaidInSlot1 = ApiKeyAccount(
      id: 'o_slot1',
      providerId: ProviderRegistry.openaiId,
      label: 'ChatGPT Paid (Slot 1)',
      apiKey: 'sk-proj-paid',
      tierSlot: KeyTierSlot.general,
    );
    expect(
      ApiKeyPoolService.validateSlotMutation(
        existingAccounts: const [],
        candidate: openaiPaidInSlot1,
        isVietnamese: false,
      ),
      isNull,
    );

    // Once Slot 1 exists for Google, Slot 2 Paid is allowed.
    const geminiSlot1 = ApiKeyAccount(
      id: 'k_free',
      providerId: ProviderRegistry.googleId,
      label: 'Gemini Free',
      apiKey: 'AIzaFree1',
      tierSlot: KeyTierSlot.general,
    );
    expect(
      ApiKeyPoolService.validateSlotMutation(
        existingAccounts: const [geminiSlot1],
        candidate: paidFirst,
        isVietnamese: false,
      ),
      isNull,
    );

    // Removing the last Slot 1 key promotes Slot 2 key down to Slot 1.
    final promoted = ApiKeyPoolService.enforceTwoSlotConstraints(const [
      paidFirst,
    ]);
    expect(promoted.single.tierSlot, KeyTierSlot.general);
  });

  test('Sensitivity detection routes normal prompts to Slot 1 and PII prompts to Slot 2 Paid', () async {
    expect(
      Orchestrator.classifyPromptSensitivity(
        'Viết hàm tính tổng hai số trong Dart',
      ),
      isEmpty,
    );
    expect(
      Orchestrator.classifyPromptSensitivity(
        'Đây là thông tin cá nhân CCCD: 012345678912 và email user@example.com',
      ),
      isNotEmpty,
    );

    const slot1Free = ApiKeyAccount(
      id: 'free1',
      providerId: ProviderRegistry.nvidiaId,
      label: 'NVIDIA Free S1',
      apiKey: 'nvapi-1',
      tierSlot: KeyTierSlot.general,
      priority: 0,
    );
    const slot2Paid = ApiKeyAccount(
      id: 'paid2',
      providerId: ProviderRegistry.googleId,
      label: 'Gemini Paid S2',
      apiKey: 'AIza-paid',
      tierSlot: KeyTierSlot.paidOnly,
      priority: 1,
    );
    const models = [
      AvailableAiModel(
        name: 'meta/llama-3.3-70b-instruct',
        displayName: 'Llama 3.3 70B',
        description: '',
        providerId: ProviderRegistry.nvidiaId,
        keyIds: ['free1'],
        category: ModelCategory.textOut,
        status: ModelStatus.available,
        methods: ['chat.completions'],
        isFree: true,
      ),
      AvailableAiModel(
        name: 'gemini-2.5-pro',
        displayName: 'Gemini 2.5 Pro',
        description: '',
        providerId: ProviderRegistry.googleId,
        keyIds: ['paid2'],
        category: ModelCategory.textOut,
        status: ModelStatus.available,
        methods: ['generateContent'],
        isFree: false,
      ),
    ];

    final routedAccounts = <String>[];

    // Normal prompt -> Slot 1 Free.
    final normalMgr = AiRotationManager(
      accounts: const [slot1Free, slot2Paid],
      discoveredModels: models,
      mode: AiMode.auto,
      preferPaidSlot: false,
      clientBuilder: (acc, modelId, {firstChunkTimeout, supportsVision = true}) {
        routedAccounts.add('${acc.id}:${acc.tierSlot.name}');
        return _FakeClient('normal');
      },
    );
    await normalMgr.sendStream([
      ChatMessage(role: ChatRole.user, content: 'Hello'),
    ]).drain<void>();
    expect(routedAccounts.first, 'free1:general');

    routedAccounts.clear();
    // Sensitive prompt -> Slot 2 Paid.
    final sensitiveMgr = AiRotationManager(
      accounts: const [slot1Free, slot2Paid],
      discoveredModels: models,
      mode: AiMode.auto,
      preferPaidSlot: true,
      clientBuilder: (acc, modelId, {firstChunkTimeout, supportsVision = true}) {
        routedAccounts.add('${acc.id}:${acc.tierSlot.name}');
        return _FakeClient('private');
      },
    );
    await sensitiveMgr.sendStream([
      ChatMessage(role: ChatRole.user, content: 'CCCD của tôi là 079123456789'),
    ]).drain<void>();
    expect(routedAccounts.first, 'paid2:paidOnly');
  });

  test('Auto requires at least 1 API key and explicit provider requires its own API key', () async {
    final autoNoKeys = AiRotationManager(
      accounts: const [],
      mode: AiMode.auto,
    );
    await expectLater(
      autoNoKeys.sendStream([
        ChatMessage(role: ChatRole.user, content: 'Hi'),
      ]).drain<void>(),
      throwsA(isA<AiProviderException>()),
    );

    const onlyGoogle = ApiKeyAccount(
      id: 'g1',
      providerId: ProviderRegistry.googleId,
      label: 'Gemini',
      apiKey: 'AIza-demo',
    );
    final grokWithoutGrokKey = AiRotationManager(
      accounts: const [onlyGoogle],
      mode: AiMode.manual,
      manualProviderId: ProviderRegistry.xaiId,
      manualModel: 'grok-3-mini',
    );
    await expectLater(
      grokWithoutGrokKey.sendStream([
        ChatMessage(role: ChatRole.user, content: 'Use Grok'),
      ]).drain<void>(),
      throwsA(
        isA<AiProviderException>().having(
          (e) => e.providerId,
          'providerId',
          ProviderRegistry.xaiId,
        ),
      ),
    );
  });
}
