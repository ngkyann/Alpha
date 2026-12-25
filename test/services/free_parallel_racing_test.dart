import 'dart:async';

import 'package:alpha/models/ai_generation_config.dart';
import 'package:alpha/models/ai_provider_preset.dart';
import 'package:alpha/models/api_key_account.dart';
import 'package:alpha/models/chat_message.dart';
import 'package:alpha/services/ai_client.dart';
import 'package:alpha/services/ai_manager.dart';
import 'package:alpha/services/ai_rotation_manager.dart';
import 'package:alpha/services/model_discovery_service.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/test_app_wrapper.dart';

class _ControlledClient implements AiClient {
  final Future<void> Function(
    StreamController<String> controller,
    bool Function() isCancelled,
  )
  runner;
  final void Function()? onCancel;
  final void Function()? onStart;

  _ControlledClient({required this.runner, this.onCancel, this.onStart});

  @override
  Stream<String> sendStream(
    List<ChatMessage> messages, {
    String? systemPrompt,
    AiGenerationConfig? generationConfig,
  }) {
    var cancelled = false;
    late final StreamController<String> ctrl;
    ctrl = StreamController<String>(
      onCancel: () {
        cancelled = true;
        onCancel?.call();
      },
      onListen: () {
        onStart?.call();
        unawaited(runner(ctrl, () => cancelled));
      },
    );
    return ctrl.stream;
  }
}

void main() {
  setUp(() async {
    await resetTestPreferences();
  });

  final freeA = ApiKeyAccount(
    id: 'free-a',
    providerId: ProviderRegistry.googleId,
    label: 'Free A',
    apiKey: 'AIzaTestFreeKeyA123456',
    tierSlot: KeyTierSlot.general,
    customModelIds: const ['gemini-2.5-flash'],
  );

  final freeB = ApiKeyAccount(
    id: 'free-b',
    providerId: ProviderRegistry.openrouterId,
    label: 'Free B',
    apiKey: 'sk-or-test-free-key-b',
    tierSlot: KeyTierSlot.general,
    customModelIds: const ['meta-llama/llama-3.3-70b-instruct:free'],
  );

  final paidA = ApiKeyAccount(
    id: 'paid-a',
    providerId: ProviderRegistry.openaiId,
    label: 'Paid A',
    apiKey: 'sk-test-paid-key-a',
    tierSlot: KeyTierSlot.paidOnly,
    customModelIds: const ['gpt-4.1-mini'],
  );

  final paidB = ApiKeyAccount(
    id: 'paid-b',
    providerId: ProviderRegistry.googleId,
    label: 'Paid B',
    apiKey: 'AIzaTestPaidKeyB123456',
    tierSlot: KeyTierSlot.paidOnly,
    customModelIds: const ['gemini-2.5-pro'],
  );

  test(
    'Free Slot 1 Auto mode races verified-free distinct-key candidates concurrently, fastest wins, and loser is cancelled',
    () async {
      final started = <String>[];
      final cancelled = <String>[];

      final manager = AiRotationManager(
        accounts: [freeA, freeB],
        discoveredModels: const [
          AvailableAiModel(
            name: 'gemini-2.5-flash',
            displayName: 'Gemini 2.5 Flash',
            description: '',
            providerId: ProviderRegistry.googleId,
            category: ModelCategory.textOut,
            status: ModelStatus.available,
            methods: ['generateContent'],
            isFree: true,
          ),
          AvailableAiModel(
            name: 'meta-llama/llama-3.3-70b-instruct:free',
            displayName: 'Llama 3.3 Free',
            description: '',
            providerId: ProviderRegistry.openrouterId,
            category: ModelCategory.textOut,
            status: ModelStatus.available,
            methods: ['chat.completions'],
            isFree: true,
          ),
        ],
        mode: AiMode.auto,
        strategy: RotationStrategy.priorityOrder,
        clientBuilder: (account, modelId, {firstChunkTimeout, supportsVision = true}) {
          return _ControlledClient(
            onStart: () => started.add(account.id),
            onCancel: () => cancelled.add(account.id),
            runner: (ctrl, isCancelled) async {
              if (account.id == 'free-a') {
                // Slow candidate that should lose and be cancelled.
                await Future<void>.delayed(const Duration(milliseconds: 220));
                if (!isCancelled() && !ctrl.isClosed) {
                  ctrl.add('slow-a');
                  await ctrl.close();
                }
              } else {
                // Fast candidate wins immediately.
                await Future<void>.delayed(const Duration(milliseconds: 25));
                if (!isCancelled() && !ctrl.isClosed) {
                  ctrl.add('fast-');
                  ctrl.add('b');
                  await ctrl.close();
                }
              }
            },
          );
        },
      );

      final output = await manager
          .sendStream([ChatMessage(role: ChatRole.user, content: 'hi')])
          .join();

      expect(output, 'fast-b');
      expect(started, containsAll(['free-a', 'free-b']));
      expect(cancelled, contains('free-a'));
      expect(manager.activeRoute.value?.keyId, 'free-b');
    },
  );

  test('Slot 1 Paid or unknown-price models never race in parallel', () async {
    final started = <String>[];
    final manager = AiRotationManager(
      accounts: [freeA, freeB],
      // No discoveredModels / isFree unknown -> must run sequentially, never race.
      mode: AiMode.auto,
      strategy: RotationStrategy.priorityOrder,
      clientBuilder: (account, modelId, {firstChunkTimeout, supportsVision = true}) {
        return _ControlledClient(
          onStart: () => started.add(account.id),
          runner: (ctrl, isCancelled) async {
            ctrl.add('single-ok');
            await ctrl.close();
          },
        );
      },
    );

    final output = await manager
        .sendStream([ChatMessage(role: ChatRole.user, content: 'hi')])
        .join();

    expect(output, 'single-ok');
    expect(started, ['free-a']);
  });

  test('Paid Slot 2 never races in parallel even in Auto mode', () async {
    final started = <String>[];
    final manager = AiRotationManager(
      accounts: [paidA, paidB],
      mode: AiMode.auto,
      preferPaidSlot: true,
      clientBuilder: (account, modelId, {firstChunkTimeout, supportsVision = true}) {
        return _ControlledClient(
          onStart: () => started.add(account.id),
          runner: (ctrl, isCancelled) async {
            await Future<void>.delayed(const Duration(milliseconds: 10));
            ctrl.add('paid-ok');
            await ctrl.close();
          },
        );
      },
    );

    final output = await manager
        .sendStream([ChatMessage(role: ChatRole.user, content: 'secret')])
        .join();

    expect(output, 'paid-ok');
    expect(started, ['paid-a']);
  });

  test('Manual mode never races in parallel', () async {
    final started = <String>[];
    final manager = AiRotationManager(
      accounts: [freeA, freeB],
      mode: AiMode.manual,
      manualModel: 'gemini-2.5-flash',
      manualProviderId: ProviderRegistry.googleId,
      clientBuilder: (account, modelId, {firstChunkTimeout, supportsVision = true}) {
        return _ControlledClient(
          onStart: () => started.add('${account.id}::$modelId'),
          runner: (ctrl, isCancelled) async {
            ctrl.add('manual-ok');
            await ctrl.close();
          },
        );
      },
    );

    final output = await manager
        .sendStream([ChatMessage(role: ChatRole.user, content: 'hi')])
        .join();

    expect(output, 'manual-ok');
    expect(started, hasLength(1));
  });

  test(
    'When all raced free candidates fail pre-chunk, manager falls back sequentially',
    () async {
      final started = <String>[];
      final freeC = ApiKeyAccount(
        id: 'free-c',
        providerId: ProviderRegistry.groqId,
        label: 'Free C',
        apiKey: 'gsk_test_free_c_123456',
        tierSlot: KeyTierSlot.general,
        customModelIds: const ['llama-3.3-70b-versatile'],
      );
      final freeD = ApiKeyAccount(
        id: 'free-d',
        providerId: ProviderRegistry.deepseekId,
        label: 'Free D',
        apiKey: 'sk-test-free-d-123456',
        tierSlot: KeyTierSlot.general,
        customModelIds: const ['deepseek-chat'],
      );

      final manager = AiRotationManager(
        accounts: [freeA, freeB, freeC, freeD],
        discoveredModels: const [
          AvailableAiModel(
            name: 'gemini-2.5-flash',
            displayName: 'Gemini 2.5 Flash',
            description: '',
            providerId: ProviderRegistry.googleId,
            category: ModelCategory.textOut,
            status: ModelStatus.available,
            methods: ['generateContent'],
            isFree: true,
          ),
          AvailableAiModel(
            name: 'meta-llama/llama-3.3-70b-instruct:free',
            displayName: 'Llama 3.3 Free',
            description: '',
            providerId: ProviderRegistry.openrouterId,
            category: ModelCategory.textOut,
            status: ModelStatus.available,
            methods: ['chat.completions'],
            isFree: true,
          ),
          AvailableAiModel(
            name: 'llama-3.3-70b-versatile',
            displayName: 'Groq Llama 3.3',
            description: '',
            providerId: ProviderRegistry.groqId,
            category: ModelCategory.textOut,
            status: ModelStatus.available,
            methods: ['chat.completions'],
            isFree: true,
          ),
          AvailableAiModel(
            name: 'deepseek-chat',
            displayName: 'DeepSeek Chat',
            description: '',
            providerId: ProviderRegistry.deepseekId,
            category: ModelCategory.textOut,
            status: ModelStatus.available,
            methods: ['chat.completions'],
            isFree: false,
          ),
        ],
        mode: AiMode.auto,
        strategy: RotationStrategy.priorityOrder,
        clientBuilder: (account, modelId, {firstChunkTimeout, supportsVision = true}) {
          return _ControlledClient(
            onStart: () => started.add(account.id),
            runner: (ctrl, isCancelled) async {
              if (account.id == 'free-d') {
                ctrl.add('fallback-ok');
                await ctrl.close();
              } else {
                ctrl.addError(Exception('HTTP 429 rate limit'));
                await ctrl.close();
              }
            },
          );
        },
      );

      final output = await manager
          .sendStream([ChatMessage(role: ChatRole.user, content: 'hi')])
          .join();

      expect(output, 'fallback-ok');
      expect(started, containsAll(['free-a', 'free-b', 'free-c', 'free-d']));
      expect(manager.activeRoute.value?.keyId, 'free-d');
    },
  );
}
