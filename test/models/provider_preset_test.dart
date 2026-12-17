import 'package:alpha/models/ai_provider_preset.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Popular providers resolve base URLs without user URL input', () {
    for (final id in const [
      ProviderRegistry.googleId,
      ProviderRegistry.openaiId,
      ProviderRegistry.openrouterId,
      ProviderRegistry.groqId,
      ProviderRegistry.deepseekId,
      ProviderRegistry.xaiId,
      ProviderRegistry.mistralId,
      ProviderRegistry.anthropicId,
      ProviderRegistry.togetherId,
    ]) {
      final preset = ProviderRegistry.byId(id);
      expect(preset.requiresBaseUrl, isFalse, reason: '$id should not require URL');
      expect(preset.defaultBaseUrl, startsWith('https://'));
    }

    final custom = ProviderRegistry.byId(ProviderRegistry.customId);
    expect(custom.requiresBaseUrl, isTrue);
  });

  test('detectFromApiKey recognizes common API key prefixes', () {
    expect(ProviderRegistry.detectFromApiKey('AIzaSyDemoKey123')?.id, 'google');
    expect(
      ProviderRegistry.detectFromApiKey('sk-or-v1-abcdef')?.id,
      'openrouter',
    );
    expect(ProviderRegistry.detectFromApiKey('gsk_123456')?.id, 'groq');
    expect(ProviderRegistry.detectFromApiKey('sk-ant-api03-xyz')?.id, 'anthropic');
    expect(ProviderRegistry.detectFromApiKey('xai-12345')?.id, 'xai');
    expect(ProviderRegistry.detectFromApiKey('sk-proj-abc')?.id, 'openai');
    expect(ProviderRegistry.detectFromApiKey('random-token'), isNull);
  });

  test('normalizeOpenAiBaseUrl cleans trailing slashes and endpoint suffixes', () {
    expect(
      ProviderRegistry.normalizeOpenAiBaseUrl('https://api.openai.com/v1/'),
      'https://api.openai.com/v1',
    );
    expect(
      ProviderRegistry.normalizeOpenAiBaseUrl(
        'https://my-proxy.dev/v1/chat/completions/',
      ),
      'https://my-proxy.dev/v1',
    );
    expect(
      ProviderRegistry.normalizeOpenAiBaseUrl('http://localhost:11434/v1/models'),
      'http://localhost:11434/v1',
    );
  });
}
