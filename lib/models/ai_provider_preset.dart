import 'package:flutter/foundation.dart' show kIsWeb;

/// Wire protocol supported by an AI provider preset.
enum AiProtocol { geminiNative, openaiCompatible }

/// Descriptor for a built-in AI provider or custom OpenAI-compatible endpoint.
class AiProviderPreset {
  final String id;
  final String displayName;
  final AiProtocol protocol;
  final String defaultBaseUrl;
  final bool requiresApiKey;
  final bool requiresBaseUrl;
  final bool supportsModelListing;
  final List<String> keyPrefixes;
  final List<String> fallbackModels;
  final String? apiKeyPortalUrl;
  final bool hasFreeTier;

  const AiProviderPreset({
    required this.id,
    required this.displayName,
    required this.protocol,
    required this.defaultBaseUrl,
    this.requiresApiKey = true,
    this.requiresBaseUrl = false,
    this.supportsModelListing = true,
    this.keyPrefixes = const [],
    this.fallbackModels = const [],
    this.apiKeyPortalUrl,
    this.hasFreeTier = false,
  });

  bool get isGoogle => id == 'google';
  bool get isCustom => id == 'custom';
  bool get hasOnlinePortal =>
      apiKeyPortalUrl != null && apiKeyPortalUrl!.isNotEmpty;

  String get modelSyntaxExample => switch (id) {
    ProviderRegistry.googleId => 'gemini-3.5-flash-lite',
    ProviderRegistry.openrouterId => 'google/gemini-2.5-pro',
    ProviderRegistry.nvidiaId => 'deepseek-ai/deepseek-r1',
    ProviderRegistry.groqId => 'llama-3.3-70b-versatile',
    ProviderRegistry.cerebrasId => 'llama-3.3-70b',
    ProviderRegistry.githubId => 'gpt-4o-mini',
    ProviderRegistry.huggingfaceId => 'Qwen/Qwen2.5-72B-Instruct',
    ProviderRegistry.cohereId => 'command-a-03-2025',
    ProviderRegistry.sambanovaId => 'Meta-Llama-3.3-70B-Instruct',
    ProviderRegistry.qwenId => 'qwen-plus',
    ProviderRegistry.mistralId => 'mistral-small-latest',
    ProviderRegistry.openaiId => 'gpt-4o-mini',
    ProviderRegistry.anthropicId => 'claude-sonnet-4-20250514',
    ProviderRegistry.deepseekId => 'deepseek-chat',
    ProviderRegistry.xaiId => 'grok-3-mini',
    ProviderRegistry.perplexityId => 'sonar',
    ProviderRegistry.togetherId => 'meta-llama/Llama-3.3-70B-Instruct-Turbo',
    ProviderRegistry.ollamaId => 'qwen2.5:7b',
    _ => 'llama-3.3-70b',
  };

  /// Normalizes a user-typed model ID according to this provider's conventions.
  String normalizeModelId(String raw) {
    var value = raw.trim();
    if (value.isEmpty) return '';
    if (id == ProviderRegistry.googleId) {
      if (value.startsWith('publishers/google/models/')) {
        value = value.substring('publishers/google/models/'.length);
      } else if (value.startsWith('models/')) {
        value = value.substring('models/'.length);
      }
    }
    return value;
  }

  List<String> quickGuideSteps({required bool isVietnamese}) {
    if (id == 'ollama') {
      return isVietnamese
          ? const [
              '1. Cài đặt Ollama trên máy tính (ollama.com) và mở ứng dụng.',
              '2. Mở Terminal chạy thử: ollama pull qwen2.5:7b.',
              '3. Không cần API Key, chỉ cần chọn Ollama trong Alpha và chat.',
            ]
          : const [
              '1. Install Ollama on your desktop (ollama.com) and run it.',
              '2. Pull a local model in Terminal: ollama pull qwen2.5:7b.',
              '3. No API Key needed — just pick Ollama in Alpha and chat.',
            ];
    }
    if (!hasOnlinePortal) {
      return isVietnamese
          ? const [
              '1. Lấy Base URL (đuôi /v1) và API Key từ máy chủ hoặc nhà cung cấp của bạn.',
              '2. Chọn OpenAI-Compatible và dán URL + Key vào Alpha.',
            ]
          : const [
              '1. Copy the /v1 Base URL and API Key from your server or proxy.',
              '2. Choose OpenAI-Compatible and paste both into Alpha.',
            ];
    }
    return isVietnamese
        ? [
            '1. Bấm "Mở trang lấy Key" để vào trang quản lý của $displayName và đăng nhập.',
            '2. Nhấn "Create API Key" (hoặc "+ New Key") rồi sao chép chuỗi key vừa tạo.',
            '3. Quay lại Alpha, bấm "Thêm API Key" và dán key vào — không cần nhập URL.',
          ]
        : [
            '1. Click "Open Key Page" to visit $displayName and sign in.',
            '2. Click "Create API Key" (or "+ New Key") and copy the generated key.',
            '3. Return to Alpha, click "Add API Key", and paste it — no URL needed.',
          ];
  }

  /// Safe default headers (avoids forbidden browser headers on Web).
  Map<String, String> buildHeaders({String? apiKey}) {
    final headers = <String, String>{};
    if (id == 'openrouter') {
      headers['X-Title'] = 'Alpha';
      if (!kIsWeb) {
        headers['HTTP-Referer'] = 'https://github.com/ngkyann/Alpha';
      }
    }
    if (apiKey != null && apiKey.trim().isNotEmpty && protocol == AiProtocol.openaiCompatible) {
      headers['Authorization'] = 'Bearer ${apiKey.trim()}';
    }
    return headers;
  }
}

/// Central registry of popular AI providers (no URL required for built-in presets).
abstract final class ProviderRegistry {
  static const String googleId = 'google';
  static const String openrouterId = 'openrouter';
  static const String nvidiaId = 'nvidia';
  static const String groqId = 'groq';
  static const String cerebrasId = 'cerebras';
  static const String githubId = 'github';
  static const String huggingfaceId = 'huggingface';
  static const String cohereId = 'cohere';
  static const String sambanovaId = 'sambanova';
  static const String qwenId = 'qwen';
  static const String openaiId = 'openai';
  static const String deepseekId = 'deepseek';
  static const String xaiId = 'xai';
  static const String mistralId = 'mistral';
  static const String anthropicId = 'anthropic';
  static const String perplexityId = 'perplexity';
  static const String togetherId = 'together';
  static const String ollamaId = 'ollama';
  static const String customId = 'custom';

  static const List<AiProviderPreset> presets = [
    AiProviderPreset(
      id: googleId,
      displayName: 'Google Gemini',
      protocol: AiProtocol.geminiNative,
      defaultBaseUrl: 'https://generativelanguage.googleapis.com/v1beta',
      apiKeyPortalUrl: 'https://aistudio.google.com/app/apikey',
      hasFreeTier: true,
      keyPrefixes: ['AIza', 'AQ.'],
      fallbackModels: [
        'gemini-3.5-flash-lite',
        'gemini-2.5-flash',
        'gemini-2.5-flash-lite',
        'gemini-2.5-pro',
      ],
    ),
    AiProviderPreset(
      id: openrouterId,
      displayName: 'OpenRouter',
      protocol: AiProtocol.openaiCompatible,
      defaultBaseUrl: 'https://openrouter.ai/api/v1',
      apiKeyPortalUrl: 'https://openrouter.ai/keys',
      hasFreeTier: true,
      keyPrefixes: ['sk-or-v1-', 'sk-or-'],
      fallbackModels: [
        'google/gemini-2.0-flash-exp:free',
        'deepseek/deepseek-r1:free',
        'meta-llama/llama-3.3-70b-instruct:free',
      ],
    ),
    AiProviderPreset(
      id: nvidiaId,
      displayName: 'NVIDIA NIM',
      protocol: AiProtocol.openaiCompatible,
      defaultBaseUrl: 'https://integrate.api.nvidia.com/v1',
      apiKeyPortalUrl: 'https://build.nvidia.com/explore/discover',
      hasFreeTier: true,
      keyPrefixes: ['nvapi-'],
      fallbackModels: [
        'meta/llama-3.3-70b-instruct',
        'deepseek-ai/deepseek-r1',
        'qwen/qwen2.5-coder-32b-instruct',
      ],
    ),
    AiProviderPreset(
      id: groqId,
      displayName: 'Groq',
      protocol: AiProtocol.openaiCompatible,
      defaultBaseUrl: 'https://api.groq.com/openai/v1',
      apiKeyPortalUrl: 'https://console.groq.com/keys',
      hasFreeTier: true,
      keyPrefixes: ['gsk_'],
      fallbackModels: [
        'llama-3.3-70b-versatile',
        'llama-3.1-8b-instant',
        'qwen-qwq-32b',
      ],
    ),
    AiProviderPreset(
      id: cerebrasId,
      displayName: 'Cerebras',
      protocol: AiProtocol.openaiCompatible,
      defaultBaseUrl: 'https://api.cerebras.ai/v1',
      apiKeyPortalUrl: 'https://cloud.cerebras.ai/',
      hasFreeTier: true,
      keyPrefixes: ['csk-'],
      fallbackModels: ['llama-3.3-70b', 'qwen-3-32b'],
    ),
    AiProviderPreset(
      id: githubId,
      displayName: 'GitHub Models',
      protocol: AiProtocol.openaiCompatible,
      defaultBaseUrl: 'https://models.inference.ai.azure.com',
      apiKeyPortalUrl: 'https://github.com/settings/tokens',
      hasFreeTier: true,
      keyPrefixes: ['github_pat_', 'ghp_'],
      fallbackModels: ['gpt-4o-mini', 'gpt-4o', 'Llama-3.3-70B-Instruct'],
    ),
    AiProviderPreset(
      id: huggingfaceId,
      displayName: 'Hugging Face',
      protocol: AiProtocol.openaiCompatible,
      defaultBaseUrl: 'https://router.huggingface.co/v1',
      apiKeyPortalUrl: 'https://huggingface.co/settings/tokens',
      hasFreeTier: true,
      keyPrefixes: ['hf_'],
      fallbackModels: [
        'Qwen/Qwen2.5-72B-Instruct',
        'meta-llama/Llama-3.3-70B-Instruct',
      ],
    ),
    AiProviderPreset(
      id: cohereId,
      displayName: 'Cohere',
      protocol: AiProtocol.openaiCompatible,
      defaultBaseUrl: 'https://api.cohere.ai/compatibility/v1',
      apiKeyPortalUrl: 'https://dashboard.cohere.com/api-keys',
      hasFreeTier: true,
      fallbackModels: ['command-a-03-2025', 'command-r-plus-08-2024'],
    ),
    AiProviderPreset(
      id: sambanovaId,
      displayName: 'SambaNova',
      protocol: AiProtocol.openaiCompatible,
      defaultBaseUrl: 'https://api.sambanova.ai/v1',
      apiKeyPortalUrl: 'https://cloud.sambanova.ai/apis',
      hasFreeTier: true,
      fallbackModels: ['Meta-Llama-3.3-70B-Instruct', 'DeepSeek-R1'],
    ),
    AiProviderPreset(
      id: qwenId,
      displayName: 'Alibaba Qwen',
      protocol: AiProtocol.openaiCompatible,
      defaultBaseUrl: 'https://dashscope-intl.aliyuncs.com/compatible-mode/v1',
      apiKeyPortalUrl: 'https://bailian.console.alibabacloud.com/',
      hasFreeTier: true,
      fallbackModels: ['qwen-plus', 'qwen-turbo', 'qwen2.5-coder-32b-instruct'],
    ),
    AiProviderPreset(
      id: mistralId,
      displayName: 'Mistral AI',
      protocol: AiProtocol.openaiCompatible,
      defaultBaseUrl: 'https://api.mistral.ai/v1',
      apiKeyPortalUrl: 'https://console.mistral.ai/api-keys/',
      hasFreeTier: true,
      fallbackModels: ['mistral-small-latest', 'mistral-large-latest'],
    ),
    AiProviderPreset(
      id: openaiId,
      displayName: 'OpenAI',
      protocol: AiProtocol.openaiCompatible,
      defaultBaseUrl: 'https://api.openai.com/v1',
      apiKeyPortalUrl: 'https://platform.openai.com/api-keys',
      keyPrefixes: ['sk-proj-', 'sk-svcacct-', 'sk-'],
      fallbackModels: ['gpt-4o-mini', 'gpt-4.1-mini', 'gpt-4o', 'o4-mini'],
    ),
    AiProviderPreset(
      id: anthropicId,
      displayName: 'Anthropic',
      protocol: AiProtocol.openaiCompatible,
      defaultBaseUrl: 'https://api.anthropic.com/v1',
      apiKeyPortalUrl: 'https://console.anthropic.com/settings/keys',
      keyPrefixes: ['sk-ant-'],
      fallbackModels: ['claude-3-5-haiku-latest', 'claude-sonnet-4-20250514'],
    ),
    AiProviderPreset(
      id: deepseekId,
      displayName: 'DeepSeek',
      protocol: AiProtocol.openaiCompatible,
      defaultBaseUrl: 'https://api.deepseek.com/v1',
      apiKeyPortalUrl: 'https://platform.deepseek.com/api_keys',
      fallbackModels: ['deepseek-chat', 'deepseek-reasoner'],
    ),
    AiProviderPreset(
      id: xaiId,
      displayName: 'xAI Grok',
      protocol: AiProtocol.openaiCompatible,
      defaultBaseUrl: 'https://api.x.ai/v1',
      apiKeyPortalUrl: 'https://console.x.ai/',
      keyPrefixes: ['xai-'],
      fallbackModels: ['grok-3-mini', 'grok-3'],
    ),
    AiProviderPreset(
      id: perplexityId,
      displayName: 'Perplexity',
      protocol: AiProtocol.openaiCompatible,
      defaultBaseUrl: 'https://api.perplexity.ai',
      apiKeyPortalUrl: 'https://www.perplexity.ai/settings/api',
      keyPrefixes: ['pplx-'],
      fallbackModels: ['sonar', 'sonar-reasoning-pro'],
    ),
    AiProviderPreset(
      id: togetherId,
      displayName: 'Together AI',
      protocol: AiProtocol.openaiCompatible,
      defaultBaseUrl: 'https://api.together.xyz/v1',
      apiKeyPortalUrl: 'https://api.together.xyz/settings/api-keys',
      fallbackModels: ['meta-llama/Llama-3.3-70B-Instruct-Turbo'],
    ),
    AiProviderPreset(
      id: ollamaId,
      displayName: 'Ollama',
      protocol: AiProtocol.openaiCompatible,
      defaultBaseUrl: 'http://localhost:11434/v1',
      apiKeyPortalUrl: 'https://ollama.com/download',
      hasFreeTier: true,
      requiresApiKey: false,
      fallbackModels: ['qwen2.5:7b', 'llama3.2'],
    ),
    AiProviderPreset(
      id: customId,
      displayName: 'OpenAI-Compatible',
      protocol: AiProtocol.openaiCompatible,
      defaultBaseUrl: '',
      requiresBaseUrl: true,
    ),
  ];

  static AiProviderPreset byId(String id) {
    final normalized = id.trim().toLowerCase();
    for (final preset in presets) {
      if (preset.id == normalized) return preset;
    }
    return presets.last;
  }

  /// Infers the most likely provider preset from an API key prefix.
  static AiProviderPreset? detectFromApiKey(String rawKey) {
    final key = rawKey.trim();
    if (key.isEmpty) return null;

    if (key.startsWith('AIza') || key.startsWith('AQ.')) {
      return byId(googleId);
    }
    if (key.startsWith('nvapi-')) return byId(nvidiaId);
    if (key.startsWith('sk-or-v1-') || key.startsWith('sk-or-')) {
      return byId(openrouterId);
    }
    if (key.startsWith('gsk_')) return byId(groqId);
    if (key.startsWith('csk-')) return byId(cerebrasId);
    if (key.startsWith('github_pat_') || key.startsWith('ghp_')) {
      return byId(githubId);
    }
    if (key.startsWith('hf_')) return byId(huggingfaceId);
    if (key.startsWith('sk-ant-')) return byId(anthropicId);
    if (key.startsWith('xai-')) return byId(xaiId);
    if (key.startsWith('pplx-')) return byId(perplexityId);
    if (key.startsWith('sk-proj-') ||
        key.startsWith('sk-svcacct-') ||
        key.startsWith('sk-')) {
      return byId(openaiId);
    }
    return null;
  }

  /// Normalizes a user-provided or preset OpenAI-compatible base URL.
  /// Strips trailing slashes and accidental endpoint suffixes like
  /// `/chat/completions` or `/models`.
  static String normalizeOpenAiBaseUrl(String rawUrl) {
    var trimmed = rawUrl.trim();
    if (trimmed.isEmpty) return '';

    while (trimmed.endsWith('/')) {
      trimmed = trimmed.substring(0, trimmed.length - 1);
    }

    const endpointSuffixes = [
      '/chat/completions',
      '/completions',
      '/models',
    ];
    for (final suffix in endpointSuffixes) {
      if (trimmed.toLowerCase().endsWith(suffix)) {
        trimmed = trimmed.substring(0, trimmed.length - suffix.length);
        break;
      }
    }

    while (trimmed.endsWith('/')) {
      trimmed = trimmed.substring(0, trimmed.length - 1);
    }
    return trimmed;
  }

  /// Parses manual model syntax, supporting explicit `provider:model` overrides
  /// while preserving provider-specific suffixes (`:free`, `:7b`, `org/model`).
  static ({String? providerId, String modelId}) parseManualModelInput(
    String raw, {
    String? preferredProviderId,
  }) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) {
      return (providerId: preferredProviderId, modelId: '');
    }
    final colonIdx = trimmed.indexOf(':');
    final allowProviderOverride =
        preferredProviderId == null ||
        preferredProviderId.isEmpty ||
        (preferredProviderId != 'ollama' && preferredProviderId != 'lmstudio');
    if (allowProviderOverride && colonIdx > 0 && colonIdx < trimmed.length - 1) {
      final prefix = trimmed.substring(0, colonIdx).trim().toLowerCase();
      final remainder = trimmed.substring(colonIdx + 1).trim();
      final aliasProvider = switch (prefix) {
        'gemini' || 'google' => googleId,
        'chatgpt' || 'openai' => openaiId,
        'claude' || 'anthropic' => anthropicId,
        'grok' || 'xai' => xaiId,
        _ => presets.any((p) => p.id == prefix) ? prefix : null,
      };
      if (aliasProvider != null && remainder.isNotEmpty) {
        return (
          providerId: aliasProvider,
          modelId: byId(aliasProvider).normalizeModelId(remainder),
        );
      }
    }
    final resolvedProvider = preferredProviderId;
    final normalized = resolvedProvider != null && resolvedProvider.isNotEmpty
        ? byId(resolvedProvider).normalizeModelId(trimmed)
        : byId(googleId).normalizeModelId(trimmed);
    return (providerId: resolvedProvider, modelId: normalized);
  }

  static String resolveBaseUrl({
    required String providerId,
    String? customBaseUrl,
  }) {
    final override = customBaseUrl?.trim() ?? '';
    if (override.isNotEmpty) {
      return normalizeOpenAiBaseUrl(override);
    }
    return normalizeOpenAiBaseUrl(byId(providerId).defaultBaseUrl);
  }
}
