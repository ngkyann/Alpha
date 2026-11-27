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
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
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

  /// No description provided for @changeTheme.
  ///
  /// In en, this message translates to:
  /// **'Change theme'**
  String get changeTheme;

  /// No description provided for @geminiApiKey.
  ///
  /// In en, this message translates to:
  /// **'Gemini API Key'**
  String get geminiApiKey;

  /// No description provided for @apiKeyNotSet.
  ///
  /// In en, this message translates to:
  /// **'API Key is not set'**
  String get apiKeyNotSet;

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

  /// No description provided for @editApiKey.
  ///
  /// In en, this message translates to:
  /// **'Edit API Key'**
  String get editApiKey;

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

  /// No description provided for @updateAtl.
  ///
  /// In en, this message translates to:
  /// **'Update ATL'**
  String get updateAtl;

  /// No description provided for @alphaAiAssistant.
  ///
  /// In en, this message translates to:
  /// **'AI assistant application'**
  String get alphaAiAssistant;

  /// No description provided for @appVersion.
  ///
  /// In en, this message translates to:
  /// **'App Version'**
  String get appVersion;

  /// No description provided for @systemInformation.
  ///
  /// In en, this message translates to:
  /// **'System information'**
  String get systemInformation;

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
  /// **'Edit shortcut'**
  String get editShortcut;

  /// No description provided for @fixedShortcut.
  ///
  /// In en, this message translates to:
  /// **'Fixed shortcut'**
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
  /// **'Conversation list'**
  String get chatList;

  /// No description provided for @newConversation.
  ///
  /// In en, this message translates to:
  /// **'New conversation'**
  String get newConversation;

  /// No description provided for @createNewConversation.
  ///
  /// In en, this message translates to:
  /// **'Create new conversation'**
  String get createNewConversation;

  /// No description provided for @deleteConversation.
  ///
  /// In en, this message translates to:
  /// **'Delete conversation'**
  String get deleteConversation;

  /// No description provided for @deleteConversationTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete conversation?'**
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
  /// **'Rename conversation'**
  String get renameConversation;

  /// No description provided for @conversationName.
  ///
  /// In en, this message translates to:
  /// **'Conversation name'**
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
  /// **'Close sidebar'**
  String get closeSidebar;

  /// No description provided for @searchConversations.
  ///
  /// In en, this message translates to:
  /// **'Search conversations'**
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
  /// **'Search messages in conversation'**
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
  /// **'Attach file'**
  String get addAttachment;

  /// No description provided for @removeAttachment.
  ///
  /// In en, this message translates to:
  /// **'Remove file'**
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
  /// **'Save attachment'**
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

  /// No description provided for @enterApiKeyFirst.
  ///
  /// In en, this message translates to:
  /// **'Please enter the Gemini API Key in Settings.'**
  String get enterApiKeyFirst;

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
  /// **'Reload model list'**
  String get reloadModels;

  /// No description provided for @selectModel.
  ///
  /// In en, this message translates to:
  /// **'Select model'**
  String get selectModel;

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
  /// **'Local AI'**
  String get localAi;

  /// No description provided for @autoDescription.
  ///
  /// In en, this message translates to:
  /// **'Automatically switch models when a compatible error occurs.'**
  String get autoDescription;

  /// No description provided for @manualDescription.
  ///
  /// In en, this message translates to:
  /// **'Use the selected Text-out model.'**
  String get manualDescription;

  /// No description provided for @localAiDescription.
  ///
  /// In en, this message translates to:
  /// **'Use the local GGUF model on this device.'**
  String get localAiDescription;

  /// No description provided for @modelTextOut.
  ///
  /// In en, this message translates to:
  /// **'Text-out'**
  String get modelTextOut;

  /// No description provided for @modelImage.
  ///
  /// In en, this message translates to:
  /// **'Image'**
  String get modelImage;

  /// No description provided for @modelVideo.
  ///
  /// In en, this message translates to:
  /// **'Video'**
  String get modelVideo;

  /// No description provided for @modelAudio.
  ///
  /// In en, this message translates to:
  /// **'Audio'**
  String get modelAudio;

  /// No description provided for @modelEmbedding.
  ///
  /// In en, this message translates to:
  /// **'Embedding'**
  String get modelEmbedding;

  /// No description provided for @modelOther.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get modelOther;

  /// No description provided for @modelAvailable.
  ///
  /// In en, this message translates to:
  /// **'Available'**
  String get modelAvailable;

  /// No description provided for @modelUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Unavailable'**
  String get modelUnavailable;

  /// No description provided for @modelNotTested.
  ///
  /// In en, this message translates to:
  /// **'Not tested'**
  String get modelNotTested;

  /// No description provided for @noModelsInCategory.
  ///
  /// In en, this message translates to:
  /// **'No models in this category.'**
  String get noModelsInCategory;

  /// No description provided for @noTextModels.
  ///
  /// In en, this message translates to:
  /// **'No tested and available Text-out model.'**
  String get noTextModels;

  /// No description provided for @selectTextModel.
  ///
  /// In en, this message translates to:
  /// **'Select Text-out model'**
  String get selectTextModel;

  /// No description provided for @textOutChat.
  ///
  /// In en, this message translates to:
  /// **'TEXT-OUT / CHAT'**
  String get textOutChat;

  /// No description provided for @modelsCount.
  ///
  /// In en, this message translates to:
  /// **'{count} models'**
  String modelsCount(Object count);

  /// No description provided for @retryModelList.
  ///
  /// In en, this message translates to:
  /// **'Retry model list'**
  String get retryModelList;

  /// No description provided for @modelListLoading.
  ///
  /// In en, this message translates to:
  /// **'Loading model list...'**
  String get modelListLoading;

  /// No description provided for @aiNotInitialized.
  ///
  /// In en, this message translates to:
  /// **'AI has not been initialized.'**
  String get aiNotInitialized;

  /// No description provided for @geminiApiKeyRequired.
  ///
  /// In en, this message translates to:
  /// **'Gemini API Key is required for Auto/Manual mode.'**
  String get geminiApiKeyRequired;

  /// No description provided for @sendMessageFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not send message: {error}'**
  String sendMessageFailed(Object error);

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

  /// No description provided for @atlUpdateNone.
  ///
  /// In en, this message translates to:
  /// **'No new update available.'**
  String get atlUpdateNone;

  /// No description provided for @atlUpdateFailed.
  ///
  /// In en, this message translates to:
  /// **'ATL update failed: {error}'**
  String atlUpdateFailed(Object error);

  /// No description provided for @clearConversationFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not clear conversation: {error}'**
  String clearConversationFailed(Object error);

  /// No description provided for @conversationCreated.
  ///
  /// In en, this message translates to:
  /// **'New conversation created'**
  String get conversationCreated;

  /// No description provided for @thinking.
  ///
  /// In en, this message translates to:
  /// **'Thinking...'**
  String get thinking;

  /// No description provided for @stopGeneration.
  ///
  /// In en, this message translates to:
  /// **'Stop generation'**
  String get stopGeneration;

  /// No description provided for @modelCooldown.
  ///
  /// In en, this message translates to:
  /// **'All AI models are currently cooling down.'**
  String get modelCooldown;

  /// No description provided for @noModelsConfigured.
  ///
  /// In en, this message translates to:
  /// **'No AI model is configured.'**
  String get noModelsConfigured;

  /// No description provided for @localAiUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Local AI is unavailable.'**
  String get localAiUnavailable;

  /// No description provided for @warningFileRead.
  ///
  /// In en, this message translates to:
  /// **'Warning while reading file'**
  String get warningFileRead;

  /// No description provided for @cannotExtractFile.
  ///
  /// In en, this message translates to:
  /// **'Could not extract file content'**
  String get cannotExtractFile;

  /// No description provided for @unknownSize.
  ///
  /// In en, this message translates to:
  /// **'Unknown size'**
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

  /// No description provided for @atlNeverLoaded.
  ///
  /// In en, this message translates to:
  /// **'Not available (never loaded)'**
  String get atlNeverLoaded;

  /// No description provided for @copiedCommand.
  ///
  /// In en, this message translates to:
  /// **'Command copied'**
  String get copiedCommand;

  /// No description provided for @copiedCode.
  ///
  /// In en, this message translates to:
  /// **'Code copied'**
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

  /// No description provided for @modeSelection.
  ///
  /// In en, this message translates to:
  /// **'Mode'**
  String get modeSelection;

  /// No description provided for @responseModel.
  ///
  /// In en, this message translates to:
  /// **'Response model'**
  String get responseModel;

  /// No description provided for @otherModelGroups.
  ///
  /// In en, this message translates to:
  /// **'Other model groups'**
  String get otherModelGroups;

  /// No description provided for @addApiKeyToLoadModels.
  ///
  /// In en, this message translates to:
  /// **'Add a Gemini API Key in Settings to load models.'**
  String get addApiKeyToLoadModels;

  /// No description provided for @noAvailableModelsRetry.
  ///
  /// In en, this message translates to:
  /// **'No available models. Use the reload button to retry.'**
  String get noAvailableModelsRetry;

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

  /// No description provided for @noAvailableApiKey.
  ///
  /// In en, this message translates to:
  /// **'Enter an API key in Settings, then start chatting.'**
  String get noAvailableApiKey;

  /// No description provided for @oldConversation.
  ///
  /// In en, this message translates to:
  /// **'Old conversation'**
  String get oldConversation;

  /// No description provided for @noAvailableApiKeyChat.
  ///
  /// In en, this message translates to:
  /// **'Enter an API key in Settings, then start chatting.'**
  String get noAvailableApiKeyChat;

  /// No description provided for @deleteConversationPermanent.
  ///
  /// In en, this message translates to:
  /// **'This conversation and all of its messages will be permanently deleted.'**
  String get deleteConversationPermanent;

  /// No description provided for @generationError.
  ///
  /// In en, this message translates to:
  /// **'Error: {error}'**
  String generationError(Object error);

  /// No description provided for @localModelLoadingOrUnavailable.
  ///
  /// In en, this message translates to:
  /// **'The Local model is loading or unavailable.'**
  String get localModelLoadingOrUnavailable;

  /// No description provided for @localModelLoadFailedDetail.
  ///
  /// In en, this message translates to:
  /// **'Could not load Local model: {detail}'**
  String localModelLoadFailedDetail(Object detail);

  /// No description provided for @geminiApiKeyRequiredShort.
  ///
  /// In en, this message translates to:
  /// **'Auto/Manual mode requires a Gemini API key.'**
  String get geminiApiKeyRequiredShort;

  /// No description provided for @modelStatusAvailable.
  ///
  /// In en, this message translates to:
  /// **'Available'**
  String get modelStatusAvailable;

  /// No description provided for @modelStatusUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Unavailable'**
  String get modelStatusUnavailable;

  /// No description provided for @modelStatusNotTested.
  ///
  /// In en, this message translates to:
  /// **'Not tested / temporary error'**
  String get modelStatusNotTested;

  /// No description provided for @modelCategoryTextOut.
  ///
  /// In en, this message translates to:
  /// **'Response model'**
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
  /// **'Audio / Live'**
  String get modelCategoryAudio;

  /// No description provided for @modelCategoryEmbedding.
  ///
  /// In en, this message translates to:
  /// **'Embedding'**
  String get modelCategoryEmbedding;

  /// No description provided for @modelCategoryOther.
  ///
  /// In en, this message translates to:
  /// **'Other / Specialized'**
  String get modelCategoryOther;

  /// No description provided for @shortcutFind.
  ///
  /// In en, this message translates to:
  /// **'Find – Add file'**
  String get shortcutFind;

  /// No description provided for @shortcutSearch.
  ///
  /// In en, this message translates to:
  /// **'Search – Search messages'**
  String get shortcutSearch;

  /// No description provided for @shortcutNew.
  ///
  /// In en, this message translates to:
  /// **'New – New conversation'**
  String get shortcutNew;

  /// No description provided for @shortcutDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete – Delete conversation'**
  String get shortcutDelete;

  /// No description provided for @shortcutSidebar.
  ///
  /// In en, this message translates to:
  /// **'Sidebar – Open/close sidebar'**
  String get shortcutSidebar;

  /// No description provided for @shortcutKeymap.
  ///
  /// In en, this message translates to:
  /// **'Keymap – Shortcut list'**
  String get shortcutKeymap;

  /// No description provided for @shortcutStop.
  ///
  /// In en, this message translates to:
  /// **'Stop generation'**
  String get shortcutStop;

  /// No description provided for @modelCooldownRemaining.
  ///
  /// In en, this message translates to:
  /// **'{model}: {seconds}s remaining'**
  String modelCooldownRemaining(Object model, Object seconds);

  /// No description provided for @oldConversationTitle.
  ///
  /// In en, this message translates to:
  /// **'New conversation'**
  String get oldConversationTitle;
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
