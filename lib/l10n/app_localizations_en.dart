// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get settings => 'Settings';

  @override
  String get language => 'Language';

  @override
  String get vietnamese => 'Tiếng Việt';

  @override
  String get english => 'English';

  @override
  String get appearance => 'Appearance';

  @override
  String get theme => 'Theme';

  @override
  String get systemMode => 'System';

  @override
  String get lightMode => 'Light Mode';

  @override
  String get darkMode => 'Dark Mode';

  @override
  String get grayMode => 'Gray Mode';

  @override
  String get changeTheme => 'Change Theme';

  @override
  String get geminiApiKey => 'Gemini API Key';

  @override
  String get apiKeyNotSet => 'API Key is not set';

  @override
  String get showApiKey => 'Show API Key';

  @override
  String get hideApiKey => 'Hide API Key';

  @override
  String get save => 'Save';

  @override
  String get editApiKey => 'Edit API Key';

  @override
  String get apiKeySaved => 'API Key saved.';

  @override
  String get atlVersion => 'ATL Version';

  @override
  String get loading => 'Loading...';

  @override
  String get updateAtl => 'Update ATL';

  @override
  String get alphaAiAssistant => 'AI Assistant Application';

  @override
  String get appVersion => 'App Version';

  @override
  String get systemInformation => 'System Information';

  @override
  String get keyboardShortcuts => 'Keyboard Shortcuts';

  @override
  String get function => 'Function';

  @override
  String get shortcut => 'Shortcut';

  @override
  String get editShortcut => 'Edit Shortcut';

  @override
  String get fixedShortcut => 'Fixed Shortcut';

  @override
  String get invalidShortcut =>
      'Use at most one modifier key and one function key.';

  @override
  String get duplicateShortcut => 'This shortcut is already in use.';

  @override
  String get pressShortcut => 'Press shortcut...';

  @override
  String get shortcutInstruction =>
      'Press a key or a combination of a modifier key and another key.';

  @override
  String get cancel => 'Cancel';

  @override
  String get apply => 'Apply';

  @override
  String get close => 'Close';

  @override
  String get chatList => 'Conversation List';

  @override
  String get newConversation => 'New Conversation';

  @override
  String get createNewConversation => 'Create New Conversation';

  @override
  String get deleteConversation => 'Delete Conversation';

  @override
  String get deleteConversationTitle => 'Delete Conversation?';

  @override
  String get deleteConversationContent =>
      'This conversation and its messages will be deleted.';

  @override
  String get delete => 'Delete';

  @override
  String get renameConversation => 'Rename Conversation';

  @override
  String get conversationName => 'Conversation Name';

  @override
  String get rename => 'Rename';

  @override
  String get pin => 'Pin';

  @override
  String get unpin => 'Unpin';

  @override
  String get archive => 'Archive';

  @override
  String get unarchive => 'Restore';

  @override
  String get options => 'Options';

  @override
  String get closeSidebar => 'Close Sidebar';

  @override
  String get searchConversations => 'Search Conversations';

  @override
  String get recent => 'Recent';

  @override
  String get saved => 'Saved';

  @override
  String get noConversations => 'No conversations';

  @override
  String get messageSearch => 'Search Messages';

  @override
  String get messageSearchHint => 'Enter text to search...';

  @override
  String get noMessagesFound => 'No messages found.';

  @override
  String get addAttachment => 'Attach File';

  @override
  String get removeAttachment => 'Remove File';

  @override
  String get messagePlaceholder => 'Message Alpha...';

  @override
  String get stop => 'Stop';

  @override
  String get send => 'Send';

  @override
  String get copy => 'Copy';

  @override
  String get copied => 'Copied';

  @override
  String get edit => 'Edit';

  @override
  String get download => 'Download';

  @override
  String get downloadAttachmentTitle => 'Save Attachment';

  @override
  String fileNotFound(Object name) {
    return 'File not found: $name';
  }

  @override
  String fileSaved(Object name) {
    return 'File saved: $name';
  }

  @override
  String fileLoadFailed(Object error) {
    return 'Could not load file: $error';
  }

  @override
  String get enterApiKeyFirst => 'Please enter the Gemini API Key in Settings.';

  @override
  String modelLoadFailed(Object error) {
    return 'Could not load model list: $error';
  }

  @override
  String get modelNoCategory => 'No models in this category.';

  @override
  String get selectAiModel => 'Select AI Model';

  @override
  String get reloadModels => 'Reload Model List';

  @override
  String get selectModel => 'Select Model';

  @override
  String get auto => 'Auto';

  @override
  String get manual => 'Manual';

  @override
  String get localAi => 'Local';

  @override
  String get autoDescription =>
      'AI orchestrator chooses the best key and model automatically.';

  @override
  String get manualDescription =>
      'Pick a provider and choose or enter any model ID.';

  @override
  String get localAiDescription =>
      'Chat directly using the on-device Local AI model.';

  @override
  String get modelTextOut => 'Text-out';

  @override
  String get modelImage => 'Image';

  @override
  String get modelVideo => 'Video';

  @override
  String get modelAudio => 'Audio';

  @override
  String get modelEmbedding => 'Embedding';

  @override
  String get modelOther => 'Other';

  @override
  String get modelAvailable => 'Available';

  @override
  String get modelUnavailable => 'Unavailable';

  @override
  String get modelNotTested => 'Not Tested';

  @override
  String get noModelsInCategory => 'No models in this category.';

  @override
  String get noTextModels => 'No tested and available Text-out model.';

  @override
  String get selectTextModel => 'Select Text-out Model';

  @override
  String get textOutChat => 'TEXT-OUT / CHAT';

  @override
  String modelsCount(Object count) {
    return '$count models';
  }

  @override
  String get retryModelList => 'Retry Model List';

  @override
  String get modelListLoading => 'Loading model list...';

  @override
  String get aiNotInitialized => 'AI has not been initialized.';

  @override
  String get geminiApiKeyRequired =>
      'Gemini API Key is required for Auto/Manual mode.';

  @override
  String sendMessageFailed(Object error) {
    return 'Could not send message: $error';
  }

  @override
  String historyLoadFailed(Object error) {
    return 'Could not load history: $error';
  }

  @override
  String get atlUpdated =>
      'The latest ATL rules have been updated automatically!';

  @override
  String get atlUpdateNone => 'No new update available.';

  @override
  String atlUpdateFailed(Object error) {
    return 'ATL update failed: $error';
  }

  @override
  String clearConversationFailed(Object error) {
    return 'Could not clear conversation: $error';
  }

  @override
  String get conversationCreated => 'New conversation created';

  @override
  String get thinking => 'Thinking...';

  @override
  String get stopGeneration => 'Stop Generation';

  @override
  String get modelCooldown => 'All AI models are currently cooling down.';

  @override
  String get noModelsConfigured => 'No AI model is configured.';

  @override
  String get localAiUnavailable => 'Local AI is unavailable.';

  @override
  String get warningFileRead => 'Warning Reading File';

  @override
  String get cannotExtractFile => 'Cannot Extract File Content';

  @override
  String get unknownSize => 'Unknown Size';

  @override
  String get alphaDisclaimer =>
      'Alpha can make mistakes. Verify important information.';

  @override
  String get pinned => 'Pinned';

  @override
  String get archived => 'Archived';

  @override
  String get noConversationSearchResult => 'No conversations found.';

  @override
  String get noArchivedConversations => 'No archived conversations.';

  @override
  String get atlNeverLoaded => 'Not Loaded';

  @override
  String get copiedCommand => 'Command Copied';

  @override
  String get copiedCode => 'Code Copied';

  @override
  String get code => 'CODE';

  @override
  String get terminal => 'TERMINAL';

  @override
  String get modeSelection => 'Mode';

  @override
  String get responseModel => 'Response Model';

  @override
  String get otherModelGroups => 'Other Model Groups';

  @override
  String get addApiKeyToLoadModels =>
      'Add a Gemini API Key in Settings to load models.';

  @override
  String get noAvailableModelsRetry =>
      'No available models. Use the reload button to retry.';

  @override
  String localModelReady(Object model) {
    return '$model • Ready on this device';
  }

  @override
  String get localModelNotInitialized => 'Model could not be initialized';

  @override
  String get localModelPreparing => 'Preparing the model on this device...';

  @override
  String get localModelLoading => 'Local model is loading or not ready.';

  @override
  String localModelLoadFailed(Object detail) {
    return 'Could not load Local model: $detail';
  }

  @override
  String get keyboardShortcutsTitle => 'Keyboard Shortcuts';

  @override
  String get noAvailableApiKey =>
      'Enter an API key in Settings, then start chatting.';

  @override
  String get oldConversation => 'Old Conversation';

  @override
  String get noAvailableApiKeyChat =>
      'Enter an API key in Settings, then start chatting.';

  @override
  String get deleteConversationPermanent =>
      'This conversation and all of its messages will be permanently deleted.';

  @override
  String generationError(Object error) {
    return 'Error: $error';
  }

  @override
  String get localModelLoadingOrUnavailable =>
      'The Local model is loading or unavailable.';

  @override
  String localModelLoadFailedDetail(Object detail) {
    return 'Could not load Local model: $detail';
  }

  @override
  String get geminiApiKeyRequiredShort =>
      'Auto/Manual mode requires an API key.';

  @override
  String get modelStatusAvailable => 'Available';

  @override
  String get modelStatusUnavailable => 'Unavailable';

  @override
  String get modelStatusNotTested => 'Not Tested / Temporary Error';

  @override
  String get modelCategoryTextOut => 'Response Model';

  @override
  String get modelCategoryImage => 'Image Generation';

  @override
  String get modelCategoryVideo => 'Video Generation';

  @override
  String get modelCategoryAudio => 'Audio';

  @override
  String get modelCategoryEmbedding => 'Embedding';

  @override
  String get modelCategoryOther => 'Other';

  @override
  String get shortcutFile => 'File – Add File';

  @override
  String get shortcutSearch => 'Search – Search Messages';

  @override
  String get shortcutNew => 'New – New Conversation';

  @override
  String get shortcutDelete => 'Delete – Delete Conversation';

  @override
  String get shortcutSidebar => 'Sidebar – Toggle Sidebar';

  @override
  String get shortcutKeymap => 'Keymap – Shortcut List';

  @override
  String get shortcutStop => 'Stop Generation';

  @override
  String get shortcutBranch => 'Branch – Branch Conversation';

  @override
  String get shortcutCompress => 'Compress – Compress Context';

  @override
  String get shortcutExport => 'Export – Export JSON';

  @override
  String get shortcutStats => 'Stats – Model Analytics & P/P';

  @override
  String get shortcutSkills => 'Skills – Manage Skills';

  @override
  String modelCooldownRemaining(Object model, Object seconds) {
    return '$model: ${seconds}s remaining';
  }

  @override
  String get oldConversationTitle => 'New Conversation';

  @override
  String get apiKeysAndProviders => 'Providers & API Keys';

  @override
  String get addApiKey => 'Add API Key';

  @override
  String get batchImportKeys => 'Import Multiple Keys';

  @override
  String get batchImportHint => 'Paste one API key per line';

  @override
  String get batchImportPreview => 'Detected Keys Preview';

  @override
  String importSelectedKeys(Object count) {
    return 'Import $count Keys';
  }

  @override
  String get provider => 'Provider';

  @override
  String get keyLabel => 'Label';

  @override
  String get keyLabelHint => 'e.g. Personal, Backup #2';

  @override
  String get apiKey => 'API Key';

  @override
  String get apiKeyHint => 'Paste your API Key here';

  @override
  String get baseUrl => 'Base URL';

  @override
  String get baseUrlOptional => 'Base URL';

  @override
  String get baseUrlHint => 'https://api.example.com/v1';

  @override
  String get advancedOptional => 'Advanced';

  @override
  String get customModelsLabel => 'Custom Models';

  @override
  String get customModelsHint => 'e.g. gemini-3.5-flash-lite, deepseek-chat';

  @override
  String get noUrlRequiredHint =>
      'No URL required — Alpha uses the official endpoint automatically.';

  @override
  String autoDetectedProvider(Object provider) {
    return 'Detected: $provider';
  }

  @override
  String get validateKey => 'Check Key';

  @override
  String keyValidModelsFound(Object count) {
    return 'Key valid • $count usable chat models';
  }

  @override
  String keyValidationFailed(Object error) {
    return 'Validation failed: $error';
  }

  @override
  String get noApiKeysConfigured => 'No API Keys Configured Yet';

  @override
  String get noApiKeysSubtitle =>
      'Add a key for Google Gemini, ChatGPT, OpenRouter, Groq, DeepSeek, or any OpenAI-compatible API.';

  @override
  String activeKeysSummary(Object active, Object total) {
    return '$active/$total keys active';
  }

  @override
  String get keyDuplicate => 'Duplicate';

  @override
  String get editKey => 'Edit Key';

  @override
  String get deleteKey => 'Delete Key';

  @override
  String get moveUp => 'Move Up Priority';

  @override
  String get moveDown => 'Move Down Priority';

  @override
  String get rotationStrategy => 'Key & Model Rotation Strategy';

  @override
  String get strategySmartFallback => 'Smart Fallback';

  @override
  String get strategySmartFallbackDesc =>
      'Stay on the best working key/model; on rate limit or error, rotate keys first then fallback models.';

  @override
  String get strategyRoundRobin => 'Round-Robin';

  @override
  String get strategyRoundRobinDesc =>
      'Distribute requests evenly across enabled keys to avoid hitting per-key rate limits.';

  @override
  String get strategyPriorityOrder => 'Priority Order';

  @override
  String get strategyPriorityOrderDesc =>
      'Always try keys strictly in your configured order from top to bottom.';

  @override
  String get tokenOptimization => 'Token Optimization';

  @override
  String get conciseSystemPrompt => 'Concise System Prompt';

  @override
  String get conciseSystemPromptDesc =>
      'Send a minimal system instruction instead of the full persona guide to save input tokens.';

  @override
  String get searchModelsHint => 'Search models by name or provider...';

  @override
  String get filterAll => 'All';

  @override
  String get filterFree => 'Free';

  @override
  String get filterVision => 'Vision';

  @override
  String get filterReasoning => 'Reasoning';

  @override
  String get allProviders => 'All Providers';

  @override
  String get testSingleModel => 'Test Model';

  @override
  String modelTestSuccess(Object model) {
    return '$model responded successfully.';
  }

  @override
  String modelTestUnavailable(Object model) {
    return '$model is unavailable or unsupported.';
  }

  @override
  String modelTestUncertain(Object model) {
    return '$model did not respond in time.';
  }

  @override
  String get freeBadge => 'FREE';

  @override
  String get visionBadge => 'VISION';

  @override
  String get reasoningBadge => 'REASONING';

  @override
  String keysAvailableCount(Object count) {
    return '$count keys';
  }

  @override
  String get noModelsMatchingFilter =>
      'No usable chat models match your current filter.';

  @override
  String get emptyWelcomeTitle => 'How can Alpha help you today?';

  @override
  String get emptyWelcomeSubtitle =>
      'Connected across your configured API pool with zero-token model discovery.';

  @override
  String get addKeyToStart => 'Add API Key';

  @override
  String get useLocalAi => 'Use Local AI';

  @override
  String get suggestedPromptSummarize => 'Summarize a document or text clearly';

  @override
  String get suggestedPromptCode => 'Review and optimize a piece of code';

  @override
  String get suggestedPromptExplain => 'Explain a complex topic step by step';

  @override
  String get scrollToBottom => 'Scroll to Bottom';

  @override
  String get regenerate => 'Regenerate';

  @override
  String get retry => 'Retry';

  @override
  String get thinkingProcess => 'Reasoning Process';

  @override
  String switchedRouteNotice(Object route) {
    return 'Rotated to $route due to temporary limit';
  }

  @override
  String get atlTagsHelper => 'Insert ATL Tag';

  @override
  String get composerDesktopHint => 'Enter to send • Shift+Enter for new line';

  @override
  String get today => 'Today';

  @override
  String get last7Days => 'Previous 7 Days';

  @override
  String get older => 'Older';

  @override
  String get zeroTokenDiscoveryHint =>
      'Models are filtered from provider metadata.';

  @override
  String get clearSelection => 'Clear';

  @override
  String get apiKeyAndUrlRequired =>
      'Please enter a valid API Key and Base URL.';
}
