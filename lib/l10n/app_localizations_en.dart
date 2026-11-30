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
  String get lightMode => 'Light Mode';

  @override
  String get darkMode => 'Dark Mode';

  @override
  String get grayMode => 'Gray Mode';

  @override
  String get changeTheme => 'Change theme';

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
  String get alphaAiAssistant => 'AI assistant application';

  @override
  String get appVersion => 'App Version';

  @override
  String get systemInformation => 'System information';

  @override
  String get keyboardShortcuts => 'Keyboard Shortcuts';

  @override
  String get function => 'Function';

  @override
  String get shortcut => 'Shortcut';

  @override
  String get editShortcut => 'Edit shortcut';

  @override
  String get fixedShortcut => 'Fixed shortcut';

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
  String get chatList => 'Conversation list';

  @override
  String get newConversation => 'New conversation';

  @override
  String get createNewConversation => 'Create new conversation';

  @override
  String get deleteConversation => 'Delete conversation';

  @override
  String get deleteConversationTitle => 'Delete conversation?';

  @override
  String get deleteConversationContent =>
      'This conversation and its messages will be deleted.';

  @override
  String get delete => 'Delete';

  @override
  String get renameConversation => 'Rename conversation';

  @override
  String get conversationName => 'Conversation name';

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
  String get closeSidebar => 'Close sidebar';

  @override
  String get searchConversations => 'Search conversations';

  @override
  String get recent => 'Recent';

  @override
  String get saved => 'Saved';

  @override
  String get noConversations => 'No conversations';

  @override
  String get messageSearch => 'Search messages in conversation';

  @override
  String get messageSearchHint => 'Enter text to search...';

  @override
  String get noMessagesFound => 'No messages found.';

  @override
  String get addAttachment => 'Attach file';

  @override
  String get removeAttachment => 'Remove file';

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
  String get downloadAttachmentTitle => 'Save attachment';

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
  String get reloadModels => 'Reload model list';

  @override
  String get selectModel => 'Select model';

  @override
  String get auto => 'Auto';

  @override
  String get manual => 'Manual';

  @override
  String get localAi => 'Local AI';

  @override
  String get autoDescription =>
      'Automatically switch models when a compatible error occurs.';

  @override
  String get manualDescription => 'Use the selected Text-out model.';

  @override
  String get localAiDescription => 'Use the local GGUF model on this device.';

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
  String get modelNotTested => 'Not tested';

  @override
  String get noModelsInCategory => 'No models in this category.';

  @override
  String get noTextModels => 'No tested and available Text-out model.';

  @override
  String get selectTextModel => 'Select Text-out model';

  @override
  String get textOutChat => 'TEXT-OUT / CHAT';

  @override
  String modelsCount(Object count) {
    return '$count models';
  }

  @override
  String get retryModelList => 'Retry model list';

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
  String get stopGeneration => 'Stop generation';

  @override
  String get modelCooldown => 'All AI models are currently cooling down.';

  @override
  String get noModelsConfigured => 'No AI model is configured.';

  @override
  String get localAiUnavailable => 'Local AI is unavailable.';

  @override
  String get warningFileRead => 'Warning while reading file';

  @override
  String get cannotExtractFile => 'Could not extract file content';

  @override
  String get unknownSize => 'Unknown size';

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
  String get atlNeverLoaded => 'Not available (never loaded)';

  @override
  String get copiedCommand => 'Command copied';

  @override
  String get copiedCode => 'Code copied';

  @override
  String get code => 'CODE';

  @override
  String get terminal => 'TERMINAL';

  @override
  String get modeSelection => 'Mode';

  @override
  String get responseModel => 'Response model';

  @override
  String get otherModelGroups => 'Other model groups';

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
  String get oldConversation => 'Old conversation';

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
      'Auto/Manual mode requires a Gemini API key.';

  @override
  String get modelStatusAvailable => 'Available';

  @override
  String get modelStatusUnavailable => 'Unavailable';

  @override
  String get modelStatusNotTested => 'Not tested / temporary error';

  @override
  String get modelCategoryTextOut => 'Response model';

  @override
  String get modelCategoryImage => 'Image Generation';

  @override
  String get modelCategoryVideo => 'Video Generation';

  @override
  String get modelCategoryAudio => 'Audio / Live';

  @override
  String get modelCategoryEmbedding => 'Embedding';

  @override
  String get modelCategoryOther => 'Other / Specialized';

  @override
  String get shortcutFile => 'File – Add file';

  @override
  String get shortcutSearch => 'Search – Search messages';

  @override
  String get shortcutNew => 'New – New conversation';

  @override
  String get shortcutDelete => 'Delete – Delete conversation';

  @override
  String get shortcutSidebar => 'Sidebar – Open/close sidebar';

  @override
  String get shortcutKeymap => 'Keymap – Shortcut list';

  @override
  String get shortcutStop => 'Stop generation';

  @override
  String modelCooldownRemaining(Object model, Object seconds) {
    return '$model: ${seconds}s remaining';
  }

  @override
  String get oldConversationTitle => 'New conversation';
}
