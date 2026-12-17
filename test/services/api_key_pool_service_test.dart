import 'package:alpha/core/constants.dart';
import 'package:alpha/models/ai_provider_preset.dart';
import 'package:alpha/models/api_key_account.dart';
import 'package:alpha/services/api_key_pool_service.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/test_app_wrapper.dart';

void main() {
  test('Migrates legacy single gemini_api_key into multi-key pool automatically', () async {
    await resetTestPreferences({PreferenceKeys.apiKey: 'AIzaLegacyKey999'});

    final poolService = ApiKeyPoolService();
    final loaded = await poolService.loadAccounts();

    expect(loaded.length, 1);
    expect(loaded.first.providerId, ProviderRegistry.googleId);
    expect(loaded.first.apiKey, 'AIzaLegacyKey999');
    expect(loaded.first.enabled, isTrue);
  });

  test('parseBatchInput detects providers, custom labels, and duplicates', () async {
    await resetTestPreferences();
    final poolService = ApiKeyPoolService();

    const existing = [
      ApiKeyAccount(
        id: 'existing-1',
        providerId: ProviderRegistry.googleId,
        label: 'Google 1',
        apiKey: 'AIzaExistingKey111',
      ),
    ];

    const batchText = '''
# Comment line ignored
AIzaExistingKey111
AIzaNewGeminiKey222
sk-or-v1-openrouter999
groq: gsk_groqkey123
deepseek | DeepSeek Main | sk-deepseekkey456
gsk_groqkey123
''';

    final candidates = poolService.parseBatchInput(
      batchText,
      existingAccounts: existing,
    );

    expect(candidates.length, 6);
    expect(candidates[0].isDuplicate, isTrue);
    expect(candidates[0].selected, isFalse);

    expect(candidates[1].providerId, ProviderRegistry.googleId);
    expect(candidates[1].isDuplicate, isFalse);

    expect(candidates[2].providerId, ProviderRegistry.openrouterId);
    expect(candidates[3].providerId, ProviderRegistry.groqId);
    expect(candidates[4].providerId, ProviderRegistry.deepseekId);
    expect(candidates[4].label, 'DeepSeek Main');

    // Duplicate within the same batch paste.
    expect(candidates[5].isDuplicate, isTrue);
    expect(candidates[5].selected, isFalse);

    final materialized = poolService.materializeCandidates(
      candidates,
      startPriority: existing.length,
    );
    expect(materialized.length, 4);
    expect(materialized.first.priority, 1);
  });
}
