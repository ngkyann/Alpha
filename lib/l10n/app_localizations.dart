import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_vi.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegates.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        ...GlobalMaterialLocalizations.delegates,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('vi'),
  ];

  /// No description provided for @settings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settings;

  /// No description provided for @language.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get language;

  /// No description provided for @vietnamese.
  ///
  /// In en, this message translates to:
  /// **'Tiếng Việt'**
  String get vietnamese;

  /// No description provided for @english.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get english;

  /// No description provided for @appearance.
  ///
  /// In en, this message translates to:
  /// **'Appearance'**
  String get appearance;

  /// No description provided for @theme.
  ///
  /// In en, this message translates to:
  /// **'Theme'**
  String get theme;

  /// No description provided for @systemMode.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get systemMode;

  /// No description provided for @lightMode.
  ///
  /// In en, this message translates to:
  /// **'Light Mode'**
  String get lightMode;

  /// No description provided for @darkMode.
  ///
  /// In en, this message translates to:
  /// **'Dark Mode'**
  String get darkMode;

  /// No description provided for @grayMode.
  ///
  /// In en, this message translates to:
  /// **'Gray Mode'**
  String get grayMode;

  /// No description provided for @showApiKey.
  ///
  /// In en, this message translates to:
  /// **'Show API Key'**
  String get showApiKey;

  /// No description provided for @hideApiKey.
  ///
  /// In en, this message translates to:
  /// **'Hide API Key'**
  String get hideApiKey;

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// No description provided for @apiKeySaved.
  ///
  /// In en, this message translates to:
  /// **'API Key saved.'**
  String get apiKeySaved;

  /// No description provided for @atlVersion.
  ///
  /// In en, this message translates to:
  /// **'ATL Version'**
  String get atlVersion;

  /// No description provided for @loading.
  ///
  /// In en, this message translates to:
  /// **'Loading...'**
  String get loading;

  /// No description provided for @alphaAiAssistant.
  ///
  /// In en, this message translates to:
  /// **'AI Assistant Application'**
  String get alphaAiAssistant;

  /// No description provided for @appVersion.
  ///
  /// In en, this message translates to:
  /// **'App Version'**
  String get appVersion;

  /// No description provided for @keyboardShortcuts.
  ///
  /// In en, this message translates to:
  /// **'Keyboard Shortcuts'**
  String get keyboardShortcuts;

  /// No description provided for @function.
  ///
  /// In en, this message translates to:
  /// **'Function'**
  String get function;

  /// No description provided for @shortcut.
  ///
  /// In en, this message translates to:
  /// **'Shortcut'**
  String get shortcut;

  /// No description provided for @editShortcut.
  ///
  /// In en, this message translates to:
  /// **'Edit Shortcut'**
  String get editShortcut;

  /// No description provided for @fixedShortcut.
  ///
  /// In en, this message translates to:
  /// **'Fixed Shortcut'**
  String get fixedShortcut;

  /// No description provided for @invalidShortcut.
  ///
  /// In en, this message translates to:
  /// **'Use at most one modifier key and one function key.'**
  String get invalidShortcut;

  /// No description provided for @duplicateShortcut.
  ///
  /// In en, this message translates to:
  /// **'This shortcut is already in use.'**
  String get duplicateShortcut;

  /// No description provided for @pressShortcut.
  ///
  /// In en, this message translates to:
  /// **'Press shortcut...'**
  String get pressShortcut;

  /// No description provided for @shortcutInstruction.
  ///
  /// In en, this message translates to:
  /// **'Press a key or a combination of a modifier key and another key.'**
  String get shortcutInstruction;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @apply.
  ///
  /// In en, this message translates to:
  /// **'Apply'**
  String get apply;

  /// No description provided for @close.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get close;

  /// No description provided for @chatList.
  ///
  /// In en, this message translates to:
  /// **'Conversation List'**
  String get chatList;

  /// No description provided for @newConversation.
  ///
  /// In en, this message translates to:
  /// **'New Conversation'**
  String get newConversation;

  /// No description provided for @createNewConversation.
  ///
  /// In en, this message translates to:
  /// **'Create New Conversation'**
  String get createNewConversation;

  /// No description provided for @deleteConversation.
  ///
  /// In en, this message translates to:
  /// **'Delete Conversation'**
  String get deleteConversation;

  /// No description provided for @deleteConversationTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete Conversation?'**
  String get deleteConversationTitle;

  /// No description provided for @deleteConversationContent.
  ///
  /// In en, this message translates to:
  /// **'This conversation and its messages will be deleted.'**
  String get deleteConversationContent;

  /// No description provided for @delete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get delete;

  /// No description provided for @renameConversation.
  ///
  /// In en, this message translates to:
  /// **'Rename Conversation'**
  String get renameConversation;

  /// No description provided for @conversationName.
  ///
  /// In en, this message translates to:
  /// **'Conversation Name'**
  String get conversationName;

  /// No description provided for @rename.
  ///
  /// In en, this message translates to:
  /// **'Rename'**
  String get rename;

  /// No description provided for @pin.
  ///
  /// In en, this message translates to:
  /// **'Pin'**
  String get pin;

  /// No description provided for @unpin.
  ///
  /// In en, this message translates to:
  /// **'Unpin'**
  String get unpin;

  /// No description provided for @archive.
  ///
  /// In en, this message translates to:
  /// **'Archive'**
  String get archive;

  /// No description provided for @unarchive.
  ///
  /// In en, this message translates to:
  /// **'Restore'**
  String get unarchive;

  /// No description provided for @options.
  ///
  /// In en, this message translates to:
  /// **'Options'**
  String get options;

  /// No description provided for @closeSidebar.
  ///
  /// In en, this message translates to:
  /// **'Close Sidebar'**
  String get closeSidebar;

  /// No description provided for @searchConversations.
  ///
  /// In en, this message translates to:
  /// **'Search Conversations'**
  String get searchConversations;

  /// No description provided for @recent.
  ///
  /// In en, this message translates to:
  /// **'Recent'**
  String get recent;

  /// No description provided for @saved.
  ///
  /// In en, this message translates to:
  /// **'Saved'**
  String get saved;

  /// No description provided for @noConversations.
  ///
  /// In en, this message translates to:
  /// **'No conversations'**
  String get noConversations;

  /// No description provided for @messageSearch.
  ///
  /// In en, this message translates to:
  /// **'Search Messages'**
  String get messageSearch;

  /// No description provided for @messageSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Enter text to search...'**
  String get messageSearchHint;

  /// No description provided for @noMessagesFound.
  ///
  /// In en, this message translates to:
  /// **'No messages found.'**
  String get noMessagesFound;

  /// No description provided for @addAttachment.
  ///
  /// In en, this message translates to:
  /// **'Attach File'**
  String get addAttachment;

  /// No description provided for @removeAttachment.
  ///
  /// In en, this message translates to:
  /// **'Remove File'**
  String get removeAttachment;

  /// No description provided for @messagePlaceholder.
  ///
  /// In en, this message translates to:
  /// **'Message Alpha...'**
  String get messagePlaceholder;

  /// No description provided for @stop.
  ///
  /// In en, this message translates to:
  /// **'Stop'**
  String get stop;

  /// No description provided for @send.
  ///
  /// In en, this message translates to:
  /// **'Send'**
  String get send;

  /// No description provided for @copy.
  ///
  /// In en, this message translates to:
  /// **'Copy'**
  String get copy;

  /// No description provided for @copied.
  ///
  /// In en, this message translates to:
  /// **'Copied'**
  String get copied;

  /// No description provided for @edit.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get edit;

  /// No description provided for @download.
  ///
  /// In en, this message translates to:
  /// **'Download'**
  String get download;

  /// No description provided for @downloadAttachmentTitle.
  ///
  /// In en, this message translates to:
  /// **'Save Attachment'**
  String get downloadAttachmentTitle;

  /// No description provided for @fileNotFound.
  ///
  /// In en, this message translates to:
  /// **'File not found: {name}'**
  String fileNotFound(Object name);

  /// No description provided for @fileSaved.
  ///
  /// In en, this message translates to:
  /// **'File saved: {name}'**
  String fileSaved(Object name);

  /// No description provided for @fileLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not load file: {error}'**
  String fileLoadFailed(Object error);

  /// No description provided for @modelLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not load model list: {error}'**
  String modelLoadFailed(Object error);

  /// No description provided for @modelNoCategory.
  ///
  /// In en, this message translates to:
  /// **'No models in this category.'**
  String get modelNoCategory;

  /// No description provided for @selectAiModel.
  ///
  /// In en, this message translates to:
  /// **'Select AI Model'**
  String get selectAiModel;

  /// No description provided for @reloadModels.
  ///
  /// In en, this message translates to:
  /// **'Reload Model List'**
  String get reloadModels;

  /// No description provided for @auto.
  ///
  /// In en, this message translates to:
  /// **'Auto'**
  String get auto;

  /// No description provided for @manual.
  ///
  /// In en, this message translates to:
  /// **'Manual'**
  String get manual;

  /// No description provided for @localAi.
  ///
  /// In en, this message translates to:
  /// **'Local'**
  String get localAi;

  /// No description provided for @modelsCount.
  ///
  /// In en, this message translates to:
  /// **'{count} models'**
  String modelsCount(Object count);

  /// No description provided for @historyLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not load history: {error}'**
  String historyLoadFailed(Object error);

  /// No description provided for @atlUpdated.
  ///
  /// In en, this message translates to:
  /// **'The latest ATL rules have been updated automatically!'**
  String get atlUpdated;

  /// No description provided for @thinking.
  ///
  /// In en, this message translates to:
  /// **'Thinking...'**
  String get thinking;

  /// No description provided for @stopGeneration.
  ///
  /// In en, this message translates to:
  /// **'Stop Generation'**
  String get stopGeneration;

  /// No description provided for @unknownSize.
  ///
  /// In en, this message translates to:
  /// **'Unknown Size'**
  String get unknownSize;

  /// No description provided for @alphaDisclaimer.
  ///
  /// In en, this message translates to:
  /// **'Alpha can make mistakes. Verify important information.'**
  String get alphaDisclaimer;

  /// No description provided for @pinned.
  ///
  /// In en, this message translates to:
  /// **'Pinned'**
  String get pinned;

  /// No description provided for @archived.
  ///
  /// In en, this message translates to:
  /// **'Archived'**
  String get archived;

  /// No description provided for @noConversationSearchResult.
  ///
  /// In en, this message translates to:
  /// **'No conversations found.'**
  String get noConversationSearchResult;

  /// No description provided for @noArchivedConversations.
  ///
  /// In en, this message translates to:
  /// **'No archived conversations.'**
  String get noArchivedConversations;

  /// No description provided for @copiedCommand.
  ///
  /// In en, this message translates to:
  /// **'Command Copied'**
  String get copiedCommand;

  /// No description provided for @copiedCode.
  ///
  /// In en, this message translates to:
  /// **'Code Copied'**
  String get copiedCode;

  /// No description provided for @code.
  ///
  /// In en, this message translates to:
  /// **'CODE'**
  String get code;

  /// No description provided for @terminal.
  ///
  /// In en, this message translates to:
  /// **'TERMINAL'**
  String get terminal;

  /// No description provided for @responseModel.
  ///
  /// In en, this message translates to:
  /// **'Response Model'**
  String get responseModel;

  /// No description provided for @otherModelGroups.
  ///
  /// In en, this message translates to:
  /// **'Other Model Groups'**
  String get otherModelGroups;

  /// No description provided for @addApiKeyToLoadModels.
  ///
  /// In en, this message translates to:
  /// **'Add a Gemini API Key in Settings to load models.'**
  String get addApiKeyToLoadModels;

  /// No description provided for @localModelReady.
  ///
  /// In en, this message translates to:
  /// **'{model} • Ready on this device'**
  String localModelReady(Object model);

  /// No description provided for @localModelNotInitialized.
  ///
  /// In en, this message translates to:
  /// **'Model could not be initialized'**
  String get localModelNotInitialized;

  /// No description provided for @localModelPreparing.
  ///
  /// In en, this message translates to:
  /// **'Preparing the model on this device...'**
  String get localModelPreparing;

  /// No description provided for @localModelLoading.
  ///
  /// In en, this message translates to:
  /// **'Local model is loading or not ready.'**
  String get localModelLoading;

  /// No description provided for @localModelLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not load Local model: {detail}'**
  String localModelLoadFailed(Object detail);

  /// No description provided for @keyboardShortcutsTitle.
  ///
  /// In en, this message translates to:
  /// **'Keyboard Shortcuts'**
  String get keyboardShortcutsTitle;

  /// No description provided for @deleteConversationPermanent.
  ///
  /// In en, this message translates to:
  /// **'This conversation and all of its messages will be permanently deleted.'**
  String get deleteConversationPermanent;

  /// No description provided for @geminiApiKeyRequiredShort.
  ///
  /// In en, this message translates to:
  /// **'Auto/Manual mode requires an API key.'**
  String get geminiApiKeyRequiredShort;

  /// No description provided for @modelCategoryTextOut.
  ///
  /// In en, this message translates to:
  /// **'Response Model'**
  String get modelCategoryTextOut;

  /// No description provided for @modelCategoryImage.
  ///
  /// In en, this message translates to:
  /// **'Image Generation'**
  String get modelCategoryImage;

  /// No description provided for @modelCategoryVideo.
  ///
  /// In en, this message translates to:
  /// **'Video Generation'**
  String get modelCategoryVideo;

  /// No description provided for @modelCategoryAudio.
  ///
  /// In en, this message translates to:
  /// **'Audio'**
  String get modelCategoryAudio;

  /// No description provided for @modelCategoryEmbedding.
  ///
  /// In en, this message translates to:
  /// **'Embedding'**
  String get modelCategoryEmbedding;

  /// No description provided for @modelCategoryOther.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get modelCategoryOther;

  /// No description provided for @shortcutPalette.
  ///
  /// In en, this message translates to:
  /// **'Command Palette – Search & Actions'**
  String get shortcutPalette;

  /// No description provided for @shortcutFile.
  ///
  /// In en, this message translates to:
  /// **'File – Upload File'**
  String get shortcutFile;

  /// No description provided for @shortcutSearch.
  ///
  /// In en, this message translates to:
  /// **'Search – Find Messages'**
  String get shortcutSearch;

  /// No description provided for @shortcutNew.
  ///
  /// In en, this message translates to:
  /// **'New – New Conversation'**
  String get shortcutNew;

  /// No description provided for @shortcutDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete – Delete Conversation'**
  String get shortcutDelete;

  /// No description provided for @shortcutSidebar.
  ///
  /// In en, this message translates to:
  /// **'Sidebar – Toggle Sidebar'**
  String get shortcutSidebar;

  /// No description provided for @shortcutKeymap.
  ///
  /// In en, this message translates to:
  /// **'Keymap – Shortcut List'**
  String get shortcutKeymap;

  /// No description provided for @shortcutStop.
  ///
  /// In en, this message translates to:
  /// **'Stop Generation'**
  String get shortcutStop;

  /// No description provided for @shortcutBranch.
  ///
  /// In en, this message translates to:
  /// **'Branch – Branch from Last Prompt'**
  String get shortcutBranch;

  /// No description provided for @shortcutCompress.
  ///
  /// In en, this message translates to:
  /// **'Compress – Compress Context'**
  String get shortcutCompress;

  /// No description provided for @shortcutExport.
  ///
  /// In en, this message translates to:
  /// **'Export – Export JSON'**
  String get shortcutExport;

  /// No description provided for @shortcutStats.
  ///
  /// In en, this message translates to:
  /// **'Stats – Model Analytics'**
  String get shortcutStats;

  /// No description provided for @shortcutSkills.
  ///
  /// In en, this message translates to:
  /// **'Skills – Manage Skills'**
  String get shortcutSkills;

  /// No description provided for @apiKeysAndProviders.
  ///
  /// In en, this message translates to:
  /// **'API Keys'**
  String get apiKeysAndProviders;

  /// No description provided for @addApiKey.
  ///
  /// In en, this message translates to:
  /// **'Add API Key'**
  String get addApiKey;

  /// No description provided for @provider.
  ///
  /// In en, this message translates to:
  /// **'Provider'**
  String get provider;

  /// No description provided for @keyLabel.
  ///
  /// In en, this message translates to:
  /// **'Label'**
  String get keyLabel;

  /// No description provided for @apiKey.
  ///
  /// In en, this message translates to:
  /// **'API Key'**
  String get apiKey;

  /// No description provided for @apiKeyHint.
  ///
  /// In en, this message translates to:
  /// **'Paste your API Key here'**
  String get apiKeyHint;

  /// No description provided for @baseUrl.
  ///
  /// In en, this message translates to:
  /// **'Base URL'**
  String get baseUrl;

  /// No description provided for @baseUrlOptional.
  ///
  /// In en, this message translates to:
  /// **'Base URL'**
  String get baseUrlOptional;

  /// No description provided for @baseUrlHint.
  ///
  /// In en, this message translates to:
  /// **'https://api.example.com/v1'**
  String get baseUrlHint;

  /// No description provided for @advancedOptional.
  ///
  /// In en, this message translates to:
  /// **'Advanced'**
  String get advancedOptional;

  /// No description provided for @customModelsLabel.
  ///
  /// In en, this message translates to:
  /// **'Custom Models'**
  String get customModelsLabel;

  /// No description provided for @customModelsHint.
  ///
  /// In en, this message translates to:
  /// **'gemini-3.5-flash-lite, deepseek-chat'**
  String get customModelsHint;

  /// No description provided for @noUrlRequiredHint.
  ///
  /// In en, this message translates to:
  /// **'No URL required — Alpha uses the official endpoint automatically.'**
  String get noUrlRequiredHint;

  /// No description provided for @autoDetectedProvider.
  ///
  /// In en, this message translates to:
  /// **'Detected: {provider}'**
  String autoDetectedProvider(Object provider);

  /// No description provided for @validateKey.
  ///
  /// In en, this message translates to:
  /// **'Check Key'**
  String get validateKey;

  /// No description provided for @keyValidModelsFound.
  ///
  /// In en, this message translates to:
  /// **'Key valid • {count} usable chat models'**
  String keyValidModelsFound(Object count);

  /// No description provided for @keyValidationFailed.
  ///
  /// In en, this message translates to:
  /// **'Validation failed: {error}'**
  String keyValidationFailed(Object error);

  /// No description provided for @noApiKeysConfigured.
  ///
  /// In en, this message translates to:
  /// **'No API Keys Configured Yet'**
  String get noApiKeysConfigured;

  /// No description provided for @noApiKeysSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Add a key for Google Gemini, ChatGPT, OpenRouter, Groq, DeepSeek, or any OpenAI-compatible API.'**
  String get noApiKeysSubtitle;

  /// No description provided for @activeKeysSummary.
  ///
  /// In en, this message translates to:
  /// **'{active}/{total} keys active'**
  String activeKeysSummary(Object active, Object total);

  /// No description provided for @editKey.
  ///
  /// In en, this message translates to:
  /// **'Edit Key'**
  String get editKey;

  /// No description provided for @deleteKey.
  ///
  /// In en, this message translates to:
  /// **'Delete Key'**
  String get deleteKey;

  /// No description provided for @moveUp.
  ///
  /// In en, this message translates to:
  /// **'Move Up Priority'**
  String get moveUp;

  /// No description provided for @moveDown.
  ///
  /// In en, this message translates to:
  /// **'Move Down Priority'**
  String get moveDown;

  /// No description provided for @rotationStrategy.
  ///
  /// In en, this message translates to:
  /// **'Key & Model Rotation Strategy'**
  String get rotationStrategy;

  /// No description provided for @strategySmartFallback.
  ///
  /// In en, this message translates to:
  /// **'Smart Fallback'**
  String get strategySmartFallback;

  /// No description provided for @strategySmartFallbackDesc.
  ///
  /// In en, this message translates to:
  /// **'Keep best route; rotate key then fallback model.'**
  String get strategySmartFallbackDesc;

  /// No description provided for @strategyRoundRobin.
  ///
  /// In en, this message translates to:
  /// **'Round-Robin'**
  String get strategyRoundRobin;

  /// No description provided for @strategyRoundRobinDesc.
  ///
  /// In en, this message translates to:
  /// **'Spread requests evenly across active keys.'**
  String get strategyRoundRobinDesc;

  /// No description provided for @strategyPriorityOrder.
  ///
  /// In en, this message translates to:
  /// **'Priority Order'**
  String get strategyPriorityOrder;

  /// No description provided for @strategyPriorityOrderDesc.
  ///
  /// In en, this message translates to:
  /// **'Try keys strictly top to bottom.'**
  String get strategyPriorityOrderDesc;

  /// No description provided for @conciseSystemPrompt.
  ///
  /// In en, this message translates to:
  /// **'Concise System Prompt'**
  String get conciseSystemPrompt;

  /// No description provided for @conciseSystemPromptDesc.
  ///
  /// In en, this message translates to:
  /// **'Minimal system instruction to save tokens.'**
  String get conciseSystemPromptDesc;

  /// No description provided for @searchModelsHint.
  ///
  /// In en, this message translates to:
  /// **'Search models by name or provider...'**
  String get searchModelsHint;

  /// No description provided for @filterAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get filterAll;

  /// No description provided for @filterFree.
  ///
  /// In en, this message translates to:
  /// **'Free'**
  String get filterFree;

  /// No description provided for @filterVision.
  ///
  /// In en, this message translates to:
  /// **'Vision'**
  String get filterVision;

  /// No description provided for @filterReasoning.
  ///
  /// In en, this message translates to:
  /// **'Reasoning'**
  String get filterReasoning;

  /// No description provided for @allProviders.
  ///
  /// In en, this message translates to:
  /// **'All Providers'**
  String get allProviders;

  /// No description provided for @testSingleModel.
  ///
  /// In en, this message translates to:
  /// **'Test Model'**
  String get testSingleModel;

  /// No description provided for @modelTestSuccess.
  ///
  /// In en, this message translates to:
  /// **'{model} responded successfully.'**
  String modelTestSuccess(Object model);

  /// No description provided for @modelTestUnavailable.
  ///
  /// In en, this message translates to:
  /// **'{model} is unavailable or unsupported.'**
  String modelTestUnavailable(Object model);

  /// No description provided for @modelTestUncertain.
  ///
  /// In en, this message translates to:
  /// **'{model} did not respond in time.'**
  String modelTestUncertain(Object model);

  /// No description provided for @freeBadge.
  ///
  /// In en, this message translates to:
  /// **'FREE'**
  String get freeBadge;

  /// No description provided for @visionBadge.
  ///
  /// In en, this message translates to:
  /// **'VISION'**
  String get visionBadge;

  /// No description provided for @reasoningBadge.
  ///
  /// In en, this message translates to:
  /// **'REASONING'**
  String get reasoningBadge;

  /// No description provided for @noModelsMatchingFilter.
  ///
  /// In en, this message translates to:
  /// **'No usable chat models match your current filter.'**
  String get noModelsMatchingFilter;

  /// No description provided for @emptyWelcomeTitle.
  ///
  /// In en, this message translates to:
  /// **'How can Alpha help?'**
  String get emptyWelcomeTitle;

  /// No description provided for @emptyWelcomeSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Multi-provider • zero-token discovery.'**
  String get emptyWelcomeSubtitle;

  /// No description provided for @addKeyToStart.
  ///
  /// In en, this message translates to:
  /// **'Add API Key'**
  String get addKeyToStart;

  /// No description provided for @useLocalAi.
  ///
  /// In en, this message translates to:
  /// **'Use Local AI'**
  String get useLocalAi;

  /// No description provided for @scrollToBottom.
  ///
  /// In en, this message translates to:
  /// **'Scroll to Bottom'**
  String get scrollToBottom;

  /// No description provided for @regenerate.
  ///
  /// In en, this message translates to:
  /// **'Regenerate'**
  String get regenerate;

  /// No description provided for @retry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get retry;

  /// No description provided for @thinkingProcess.
  ///
  /// In en, this message translates to:
  /// **'Reasoning Process'**
  String get thinkingProcess;

  /// No description provided for @switchedRouteNotice.
  ///
  /// In en, this message translates to:
  /// **'Rotated to {route} due to temporary limit'**
  String switchedRouteNotice(Object route);

  /// No description provided for @composerDesktopHint.
  ///
  /// In en, this message translates to:
  /// **'Enter to send • Shift+Enter for new line'**
  String get composerDesktopHint;

  /// No description provided for @today.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get today;

  /// No description provided for @last7Days.
  ///
  /// In en, this message translates to:
  /// **'Previous 7 Days'**
  String get last7Days;

  /// No description provided for @older.
  ///
  /// In en, this message translates to:
  /// **'Older'**
  String get older;

  /// No description provided for @apiKeyAndUrlRequired.
  ///
  /// In en, this message translates to:
  /// **'Please enter a valid API Key and Base URL.'**
  String get apiKeyAndUrlRequired;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'vi'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'vi':
      return AppLocalizationsVi();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
