import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../core/api_key_fingerprint.dart';
import '../core/constants.dart';
import '../models/ai_provider_preset.dart';
import '../models/api_key_account.dart';
import 'secure_secret_store.dart';

/// Persists, migrates, and parses multiple API keys for model/key rotation.
class ApiKeyPoolService {
  static const Uuid _uuid = Uuid();

  Future<List<ApiKeyAccount>> loadAccounts() async {
    final prefs = await SharedPreferences.getInstance();
    final rawPool = await SecureSecretStore.readWithLegacyMigration(
      PreferenceKeys.apiKeyPool,
      prefs: prefs,
    );

    if (rawPool != null && rawPool.trim().isNotEmpty) {
      try {
        final decoded = jsonDecode(rawPool);
        if (decoded is List) {
          final accounts = decoded
              .whereType<Map>()
              .map(
                (item) => ApiKeyAccount.fromJson(
                  Map<String, dynamic>.from(item),
                ),
              )
              .toList();
          accounts.sort((a, b) => a.priority.compareTo(b.priority));
          return accounts;
        }
      } catch (e) {
        debugPrint('[ApiKeyPoolService] Corrupt pool JSON, falling back: $e');
        // Fall through to legacy migration if pool JSON is corrupted.
      }
    }

    // Automatic migration from single legacy plaintext Gemini API key.
    final legacyKey = prefs.getString(PreferenceKeys.apiKey)?.trim() ?? '';
    if (legacyKey.isEmpty) return [];

    final migrated = [
      ApiKeyAccount(
        id: _uuid.v4(),
        providerId: ProviderRegistry.googleId,
        label: 'Google Gemini',
        apiKey: legacyKey,
        enabled: true,
        priority: 0,
        createdAt: DateTime.now().millisecondsSinceEpoch,
      ),
    ];
    await saveAccounts(migrated);
    return migrated;
  }

  Future<void> saveAccounts(List<ApiKeyAccount> accounts) async {
    final prefs = await SharedPreferences.getInstance();
    final normalized = <ApiKeyAccount>[];
    for (var i = 0; i < accounts.length; i++) {
      normalized.add(accounts[i].copyWith(priority: i));
    }

    final persisted = await SecureSecretStore.write(
      PreferenceKeys.apiKeyPool,
      jsonEncode(normalized.map((item) => item.toJson()).toList()),
    );

    // Only delete legacy plaintext entries once secure persistence succeeded.
    if (persisted) {
      await prefs.remove(PreferenceKeys.apiKeyPool);
      await prefs.remove(PreferenceKeys.apiKey);
    }
  }

  Future<RotationStrategy> loadRotationStrategy() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(PreferenceKeys.rotationStrategy);
    return RotationStrategy.values.firstWhere(
      (value) => value.name == raw,
      orElse: () => RotationStrategy.smartFallback,
    );
  }

  Future<void> saveRotationStrategy(RotationStrategy strategy) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(PreferenceKeys.rotationStrategy, strategy.name);
  }

  Future<KeyTierPreference> loadKeyTierPreference() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(PreferenceKeys.keyTierPreference);
    return KeyTierPreference.values.firstWhere(
      (value) => value.name == raw,
      orElse: () => KeyTierPreference.autoBySensitivity,
    );
  }

  Future<void> saveKeyTierPreference(KeyTierPreference pref) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(PreferenceKeys.keyTierPreference, pref.name);
  }

  /// Returns true if [providerId] already has at least one key in Slot 1 ([KeyTierSlot.general]).
  static bool hasGeneralSlotKey(
    List<ApiKeyAccount> accounts,
    String providerId, {
    String? excludingAccountId,
  }) {
    return accounts.any(
      (a) =>
          a.providerId == providerId &&
          a.tierSlot == KeyTierSlot.general &&
          a.hasValidConfiguration &&
          (excludingAccountId == null || a.id != excludingAccountId),
    );
  }

  /// Strict rule: Slot 2 (Paid-only) cannot be configured or kept without Slot 1 (General)
  /// populated for that provider. Returns null if valid, otherwise a localized error.
  static String? validateSlotMutation({
    required List<ApiKeyAccount> existingAccounts,
    required ApiKeyAccount candidate,
    required bool isVietnamese,
  }) {
    if (candidate.tierSlot == KeyTierSlot.paidOnly &&
        !hasGeneralSlotKey(
          existingAccounts,
          candidate.providerId,
          excludingAccountId: candidate.id,
        )) {
      return isVietnamese
          ? 'Cần ít nhất 1 API Key trước khi thêm API Key Paid.'
          : 'At least 1 API Key is required before adding an API Key Paid.';
    }
    return null;
  }

  /// Ensures no provider ever keeps Slot 2 (Paid-only) keys while Slot 1 is empty
  /// (e.g. after deleting the last Slot 1 key or importing batches out-of-order).
  static List<ApiKeyAccount> enforceTwoSlotConstraints(
    List<ApiKeyAccount> accounts,
  ) {
    final hasSlot1 = <String>{};
    for (final account in accounts) {
      if (account.tierSlot == KeyTierSlot.general &&
          account.hasValidConfiguration) {
        hasSlot1.add(account.providerId);
      }
    }

    final result = <ApiKeyAccount>[];
    for (final account in accounts) {
      if (account.tierSlot == KeyTierSlot.paidOnly &&
          !hasSlot1.contains(account.providerId)) {
        hasSlot1.add(account.providerId);
        result.add(account.copyWith(tierSlot: KeyTierSlot.general));
      } else {
        result.add(account);
      }
    }
    return result;
  }

  /// AUTO mode requires at least 1 active, validly configured API key across any provider.
  static bool hasAutoEligibleApiKey(List<ApiKeyAccount> accounts) {
    return accounts.any(
      (a) => a.enabled && a.apiKey.trim().isNotEmpty && a.hasValidConfiguration,
    );
  }

  /// Explicit provider selection requires at least 1 valid key for that provider.
  static bool hasProviderConfigured(
    List<ApiKeyAccount> accounts,
    String providerId,
  ) {
    return accounts.any(
      (a) =>
          a.enabled &&
          a.providerId == providerId &&
          a.hasValidConfiguration,
    );
  }

  /// Parses multi-line or delimited API key text into previewable candidates.
  ///
  /// Supported formats per line:
  /// - `AIzaSy...` (provider auto-detected)
  /// - `openrouter|sk-or-v1-...` or `openrouter: sk-or-v1-...`
  /// - `openrouter | Work Key | sk-or-v1-...`
  /// - `Label | AIzaSy...`
  List<BatchKeyCandidate> parseBatchInput(
    String rawText, {
    String defaultProviderId = ProviderRegistry.openaiId,
    List<ApiKeyAccount> existingAccounts = const [],
  }) {
    final existingFingerprints = existingAccounts
        .map((a) => a.fingerprint)
        .toSet();
    final seenInBatch = <String>{};
    final perProviderCount = <String, int>{};

    for (final account in existingAccounts) {
      perProviderCount[account.providerId] =
          (perProviderCount[account.providerId] ?? 0) + 1;
    }

    final tokens = <String>[];
    for (final rawLine in rawText.split(RegExp(r'[\r\n;]+'))) {
      final trimmedLine = rawLine.trim();
      if (trimmedLine.isEmpty || trimmedLine.startsWith('#')) continue;
      if (!trimmedLine.contains('|') && trimmedLine.contains(',')) {
        for (final piece in trimmedLine.split(',')) {
          final p = piece.trim();
          if (p.isNotEmpty) tokens.add(p);
        }
      } else {
        tokens.add(trimmedLine);
      }
    }

    final candidates = <BatchKeyCandidate>[];

    for (final line in tokens) {
      String? explicitProvider;
      String? explicitLabel;
      String? explicitUrl;
      var slot = KeyTierSlot.general;
      late String apiKey;

      if (line.contains('|')) {
        final rawParts = line
            .split('|')
            .map((e) => e.trim())
            .where((e) => e.isNotEmpty)
            .toList();
        final parts = <String>[];
        for (final part in rawParts) {
          final lowerPart = part.toLowerCase();
          if (lowerPart == 'paid' || lowerPart == 'slot2' || lowerPart == 'ngan2') {
            slot = KeyTierSlot.paidOnly;
          } else if (lowerPart == 'free' || lowerPart == 'slot1' || lowerPart == 'ngan1') {
            slot = KeyTierSlot.general;
          } else {
            parts.add(part);
          }
        }
        if (parts.isEmpty) continue;
        if (parts.length >= 4) {
          explicitProvider = _matchProviderId(parts[0]);
          explicitLabel = parts[1];
          if (parts[2].startsWith('http://') || parts[2].startsWith('https://')) {
            explicitUrl = parts[2];
          }
          apiKey = parts.last;
        } else if (parts.length == 3) {
          final maybeProvider = _matchProviderId(parts[0]);
          if (parts[1].startsWith('http://') || parts[1].startsWith('https://')) {
            explicitProvider = maybeProvider;
            explicitLabel = maybeProvider != null ? null : parts[0];
            explicitUrl = parts[1];
          } else {
            explicitProvider = maybeProvider;
            explicitLabel = maybeProvider != null ? parts[1] : parts[0];
          }
          apiKey = parts.last;
        } else if (parts.length == 2) {
          final maybeProvider = _matchProviderId(parts[0]);
          if (maybeProvider != null) {
            explicitProvider = maybeProvider;
          } else {
            explicitLabel = parts[0];
          }
          apiKey = parts[1];
        } else {
          apiKey = parts.single;
        }
      } else if (line.contains(':') && !line.startsWith('http')) {
        final idx = line.indexOf(':');
        final prefix = line.substring(0, idx).trim();
        final rest = line.substring(idx + 1).trim();
        final maybeProvider = _matchProviderId(prefix);
        final looksLikePrefix =
            maybeProvider != null ||
            (prefix.isNotEmpty &&
                !prefix.startsWith('sk-') &&
                !prefix.startsWith('AIza') &&
                !prefix.startsWith('gsk_') &&
                !prefix.startsWith('csk-') &&
                !prefix.startsWith('nvapi-') &&
                RegExp(r'^[A-Za-z0-9 _-]+$').hasMatch(prefix));
        if (rest.length >= 8 && looksLikePrefix) {
          if (maybeProvider != null) {
            explicitProvider = maybeProvider;
          } else {
            explicitLabel = prefix;
          }
          apiKey = rest;
        } else {
          apiKey = line;
        }
      } else {
        apiKey = line;
      }

      apiKey = apiKey.trim();
      if (apiKey.isEmpty) continue;

      final detected = ProviderRegistry.detectFromApiKey(apiKey);
      final providerId =
          explicitProvider ?? detected?.id ?? defaultProviderId;
      final preset = ProviderRegistry.byId(providerId);

      final nextIndex = (perProviderCount[providerId] ?? 0) + 1;
      perProviderCount[providerId] = nextIndex;

      final label = explicitLabel != null && explicitLabel.isNotEmpty
          ? explicitLabel
          : '${preset.displayName} #$nextIndex';

      final baseUrl = ProviderRegistry.resolveBaseUrl(
        providerId: providerId,
        customBaseUrl: explicitUrl,
      );
      final fingerprint = ApiKeyFingerprint.of(
        '$providerId|$baseUrl|$apiKey',
      );
      final isDuplicate =
          existingFingerprints.contains(fingerprint) ||
          !seenInBatch.add(fingerprint);

      candidates.add(
        BatchKeyCandidate(
          rawLine: line,
          providerId: providerId,
          label: label,
          apiKey: apiKey,
          baseUrlOverride: explicitUrl,
          tierSlot: slot,
          isDuplicate: isDuplicate,
          selected: !isDuplicate,
        ),
      );
    }

    return candidates;
  }

  /// Creates [ApiKeyAccount] entries from selected non-duplicate candidates,
  /// automatically enforcing the Slot 1 mandatory-first constraint.
  List<ApiKeyAccount> materializeCandidates(
    List<BatchKeyCandidate> candidates, {
    int startPriority = 0,
    List<ApiKeyAccount> existingAccounts = const [],
  }) {
    final now = DateTime.now().millisecondsSinceEpoch;
    final items = <ApiKeyAccount>[];
    var priority = startPriority;

    for (final candidate in candidates) {
      if (!candidate.selected || candidate.apiKey.trim().isEmpty) continue;
      final providerHasSlot1 =
          hasGeneralSlotKey(existingAccounts, candidate.providerId) ||
          items.any(
            (a) =>
                a.providerId == candidate.providerId &&
                a.tierSlot == KeyTierSlot.general,
          );
      final effectiveSlot =
          candidate.tierSlot == KeyTierSlot.paidOnly && !providerHasSlot1
          ? KeyTierSlot.general
          : candidate.tierSlot;
      items.add(
        ApiKeyAccount(
          id: _uuid.v4(),
          providerId: candidate.providerId,
          label: candidate.label.trim().isEmpty
              ? ProviderRegistry.byId(candidate.providerId).displayName
              : candidate.label.trim(),
          apiKey: candidate.apiKey.trim(),
          baseUrlOverride: candidate.baseUrlOverride,
          tierSlot: effectiveSlot,
          enabled: true,
          priority: priority++,
          createdAt: now,
        ),
      );
    }

    return items;
  }

  String? _matchProviderId(String raw) {
    final normalized = raw.trim().toLowerCase().replaceAll(' ', '');
    const aliases = <String, String>{
      'google': ProviderRegistry.googleId,
      'gemini': ProviderRegistry.googleId,
      'googlegemini': ProviderRegistry.googleId,
      'nvidia': ProviderRegistry.nvidiaId,
      'nim': ProviderRegistry.nvidiaId,
      'nvidianim': ProviderRegistry.nvidiaId,
      'cerebras': ProviderRegistry.cerebrasId,
      'github': ProviderRegistry.githubId,
      'githubmodels': ProviderRegistry.githubId,
      'huggingface': ProviderRegistry.huggingfaceId,
      'hf': ProviderRegistry.huggingfaceId,
      'cohere': ProviderRegistry.cohereId,
      'sambanova': ProviderRegistry.sambanovaId,
      'qwen': ProviderRegistry.qwenId,
      'alibaba': ProviderRegistry.qwenId,
      'dashscope': ProviderRegistry.qwenId,
      'openai': ProviderRegistry.openaiId,
      'chatgpt': ProviderRegistry.openaiId,
      'gpt': ProviderRegistry.openaiId,
      'openrouter': ProviderRegistry.openrouterId,
      'groq': ProviderRegistry.groqId,
      'deepseek': ProviderRegistry.deepseekId,
      'xai': ProviderRegistry.xaiId,
      'grok': ProviderRegistry.xaiId,
      'mistral': ProviderRegistry.mistralId,
      'anthropic': ProviderRegistry.anthropicId,
      'claude': ProviderRegistry.anthropicId,
      'perplexity': ProviderRegistry.perplexityId,
      'pplx': ProviderRegistry.perplexityId,
      'together': ProviderRegistry.togetherId,
      'ollama': ProviderRegistry.ollamaId,
      'custom': ProviderRegistry.customId,
    };
    return aliases[normalized];
  }
}
