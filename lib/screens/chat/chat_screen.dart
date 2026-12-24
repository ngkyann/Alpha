import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/app_dependencies.dart';
import '../../core/constants.dart';
import '../../core/responsive.dart';
import '../../l10n/app_localizations.dart';
import '../../models/ai_generation_config.dart';
import '../../models/ai_provider_preset.dart';
import '../../models/api_key_account.dart';
import '../../models/attachment.dart';
import '../../models/chat_message.dart';
import '../../models/conversation.dart';
import '../../models/orchestration_plan.dart';
import '../../platform/file_bridge.dart';
import '../../services/agent_tool_service.dart';
import '../../services/ai_exceptions.dart';
import '../../services/ai_manager.dart';
import '../../services/ai_rotation_manager.dart';
import '../../services/api_key_pool_service.dart';
import '../../services/app_command_palette.dart';
import '../../services/attachment/attachment_service.dart';
import '../../services/atl_service.dart';
import '../../services/context_compression_service.dart';
import '../../services/conversation_json_service.dart';
import '../../services/custom_shortcuts_service.dart';
import '../../services/database_service.dart';
import '../../services/floating_bubble_controller.dart';
import '../../services/keyboard_shortcuts_service.dart';
import '../../services/memory_service.dart';
import '../../services/model_discovery_service.dart';
import '../../services/model_stats_service.dart';
import '../../services/orchestrator.dart';
import '../../services/prompt_version_engine.dart';
import '../../services/settings_service.dart';
import '../../services/skill_service.dart';
import '../../services/typing_smoother.dart';
import '../../widgets/ab_comparison_dialog.dart';
import '../../widgets/ai_controls_sheet.dart';
import '../../widgets/animated_hourglass_icon.dart';
import '../../widgets/api_key_dialogs.dart';
import '../../widgets/composer.dart';
import '../../widgets/context_compression_dialog.dart';
import '../../widgets/message_bubble.dart' show InlineModelOption;
import '../../widgets/model_selector_sheet.dart';
import '../../widgets/skill_install_confirm_dialog.dart';
import '../../widgets/temporary_chat_banner.dart';
import '../model_stats_screen.dart';
import '../settings_screen.dart';
import '../skills_hub_screen.dart';
import 'prompt_service.dart';
import 'widgets/chat_message_list.dart';
import 'widgets/conversation_sidebar.dart';

class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> with WidgetsBindingObserver {
  final _messages = <ChatMessage>[];
  final _allMessages = <ChatMessage>[];
  final _messageKeys = <String, GlobalKey>{};
  final _scrollController = ScrollController();
  final _scaffoldKey = GlobalKey<ScaffoldState>();
  final _composerKey = GlobalKey<ComposerState>();
  final _shortcutsService = KeyboardShortcutsService();
  final _customShortcutsService = CustomShortcutsService();
  Map<String, String> _shortcuts = {
    for (final d in KeyboardShortcutsService.definitions) d.id: d.defaultKey,
  };
  List<PromptShortcut> _promptShortcuts = [];
  bool _desktopSidebarVisible = true;
  double? _sidebarDragProgress;
  bool _mobileDrawerOpen = false;
  bool _showScrollToBottom = false;
  bool _userScrolledUp = false;
  bool _composerHiddenByScroll = false;
  bool _composerHasFocus = false;
  double _lastScrollPixels = 0;
  static const String _newChatDraftKey = '__new__';
  final Map<String, String> _draftsByConversation = {};
  AiGenerationConfig _generationConfig = AiGenerationConfig.balanced;

  final _settings = SettingsService();
  final _poolService = ApiKeyPoolService();
  final _dbService = DatabaseService();
  final _attachmentService = AttachmentService();
  late final _compressionService = ContextCompressionService(
    databaseService: _dbService,
  );
  late final _jsonService = ConversationJsonService(
    databaseService: _dbService,
  );
  final List<Conversation> _conversations = [];
  final List<Conversation> _relatedBranches = [];
  String? _currentConversationId;
  final TypingSmoother _typingQueue = TypingSmoother();
  final _atlService = AtlService();

  late final PromptService _promptService;
  final _modelDiscovery = ModelDiscoveryService();
  final _statsService = ModelStatsService();
  final _skillService = SkillService();
  late final _agentToolService = AgentToolService(skillService: _skillService);
  final _memoryService = MemoryService();
  late final Orchestrator _orchestrator = Orchestrator(
    localAi,
    atlService: _atlService,
    statsService: _statsService,
    skillService: _skillService,
    memoryService: _memoryService,
  );
  OrchestrationDecision? _lastOrchestration;

  AiMode _aiMode = AiMode.auto;
  WorkMode _workMode = WorkMode.chat;
  RotationStrategy _rotationStrategy = RotationStrategy.smartFallback;
  KeyTierPreference _keyTierPreference = KeyTierPreference.autoBySensitivity;
  bool _preferPaidSlot = false;
  bool _autoRecallEnabled = true;
  bool _autoBranchEnabled = false;
  String? _manualModel;
  String? _manualProviderId;
  bool _conciseSystemPrompt = false;

  List<ApiKeyAccount> _accounts = [];
  List<AvailableAiModel> _models = [];
  List<String> _atlTags = [];
  Future<List<AvailableAiModel>>? _refreshModelsFuture;

  bool _isTyping = false;
  bool _sending = false;

  StreamSubscription<String>? _generationSubscription;
  Completer<void>? _generationCompleter;
  bool _generationCancelled = false;

  AiRotationManager? _aiManager;

  int? _editingIndex;
  bool _pendingTemporaryChat = false;
  Timer? _expiryCheckTimer;
  DateTime _tempClockNow = DateTime.now();
  late final CommandPaletteChatDelegate _paletteDelegate;

  @override
  void initState() {
    super.initState();
    _paletteDelegate = CommandPaletteChatDelegate(
      toggleSidebar: _toggleSidebar,
      attachFile: () => _composerKey.currentState?.pickFiles(),
      searchMessages: () {
        if (_messages.isNotEmpty) _showMessageSearch();
      },
      newConversation: _startNewChat,
      deleteConversation: () {
        if (_messages.isNotEmpty && !_sending) _clearHistory();
      },
      branchLastPrompt: _branchFromLastPrompt,
      compressContext: () {
        if (_messages.length >= 2 && !_sending) {
          _compressContextInteractive();
        }
      },
      exportJson: _exportCurrentConversationJson,
      importJson: _importConversationsJson,
      showKeymap: _showKeymap,
      getConversations: () => List<Conversation>.unmodifiable(_conversations),
      openConversation: _openConversation,
      hasMessages: () => _messages.isNotEmpty,
      canCompress: () => _messages.length >= 2 && !_sending,
      isSending: () => _sending,
    );
    CommandPaletteController.instance.registerChatDelegate(_paletteDelegate);
    KeyboardShortcutsService.revision.addListener(_loadShortcuts);
    AppSettingsEvents.revision.addListener(_onExternalSettingsChanged);
    HardwareKeyboard.instance.addHandler(_handleGlobalHardwareKey);
    _scrollController.addListener(_onScrollChanged);

    WidgetsBinding.instance.addObserver(this);
    _expiryCheckTimer = Timer.periodic(
      const Duration(minutes: 1),
      (_) => _tickTemporaryConversations(),
    );
    _promptService = PromptService(atlService: _atlService);

    _loadSettingsAndKeys();
    _loadShortcuts();
    _loadConversations();
    _loadAtlTags();
    _autoCheckAtl();

    if (!kIsWeb) {
      localAi.initModelFromAssets().then((_) {
        if (mounted) setState(() {});
      });
    }
  }

  String get _activeDraftKey => _currentConversationId ?? _newChatDraftKey;

  void _saveDraft(String text) {
    final key = _activeDraftKey;
    if (text.isEmpty) {
      _draftsByConversation.remove(key);
    } else {
      _draftsByConversation[key] = text;
    }
  }

  void _restoreDraftForActiveConversation() {
    final draft = _draftsByConversation[_activeDraftKey] ?? '';
    _composerKey.currentState?.setDraftText(draft);
  }

  Future<void> _openAiControls() async {
    final updated = await showAiControlsSheet(
      context,
      current: _generationConfig,
      isDevMode: _workMode == WorkMode.dev,
    );
    if (updated == null || !mounted) return;
    setState(() => _generationConfig = updated);
  }

  void _onScrollChanged() {
    if (!_scrollController.hasClients) return;
    final pos = _scrollController.position;
    final distanceFromBottom = pos.maxScrollExtent - pos.pixels;
    final scrolledUp = distanceFromBottom > 140;
    final delta = pos.pixels - _lastScrollPixels;
    _lastScrollPixels = pos.pixels;

    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
    var nextHidden = _composerHiddenByScroll;
    if (keyboardOpen || _composerHasFocus || _sending || distanceFromBottom < 24) {
      nextHidden = false;
    } else if (delta > 12 && pos.pixels > 24) {
      nextHidden = true;
    } else if (delta < -10) {
      nextHidden = false;
    }

    if (scrolledUp != _userScrolledUp ||
        scrolledUp != _showScrollToBottom ||
        nextHidden != _composerHiddenByScroll) {
      setState(() {
        _userScrolledUp = scrolledUp;
        _showScrollToBottom = scrolledUp;
        _composerHiddenByScroll = nextHidden;
      });
    }
  }

  List<ApiKeyAccount> get _enabledAccounts => _accounts
      .where((a) => a.enabled && a.hasValidConfiguration)
      .toList(growable: false);

  bool get _hasConfiguredCredentials => _enabledAccounts.isNotEmpty;

  // ============================================================
  // DOWNLOAD ATTACHMENTS
  // ============================================================

  Future<void> _downloadAttachment(Attachment attachment) async {
    try {
      final bytes = await FileBridge.readBytes(
        attachment.path,
        inlineBase64: attachment.inlineData,
      );

      if (bytes == null || bytes.isEmpty) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppLocalizations.of(context).fileNotFound(attachment.name),
            ),
          ),
        );
        return;
      }

      if (!mounted) return;

      final savedUri = await FilePicker.saveFile(
        dialogTitle: AppLocalizations.of(context).downloadAttachmentTitle,
        fileName: attachment.name,
        bytes: bytes,
        mimeType: attachment.mimeType ?? 'application/octet-stream',
      );

      if (!mounted || (savedUri == null && !kIsWeb)) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLocalizations.of(context).fileSaved(attachment.name),
          ),
        ),
      );
    } catch (error, stackTrace) {
      debugPrint('[Chat] Download attachment error: $error');
      debugPrintStack(stackTrace: stackTrace);

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLocalizations.of(context).fileLoadFailed(error.toString()),
          ),
        ),
      );
    }
  }

  // ============================================================
  // LOAD SETTINGS & MULTI-KEY POOL
  // ============================================================

  Future<void> _loadSettingsAndKeys() async {
    final values = await Future.wait([
      _poolService.loadAccounts(),
      _poolService.loadRotationStrategy(),
      _poolService.loadKeyTierPreference(),
      _settings.getAiMode(),
      _settings.getManualModel(),
      _settings.getManualProviderId(),
      _settings.getConciseSystemPrompt(),
      _settings.getAutoRecallEnabled(),
      _customShortcutsService.loadShortcuts(),
      _settings.getAutoBranchEnabled(),
      _settings.getWorkMode(),
    ]);

    if (!mounted) return;

    final accounts = values[0] as List<ApiKeyAccount>;
    final strategy = values[1] as RotationStrategy;
    final tierPref = values[2] as KeyTierPreference;
    final modeStr = values[3] as String;
    final model = values[4] as String?;
    final providerId = values[5] as String?;
    final concise = values[6] as bool;
    final autoRecall = values[7] as bool;
    final promptShortcuts = values[8] as List<PromptShortcut>;
    final autoBranch = values[9] as bool;
    final workMode = values[10] as WorkMode;

    final oldFingerprints = _accounts.map((a) => a.fingerprint).join(',');
    final newFingerprints = accounts.map((a) => a.fingerprint).join(',');
    final poolChanged = oldFingerprints != newFingerprints;

    final resolvedMode = !kIsWeb && modeStr == AiConstants.offlineMode
        ? AiMode.offline
        : modeStr == AiConstants.manualMode &&
                model != null &&
                model.trim().isNotEmpty
        ? AiMode.manual
        : AiMode.auto;

    setState(() {
      _accounts = accounts;
      _rotationStrategy = strategy;
      _keyTierPreference = tierPref;
      _aiMode = resolvedMode;
      _manualModel = model;
      _manualProviderId = providerId;
      _conciseSystemPrompt = concise;
      _autoRecallEnabled = autoRecall;
      _autoBranchEnabled = autoBranch;
      _workMode = workMode;
      _promptShortcuts = promptShortcuts;
      if (poolChanged && _enabledAccounts.isEmpty) {
        _models = [];
      }
      _rebuildAiManager();
    });

    if (_enabledAccounts.isNotEmpty && (poolChanged || _models.isEmpty)) {
      await _refreshModels();
    }
  }

  Conversation? get _currentConversation {
    if (_currentConversationId == null) return null;
    for (final conv in _conversations) {
      if (conv.id == _currentConversationId) return conv;
    }
    return null;
  }

  void _rebuildAiManager() {
    if (_aiMode == AiMode.offline) {
      _aiManager = AiRotationManager(
        accounts: _accounts,
        discoveredModels: _models,
        mode: AiMode.offline,
        localService: localAi,
      );
      return;
    }

    if (_enabledAccounts.isEmpty) {
      _aiManager = null;
      return;
    }

    if (_aiMode == AiMode.manual &&
        (_manualModel == null || _manualModel!.trim().isEmpty)) {
      _aiMode = AiMode.auto;
    }

    _aiManager = AiRotationManager(
      accounts: _accounts,
      discoveredModels: _models,
      mode: _aiMode,
      strategy: _rotationStrategy,
      manualModel: _aiMode == AiMode.manual ? _manualModel : null,
      manualProviderId: _aiMode == AiMode.manual ? _manualProviderId : null,
      localService: localAi,
      modelDiscovery: _modelDiscovery,
      modelStatsService: _statsService,
      orchestratorRanking: _lastOrchestration?.rankedModels ?? const [],
      currentIntent: _lastOrchestration?.intent,
      tierPreference: _keyTierPreference,
      preferPaidSlot:
          _preferPaidSlot || (_lastOrchestration?.isSensitivePrompt ?? false),
    );
  }

  // ============================================================
  // ZERO-TOKEN MODEL DISCOVERY
  // ============================================================

  Future<List<AvailableAiModel>> _refreshModels({bool forceRefresh = false}) {
    final current = _refreshModelsFuture;
    if (current != null && !forceRefresh) return current;

    final future = _performRefreshModels(forceRefresh: forceRefresh);
    _refreshModelsFuture = future;

    return future.whenComplete(() {
      if (identical(_refreshModelsFuture, future)) {
        _refreshModelsFuture = null;
      }
    });
  }

  Future<List<AvailableAiModel>> _performRefreshModels({
    required bool forceRefresh,
  }) async {
    if (_enabledAccounts.isEmpty) {
      if (mounted) {
        setState(() {
          _models = [];
          _rebuildAiManager();
        });
      }
      return const [];
    }

    try {
      final models = await _modelDiscovery.getModelsForPool(
        _accounts,
        forceRefresh: forceRefresh,
      );

      if (!mounted) return models;

      setState(() {
        _models = models;
        _rebuildAiManager();
      });
      return models;
    } catch (e, stackTrace) {
      debugPrint('[ModelDiscovery] $e');
      debugPrintStack(stackTrace: stackTrace);

      if (mounted && forceRefresh) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppLocalizations.of(context).modelLoadFailed(e.toString()),
            ),
            duration: const Duration(seconds: 4),
          ),
        );
      }
      return _models;
    }
  }

  Future<List<ApiKeyAccount>?> _quickAddKeyForProvider(String? providerId) async {
    final created = await showApiKeyEditorDialog(
      context,
      initialProviderId: providerId,
      existingAccounts: _accounts,
      nextPriority: _accounts.length,
    );
    if (created == null || !mounted) return null;

    final updated = ApiKeyPoolService.enforceTwoSlotConstraints([
      ..._accounts,
      created,
    ]);
    await _poolService.saveAccounts(updated);
    if (!mounted) return null;
    setState(() {
      _accounts = updated;
      _rebuildAiManager();
    });
    await _refreshModels(forceRefresh: true);
    return _accounts;
  }

  Future<void> _openModelSelector() async {
    final result = await showModelSelectorHub(
      context,
      currentMode: _aiMode,
      currentStrategy: _rotationStrategy,
      currentManualModel: _manualModel,
      currentManualProviderId: _manualProviderId,
      accounts: _accounts,
      initialModels: _models,
      isLocalReady: localAi.isReady,
      localInitError: localAi.initializationError,
      onRefreshModels: ({bool forceRefresh = false}) =>
          _refreshModels(forceRefresh: forceRefresh),
      onTestSingleModel: _modelDiscovery.testSingleModel,
      onRequestQuickAddKey: _quickAddKeyForProvider,
    );

    if (result == null || !mounted) return;

    await _poolService.saveRotationStrategy(result.strategy);
    if (result.mode == AiMode.manual && result.manualModel != null) {
      await _settings.saveAiMode(AiConstants.manualMode);
      await _settings.saveManualModel(result.manualModel!);
      await _settings.saveManualProviderId(result.manualProviderId);
    } else {
      await _settings.saveAiMode(
        result.mode == AiMode.offline
            ? AiConstants.offlineMode
            : AiConstants.autoMode,
      );
    }

    if (!mounted) return;
    setState(() {
      _aiMode = result.mode;
      _rotationStrategy = result.strategy;
      if (result.mode == AiMode.manual) {
        _manualModel = result.manualModel;
        _manualProviderId = result.manualProviderId;
      }
      _rebuildAiManager();
    });
  }

  Future<void> _switchToLocalAi() async {
    if (kIsWeb || !localAi.isReady) return;
    await _settings.saveAiMode(AiConstants.offlineMode);
    if (!mounted) return;
    setState(() {
      _aiMode = AiMode.offline;
      _rebuildAiManager();
    });
  }

  String _activeRouteBadgeLabel(AppLocalizations l10n) {
    switch (_aiMode) {
      case AiMode.offline:
        return '${l10n.localAi} • ${LocalAiConstants.modelName}';
      case AiMode.manual:
        return _manualModel ?? l10n.manual;
      case AiMode.auto:
        final count = _enabledAccounts.length;
        if (count == 0) return l10n.addKeyToStart;
        final route = _aiManager?.activeRoute.value;
        if (route != null) {
          return '${l10n.auto} • ${route.modelId}';
        }
        return '${l10n.auto} • ${l10n.keysAvailableCount(count)}';
    }
  }

  // ============================================================
  // SHORTCUTS & SEARCH
  // ============================================================

  void _onExternalSettingsChanged() {
    if (!mounted) return;
    _loadSettingsAndKeys();
  }

  void _branchFromLastPrompt() {
    if (_messages.isEmpty || _sending) return;
    final lastUserIndex = _messages.lastIndexWhere(
      (m) => m.role == ChatRole.user,
    );
    _handleBranchMessage(lastUserIndex >= 0 ? lastUserIndex : _messages.length - 1);
  }

  Future<void> _loadShortcuts() async {
    final values = await _shortcutsService.load();
    if (mounted) setState(() => _shortcuts = values);
  }

  bool _matchesShortcut(String id, KeyEvent event) {
    return KeyboardShortcutsService.eventMatches(_shortcuts[id], event);
  }

  bool _handleGlobalHardwareKey(KeyEvent event) {
    if (event is! KeyDownEvent || !mounted) return false;
    if (ShortcutCaptureGuard.isCapturing) return false;
    if (!AppBreakpoints.supportsDesktopShortcuts(context)) return false;

    final route = ModalRoute.of(context);
    if (route != null && !route.isCurrent) return false;

    if (_matchesShortcut('stop', event)) {
      if (_sending) _stopGeneration();
      return true;
    }
    if (_matchesShortcut('palette', event)) {
      return false;
    }
    if (_matchesShortcut('new', event)) {
      _startNewChat();
      return true;
    }
    if (_matchesShortcut('delete', event)) {
      if (_messages.isNotEmpty && !_sending) _clearHistory();
      return true;
    }
    if (_matchesShortcut('file', event)) {
      _composerKey.currentState?.pickFiles();
      return true;
    }
    if (_matchesShortcut('search', event)) {
      _showMessageSearch();
      return true;
    }
    if (_matchesShortcut('branch', event)) {
      _branchFromLastPrompt();
      return true;
    }
    if (_matchesShortcut('compress', event)) {
      if (_messages.length >= 2 && !_sending) {
        _compressContextInteractive();
      }
      return true;
    }
    if (_matchesShortcut('export', event)) {
      _exportCurrentConversationJson();
      return true;
    }
    if (_matchesShortcut('stats', event)) {
      _openScreen(const ModelStatsScreen());
      return true;
    }
    if (_matchesShortcut('skills', event)) {
      _openScreen(const SkillsHubScreen());
      return true;
    }
    if (_matchesShortcut('keymap', event)) {
      _showKeymap();
      return true;
    }
    if (_matchesShortcut('sidebar', event)) {
      // When sidebar is bound to Esc and root host is mounted, root host
      // handles Esc with pop-first priority for pages/dialogs.
      if ((_shortcuts['sidebar'] ?? 'Esc').toLowerCase() == 'esc' &&
          CommandPaletteController.instance.hasHost) {
        return false;
      }
      _toggleSidebar();
      return true;
    }
    final keys = HardwareKeyboard.instance;
    final actualCombo = KeyboardShortcutsService.formatCombination(
      key: KeyboardShortcutsService.normalizeKey(event.logicalKey),
      control: keys.isControlPressed,
      shift: keys.isShiftPressed,
      alt: keys.isAltPressed,
    ).toLowerCase();
    for (final s in _promptShortcuts) {
      if (s.enabled &&
          s.hotkey != null &&
          s.hotkey!.trim().toLowerCase() == actualCombo) {
        _composerKey.currentState?.setText(s.apply(''));
        return true;
      }
    }
    return false;
  }

  void _toggleSidebar() {
    if (!mounted) return;
    if (MediaQuery.sizeOf(context).width >= 850) {
      setState(() {
        _sidebarDragProgress = null;
        _desktopSidebarVisible = !_desktopSidebarVisible;
      });
      return;
    }
    final scaffold = _scaffoldKey.currentState;
    if (scaffold == null) return;
    if (scaffold.isDrawerOpen || _mobileDrawerOpen) {
      Navigator.of(context).pop();
    } else {
      scaffold.openDrawer();
    }
  }

  void _onSidebarDragStart(DragStartDetails details) {
    setState(() {
      _sidebarDragProgress ??= _desktopSidebarVisible ? 1.0 : 0.0;
    });
  }

  void _onSidebarDragUpdate(DragUpdateDetails details) {
    final delta = details.primaryDelta ?? 0;
    if (delta == 0) return;
    final current = _sidebarDragProgress ?? (_desktopSidebarVisible ? 1.0 : 0.0);
    setState(() {
      _sidebarDragProgress =
          (current + delta / AppBreakpoints.sidebarWidth).clamp(0.0, 1.0);
    });
  }

  void _onSidebarDragEnd(DragEndDetails details) {
    final velocity = details.primaryVelocity ?? 0;
    final progress = _sidebarDragProgress ?? (_desktopSidebarVisible ? 1.0 : 0.0);
    final bool nextVisible;
    if (velocity.abs() > 260) {
      nextVisible = velocity > 0;
    } else {
      nextVisible = progress >= 0.5;
    }
    setState(() {
      _desktopSidebarVisible = nextVisible;
      _sidebarDragProgress = null;
    });
  }

  void _jumpToMessage(int messageIndex, ChatMessage message) {
    final key = _messageKeys[message.id];
    final targetContext = key?.currentContext;
    if (targetContext != null) {
      Scrollable.ensureVisible(
        targetContext,
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOut,
        alignment: 0.2,
      );
      return;
    }

    if (_scrollController.hasClients && _messages.isNotEmpty) {
      final ratio = messageIndex / _messages.length;
      final offset = (_scrollController.position.maxScrollExtent * ratio).clamp(
        0.0,
        _scrollController.position.maxScrollExtent,
      );
      _scrollController.animateTo(
        offset,
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOut,
      );
    }
  }

  Future<void> _showMessageSearch() async {
    final controller = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) {
          final l10n = AppLocalizations.of(context);
          final query = controller.text.trim().toLowerCase();
          final matches = <int>[];
          for (var i = 0; i < _messages.length; i++) {
            if (query.isNotEmpty &&
                _messages[i].content.toLowerCase().contains(query)) {
              matches.add(i);
            }
          }
          return AlertDialog(
            title: Text(l10n.messageSearch),
            content: SizedBox(
              width: 520,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: controller,
                    autofocus: true,
                    decoration: InputDecoration(
                      hintText: l10n.messageSearchHint,
                      prefixIcon: const Icon(Icons.search),
                    ),
                    onChanged: (_) => setDialogState(() {}),
                  ),
                  const SizedBox(height: 12),
                  if (query.isNotEmpty)
                    SizedBox(
                      height: 280,
                      child: matches.isEmpty
                          ? Center(child: Text(l10n.noMessagesFound))
                          : ListView.builder(
                              itemCount: matches.length,
                              itemBuilder: (_, index) {
                                final messageIndex = matches[index];
                                final message = _messages[messageIndex];
                                final preview = message.content.replaceAll(
                                  '\n',
                                  ' ',
                                );
                                return ListTile(
                                  dense: true,
                                  leading: Icon(
                                    message.role == ChatRole.user
                                        ? Icons.person_outline
                                        : Icons.smart_toy_outlined,
                                  ),
                                  title: Text(
                                    preview,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  onTap: () {
                                    Navigator.pop(dialogContext);
                                    _jumpToMessage(messageIndex, message);
                                  },
                                );
                              },
                            ),
                    ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: Text(l10n.close),
              ),
            ],
          );
        },
      ),
    );
    controller.dispose();
  }

  Future<void> _showKeymap() async {
    final current = await _shortcutsService.load();
    if (!mounted) return;
    final l10n = AppLocalizations.of(context);
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.keyboardShortcutsTitle),
        content: SizedBox(
          width: 420,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: KeyboardShortcutsService.definitions
                .map(
                  (definition) => ListTile(
                    dense: true,
                    title: Text(definition.localizedLabel(l10n)),
                    trailing: Text(
                      current[definition.id] ?? definition.defaultKey,
                    ),
                  ),
                )
                .toList(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(l10n.close),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // CHAT HISTORY
  // ============================================================

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_cleanupExpiredConversations(notifyIfActiveDeleted: true));
    }
  }

  Future<void> _tickTemporaryConversations() async {
    if (!mounted) return;
    final hasAnyTemp = _conversations.any((c) => c.isTemporary);
    if (!hasAnyTemp) return;
    setState(() => _tempClockNow = DateTime.now());
    await _cleanupExpiredConversations(notifyIfActiveDeleted: true);
  }

  Future<void> _cleanupExpiredConversations({
    bool notifyIfActiveDeleted = false,
  }) async {
    final deletedIds = await _dbService.deleteExpiredConversations();
    if (deletedIds.isEmpty || !mounted) return;

    final activeDeleted =
        _currentConversationId != null &&
        deletedIds.contains(_currentConversationId);
    if (activeDeleted) {
      _startNewChat();
    }
    await _refreshConversations();
    if (activeDeleted && notifyIfActiveDeleted && mounted) {
      final isVi = Localizations.localeOf(context).languageCode == 'vi';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isVi
                ? 'Cuộc trò chuyện tạm thời đã hết hạn và được tự động xóa.'
                : 'Temporary chat expired and was automatically deleted.',
          ),
        ),
      );
    }
  }

  Future<void> _extendCurrentTemporaryChat() async {
    final conv = _currentConversation;
    if (conv == null || !conv.isTemporary) return;
    final isVi = Localizations.localeOf(context).languageCode == 'vi';
    final updated = await _dbService.extendTemporaryConversation(conv.id);
    if (!mounted) return;
    if (updated == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isVi
                ? 'Bạn chỉ có thể gia hạn tối đa 1 lần mỗi ngày.'
                : 'You can extend a temporary chat at most once per day.',
          ),
        ),
      );
      return;
    }
    setState(() => _tempClockNow = DateTime.now());
    await _refreshConversations();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          isVi
              ? 'Đã gia hạn thêm 1 ngày cho cuộc trò chuyện tạm thời.'
              : 'Extended temporary chat by +1 day.',
        ),
      ),
    );
  }

  Future<void> _convertCurrentTemporaryToPermanent() async {
    final conv = _currentConversation;
    if (conv == null || !conv.isTemporary) return;
    final isVi = Localizations.localeOf(context).languageCode == 'vi';
    await _dbService.convertTemporaryToPermanent(conv.id);
    if (!mounted) return;
    await _refreshConversations();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          isVi
              ? 'Đã chuyển thành cuộc trò chuyện vĩnh viễn.'
              : 'Converted to a permanent conversation.',
        ),
      ),
    );
  }

  Future<void> _showCompressedContextDialog(Conversation conversation) async {
    final summary = conversation.contextSummary?.trim() ?? '';
    if (summary.isEmpty) return;
    final isVi = Localizations.localeOf(context).languageCode == 'vi';
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          isVi ? 'Ngữ cảnh đã nén của nhánh' : 'Compressed Branch Context',
        ),
        content: SingleChildScrollView(child: SelectableText(summary)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(isVi ? 'Đóng' : 'Close'),
          ),
        ],
      ),
    );
  }

  Future<void> _loadConversations() async {
    try {
      await _dbService.deleteExpiredConversations();
      final items = await _dbService.getConversations(includeArchived: true);
      if (!mounted) return;
      setState(() {
        _tempClockNow = DateTime.now();
        _conversations
          ..clear()
          ..addAll(items);
      });
      final active = items.where((item) => !item.isArchived).toList();
      if (active.isNotEmpty) {
        await _openConversation(active.first);
      }
    } catch (e, st) {
      debugPrint('[Chat] Load conversations: $e');
      debugPrintStack(stackTrace: st);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppLocalizations.of(context).historyLoadFailed(e.toString()),
            ),
          ),
        );
      }
    }
  }

  Future<void> _refreshConversations() async {
    final items = await _dbService.getConversations(includeArchived: true);
    if (!mounted) return;
    setState(() {
      _conversations
        ..clear()
        ..addAll(items);
    });
    await _refreshRelatedBranches();
  }

  Future<void> _refreshRelatedBranches() async {
    final current = _currentConversation;
    if (current == null) {
      if (_relatedBranches.isNotEmpty && mounted) {
        setState(() => _relatedBranches.clear());
      }
      return;
    }
    final related = await _dbService.getRelatedBranches(current);
    if (!mounted) return;
    setState(() {
      _relatedBranches
        ..clear()
        ..addAll(related);
    });
  }

  void _syncMessageKeys(List<ChatMessage> list) {
    for (final msg in list) {
      _messageKeys.putIfAbsent(msg.id, GlobalKey.new);
    }
  }

  Future<void> _openConversation(Conversation conversation) async {
    if (_sending) return;
    final messages = await _dbService.getMessages(conversation.id);
    if (!mounted) return;
    setState(() {
      _currentConversationId = conversation.id;
      _pendingTemporaryChat = false;
      _allMessages
        ..clear()
        ..addAll(messages);
      _messages
        ..clear()
        ..addAll(PromptVersionEngine.resolveActiveThread(_allMessages));
      _messageKeys.clear();
      _syncMessageKeys(_messages);
      _editingIndex = null;
      _userScrolledUp = false;
      _showScrollToBottom = false;
      _composerHiddenByScroll = false;
      _lastScrollPixels = 0;
    });
    _restoreDraftForActiveConversation();
    await _refreshRelatedBranches();
    _scrollToBottom(force: true);
  }

  void _startNewChat({bool temporary = false}) {
    if (_sending) return;
    setState(() {
      _currentConversationId = null;
      _pendingTemporaryChat = temporary;
      _tempClockNow = DateTime.now();
      _relatedBranches.clear();
      _allMessages.clear();
      _messages.clear();
      _messageKeys.clear();
      _editingIndex = null;
      _userScrolledUp = false;
      _showScrollToBottom = false;
      _composerHiddenByScroll = false;
      _lastScrollPixels = 0;
    });
    _restoreDraftForActiveConversation();
  }

  String _makeConversationTitle(String text) {
    final value = text.trim();
    if (value.isEmpty) return AppLocalizations.of(context).newConversation;
    return value.length <= 40 ? value : '${value.substring(0, 40)}...';
  }

  Future<String> _ensureCurrentConversation(String firstMessage) async {
    if (_currentConversationId != null) return _currentConversationId!;
    final expiresAt = _pendingTemporaryChat
        ? DateTime.now()
              .add(Conversation.temporaryLifetime)
              .millisecondsSinceEpoch
        : null;
    final conversation = await _dbService.createConversation(
      title: _makeConversationTitle(firstMessage),
      expiresAt: expiresAt,
    );
    if (mounted) {
      setState(() {
        _currentConversationId = conversation.id;
        _pendingTemporaryChat = false;
        _tempClockNow = DateTime.now();
      });
      await _refreshConversations();
    }
    return conversation.id;
  }

  Future<void> _renameConversation(String id, String title) async {
    await _dbService.renameConversation(id, title);
    await _refreshConversations();
  }

  Future<void> _toggleArchiveConversation(Conversation conversation) async {
    await _dbService.setConversationArchived(
      conversation.id,
      !conversation.isArchived,
    );
    if (!mounted) return;
    if (!conversation.isArchived && _currentConversationId == conversation.id) {
      _startNewChat();
    }
    await _refreshConversations();
  }

  Future<void> _togglePinConversation(Conversation conversation) async {
    await _dbService.setConversationPinned(
      conversation.id,
      !conversation.isPinned,
    );
    await _refreshConversations();
  }

  Future<void> _deleteConversation(Conversation conversation) async {
    await _dbService.deleteConversation(conversation.id);
    if (!mounted) return;
    if (_currentConversationId == conversation.id) _startNewChat();
    await _refreshConversations();
  }

  Widget _buildConversationSidebar({
    VoidCallback? closeDrawer,
    bool isDrawer = false,
  }) {
    return ConversationSidebar(
      isDrawer: isDrawer,
      conversations: _conversations,
      selectedConversationId: _currentConversationId,
      nowOverride: _tempClockNow,
      onNewChat: () {
        _startNewChat();
        closeDrawer?.call();
      },
      onSelect: (conversation) async {
        await _openConversation(conversation);
        closeDrawer?.call();
      },
      onRename: (id, title) => _renameConversation(id, title),
      onArchive: _toggleArchiveConversation,
      onPin: _togglePinConversation,
      onDelete: _deleteConversation,
      onExportConversation: _exportConversationJson,
      onClose: closeDrawer ?? _toggleSidebar,
      onOpenSkills: () {
        closeDrawer?.call();
        _openScreen(const SkillsHubScreen());
      },
      onOpenSettings: () {
        closeDrawer?.call();
        _openSettings();
      },
    );
  }

  Future<void> _openScreen(Widget screen) async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute(builder: (_) => screen),
    );
    if (mounted) setState(() {});
  }

  Future<void> _openSettings() async {
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => const SettingsScreen()),
    );

    await _loadSettingsAndKeys();
    await _loadShortcuts();
    if (saved == true) {
      await _loadAtlTags();
    }
  }

  // ============================================================
  // BRANCHING (DEEPSEEK STYLE), JSON EXPORT/IMPORT & COMPRESSION
  // ============================================================

  Future<void> _handleBranchMessage(int index) async {
    if (_sending || index < 0 || index >= _messages.length) return;
    final current = _currentConversation;
    if (current == null) return;

    final isVi = Localizations.localeOf(context).languageCode == 'vi';
    final baseTitle = _stripBranchSuffix(current.title);
    final branchNumber = _relatedBranches.length;
    final branchTitle = isVi
        ? '$baseTitle • Nhánh $branchNumber'
        : '$baseTitle • Branch $branchNumber';

    final priorMessages = index > 0
        ? List<ChatMessage>.from(_messages.sublist(0, index))
        : <ChatMessage>[];
    final selectedMessage = _messages[index];

    final summary = await _compressionService.buildBranchSummary(
      source: current,
      priorMessages: priorMessages,
    );

    final created = await _dbService.createCompressedConversationBranch(
      source: current,
      selectedMessage: selectedMessage,
      contextSummary: summary,
      branchTitle: branchTitle,
    );

    await _refreshConversations();
    if (!mounted) return;
    await _openConversation(created);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          isVi
              ? 'Đã tạo nhánh mới kèm ngữ cảnh nén: ${created.title}'
              : 'Branched with compressed context to ${created.title}',
        ),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  String _stripBranchSuffix(String title) {
    return title.trim().replaceFirst(RegExp(r'\s*•\s*(Nhánh|Branch)\s+\d+$'), '');
  }

  Future<void> _showAbComparisonDialog() async {
    if (_relatedBranches.length < 2) return;
    final branches = List<Conversation>.from(_relatedBranches);
    final loaded = await Future.wait(
      branches.map((b) => _dbService.getMessages(b.id)),
    );
    if (!mounted) return;

    final messagesByBranchId = <String, List<ChatMessage>>{
      for (var i = 0; i < branches.length; i++) branches[i].id: loaded[i],
    };
    final currentIndex = branches.indexWhere(
      (b) => b.id == _currentConversationId,
    );
    const initialA = 0;
    final initialB = currentIndex > 0 ? currentIndex : 1;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => _AbComparisonDialog(
        branches: branches,
        messagesByBranchId: messagesByBranchId,
        currentBranchId: _currentConversationId,
        initialLeftIndex: initialA,
        initialRightIndex: initialB,
        onSelectBranch: (branch) {
          Navigator.of(dialogContext).pop();
          if (branch.id != _currentConversationId) {
            _openConversation(branch);
          }
        },
      ),
    );
  }

  Future<void> _handleRecallMessage(int index) async {
    if (_sending || index < 0 || index >= _messages.length) return;
    final msg = _messages[index];
    if (msg.role != ChatRole.user) return;

    final isVi = Localizations.localeOf(context).languageCode == 'vi';
    if (_autoBranchEnabled && _currentConversationId != null && _aiManager != null) {
      if (_autoRecallEnabled) {
        final memories = await _memoryService.recallContext(msg.content);
        if (mounted && memories.isNotEmpty) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                isVi
                    ? 'Auto-Branch + Auto-Recall: tạo phiên bản mới với ${memories.length} ký ức ngữ cảnh'
                    : 'Auto-Branch + Auto-Recall: forked version with ${memories.length} memory items',
              ),
              duration: const Duration(seconds: 2),
            ),
          );
        }
      }
      await _handleSubmitInlineEdit(index, msg.content, null);
      return;
    }

    if (_autoRecallEnabled) {
      final memories = await _memoryService.recallContext(msg.content);
      if (mounted && memories.isNotEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isVi
                  ? 'Auto-Recall: đã kéo lại ${memories.length} ký ức ngữ cảnh cho prompt'
                  : 'Auto-Recall: attached ${memories.length} memory items',
            ),
            duration: const Duration(seconds: 2),
          ),
        );
      }
    }
    await _send(ComposerSubmission(text: msg.content, files: const []));
  }

  Future<void> _exportCurrentConversationJson() async {
    final current = _currentConversation;
    if (current == null) return;
    await _exportConversationJson(current);
  }

  Future<void> _exportConversationJson(Conversation conversation) async {
    final isVi = Localizations.localeOf(context).languageCode == 'vi';
    try {
      final msgs = conversation.id == _currentConversationId
          ? List<ChatMessage>.from(_messages)
          : await _dbService.getMessages(conversation.id);
      final jsonStr = _jsonService.encodeSingle(
        conversation: conversation,
        messages: msgs,
      );
      final safeSlug = conversation.title
          .replaceAll(RegExp(r'[^a-zA-Z0-9_-]+'), '_')
          .toLowerCase();
      final saved = await _jsonService.saveExportFile(
        jsonContent: jsonStr,
        fileName: 'alpha_${safeSlug.isEmpty ? "chat" : safeSlug}.json',
        dialogTitle: isVi ? 'Xuất hội thoại JSON' : 'Export Conversation JSON',
      );
      if (!mounted) return;
      if (saved != null || kIsWeb) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isVi ? 'Đã xuất file JSON thành công!' : 'Exported JSON file!',
            ),
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('JSON export error: $e')),
      );
    }
  }

  Future<void> _importConversationsJson() async {
    final isVi = Localizations.localeOf(context).languageCode == 'vi';
    try {
      final result = await _jsonService.pickAndImportJsonFile();
      if (result == null || !mounted) return;
      await _refreshConversations();
      if (!mounted) return;
      if (result.conversations.isNotEmpty) {
        await _openConversation(result.conversations.first);
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isVi
                ? 'Đã nhập ${result.importedCount} cuộc hội thoại từ JSON!'
                : 'Imported ${result.importedCount} conversation(s) from JSON!',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isVi ? 'Lỗi nhập JSON: $e' : 'JSON import failed: $e',
          ),
        ),
      );
    }
  }

  int? _activeModelContextWindow() {
    if (_aiMode == AiMode.manual && _manualModel != null) {
      for (final m in _models) {
        if (m.name == _manualModel && m.contextLength != null) {
          return m.contextLength;
        }
      }
    }
    final rankedBest = _lastOrchestration?.bestModel?.model.contextLength;
    return rankedBest;
  }

  Future<bool> _maybeHandleContextCompression({
    int pendingChars = 0,
    bool forceAsk = false,
  }) async {
    final conv = _currentConversation;
    if (conv == null) return true;

    final status = _compressionService.evaluateLoad(
      messages: _messages,
      conversation: conv,
      modelContextWindow: _activeModelContextWindow(),
      pendingInputChars: pendingChars,
    );

    if (!forceAsk && !status.needsCompressionPrompt) {
      return true;
    }
    if (status.activeUserPrompts < 2) {
      if (forceAsk && mounted) {
        final isVi = Localizations.localeOf(context).languageCode == 'vi';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isVi
                  ? 'Cần ít nhất 2 lượt nhắn để thực hiện nén ngữ cảnh.'
                  : 'At least 2 user turns are needed to compress context.',
            ),
          ),
        );
      }
      return true;
    }

    final choice = await showContextCompressionDialog(
      context,
      status: status,
    );
    if (choice == null || !mounted) return true;

    if (!choice.compress) {
      final updated = await _compressionService.declineCompression(conv);
      await _refreshConversations();
      if (mounted) {
        final isVi = Localizations.localeOf(context).languageCode == 'vi';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isVi
                  ? 'Đã bỏ qua nén — vẫn tiếp tục trò chuyện (AI có thể quên phần đầu nếu vượt giới hạn).'
                  : 'Compression skipped — continuing chat normally.',
            ),
            duration: const Duration(seconds: 3),
          ),
        );
      }
      return updated.compressionDeclined;
    }

    await _compressionService.compressConversation(
      conversation: conv,
      messages: _messages,
      keepLastPrompts: choice.keepLastPrompts,
      aiSummarizer: _aiManager != null
          ? (summaryPrompt) async {
              final buf = StringBuffer();
              await for (final chunk in _aiManager!.sendStream(
                [ChatMessage(role: ChatRole.user, content: summaryPrompt)],
              )) {
                buf.write(chunk);
              }
              return buf.toString();
            }
          : null,
    );
    await _refreshConversations();
    if (mounted) {
      final isVi = Localizations.localeOf(context).languageCode == 'vi';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isVi
                ? 'Đã nén ngữ cảnh cũ & giữ nguyên ${choice.keepLastPrompts} prompt gần nhất!'
                : 'Context compressed, keeping last ${choice.keepLastPrompts} prompt(s)!',
          ),
        ),
      );
    }
    return true;
  }

  Future<void> _compressContextInteractive() async {
    await _maybeHandleContextCompression(forceAsk: true);
  }

  void _scrollToBottom({bool force = false}) {
    if (!force && _userScrolledUp) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOut,
        );
      }
    });
  }

  // ============================================================
  // EDIT & REGENERATE MESSAGE
  // ============================================================

  void _upsertInAllMessages(ChatMessage msg) {
    final idx = _allMessages.indexWhere((m) => m.id == msg.id);
    if (idx >= 0) {
      _allMessages[idx] = msg;
    } else {
      _allMessages.add(msg);
    }
  }

  void _removeFromAllMessages(String id) {
    _allMessages.removeWhere((m) => m.id == id);
  }

  List<InlineModelOption> _buildInlineModelOptions() {
    return _models
        .where((m) => m.isUsableChatModel)
        .map(
          (m) => InlineModelOption(
            key: '${m.providerId}::${m.name}',
            label: '${ProviderRegistry.byId(m.providerId).displayName} • ${m.name}',
            modelId: m.name,
            providerId: m.providerId,
          ),
        )
        .toList(growable: false);
  }

  Future<void> _handleSelectPromptVersion(
    String groupId,
    int targetVersionIndex,
  ) async {
    if (_sending) return;
    final switched = PromptVersionEngine.switchGroupVersion(
      _allMessages,
      groupId: groupId,
      targetVersionIndex: targetVersionIndex,
    );
    setState(() {
      _allMessages
        ..clear()
        ..addAll(switched);
      _messages
        ..clear()
        ..addAll(PromptVersionEngine.resolveActiveThread(_allMessages));
      _editingIndex = null;
      _syncMessageKeys(_messages);
    });
    final convId = _currentConversationId;
    if (convId != null) {
      await _dbService.persistConversationVersions(convId, _allMessages);
    }
  }

  Future<void> _handleSubmitInlineEdit(
    int visibleIndex,
    String newText,
    InlineModelOption? selectedModel,
  ) async {
    if (_sending || visibleIndex < 0 || visibleIndex >= _messages.length) return;
    final oldMessage = _messages[visibleIndex];
    if (oldMessage.role != ChatRole.user) return;
    final convId = _currentConversationId;

    // Optional model switch chosen directly inside the inline prompt editor.
    if (selectedModel != null) {
      final pickedProviderId = selectedModel.providerId;
      final isLocalChoice = pickedProviderId == 'local';
      if (!isLocalChoice &&
          pickedProviderId != null &&
          pickedProviderId.isNotEmpty &&
          !ApiKeyPoolService.hasProviderConfigured(
            _enabledAccounts,
            pickedProviderId,
          )) {
        if (mounted) {
          final isVi = Localizations.localeOf(context).languageCode == 'vi';
          final providerName = ProviderRegistry.byId(
            pickedProviderId,
          ).displayName;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                isVi
                    ? 'Thiếu API key hợp lệ cho $providerName.'
                    : 'Missing valid API key for $providerName.',
              ),
              action: SnackBarAction(
                label: AppLocalizations.of(context).addApiKey,
                onPressed: () => _quickAddKeyForProvider(pickedProviderId),
              ),
            ),
          );
        }
        return;
      }
      setState(() {
        _aiMode = isLocalChoice ? AiMode.offline : AiMode.manual;
        if (!isLocalChoice) {
          _manualModel = selectedModel.modelId;
          _manualProviderId = pickedProviderId;
        }
        _rebuildAiManager();
      });
      await _settings.saveAiMode(
        isLocalChoice ? AiConstants.offlineMode : AiConstants.manualMode,
      );
      if (!isLocalChoice) {
        await _settings.saveManualModel(selectedModel.modelId);
        await _settings.saveManualProviderId(pickedProviderId);
      }
    }

    if (_aiManager == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppLocalizations.of(context).geminiApiKeyRequiredShort),
          ),
        );
      }
      return;
    }

    _generationCancelled = false;
    setState(() {
      _sending = true;
      _editingIndex = null;
    });

    try {
      final editedMsg = oldMessage.copyWith(content: newText);
      final decision = await _orchestrator.orchestrate(
        userInput: newText,
        availableModels: _models,
        hasImageAttachments: editedMsg.attachments.any((a) => a.isImage),
        autoRecallEnabled: _autoRecallEnabled,
      );
      if (!mounted || _generationCancelled) return;
      _lastOrchestration = decision;
      if (selectedModel == null) {
        _rebuildAiManager();
      }
      final matchedSkills = await _skillService.matchSkillsForPrompt(newText);
      final sysPrompt = await _promptService.buildSystemPrompt(
        newText,
        concise: _conciseSystemPrompt,
        skillInstructions: matchedSkills.map((s) => s.instructions).toList(),
        memoryContext: _autoRecallEnabled ? decision.recalledMemories : const [],
        compressedContextSummary: _currentConversation?.contextSummary,
      );
      if (!mounted || _generationCancelled) return;

      if (_autoBranchEnabled) {
        // Ensure _allMessages contains every visible turn before forking.
        if (_allMessages.isEmpty) {
          _allMessages.addAll(_messages);
        }
        final fork = PromptVersionEngine.forkPromptVersion(
          allMessages: _allMessages,
          targetMessageId: oldMessage.id,
          editedPrompt: editedMsg,
          autoRecall: _autoRecallEnabled,
        );
        setState(() {
          _allMessages
            ..clear()
            ..addAll(fork.allMessages);
          _messages
            ..clear()
            ..addAll(PromptVersionEngine.resolveActiveThread(_allMessages));
          _syncMessageKeys(_messages);
        });
        if (convId != null) {
          await _dbService.persistConversationVersions(convId, _allMessages);
        }

        final newPromptIdx = _messages.indexWhere(
          (m) => m.id == fork.newPromptMessageId,
        );
        if (newPromptIdx >= 0) {
          await _regenerateFrom(
            newPromptIdx,
            systemPromptOverride: sysPrompt,
            versionGroupId: fork.groupId,
            versionIndex: fork.newVersionIndex,
            branchParentVersionId: fork.newPromptMessageId,
          );
        }

        if (_autoRecallEnabled && !_generationCancelled && mounted) {
          for (final downId in fork.downstreamPromptIdsToRegenerate) {
            if (_generationCancelled || !mounted) break;
            final downIdx = _messages.indexWhere((m) => m.id == downId);
            if (downIdx < 0) continue;
            final downPrompt = _messages[downIdx];
            final downSys = await _promptService.buildSystemPrompt(
              downPrompt.content,
              concise: _conciseSystemPrompt,
            );
            await _regenerateFrom(
              downIdx,
              systemPromptOverride: downSys,
              versionGroupId: fork.groupId,
              versionIndex: fork.newVersionIndex,
              branchParentVersionId: fork.newPromptMessageId,
            );
          }
        }
        if (convId != null && _allMessages.isNotEmpty) {
          await _dbService.persistConversationVersions(convId, _allMessages);
        }
        return;
      }

      // Auto-Branch OFF: update prompt in place.
      setState(() {
        _messages[visibleIndex] = editedMsg;
        _upsertInAllMessages(editedMsg);
        if (_autoRecallEnabled) {
          for (var i = visibleIndex + 1; i < _messages.length; i++) {
            if (_messages[i].role == ChatRole.assistant) {
              _removeFromAllMessages(_messages[i].id);
              _messages.removeAt(i);
              i--;
            }
          }
        } else {
          final replyIdx = _messages.indexWhere(
            (m) =>
                m.role == ChatRole.assistant && m.parentId == oldMessage.id,
          );
          if (replyIdx >= 0) {
            _removeFromAllMessages(_messages[replyIdx].id);
            _messages.removeAt(replyIdx);
          }
        }
      });

      if (convId != null) {
        if (_autoRecallEnabled) {
          await _dbService.deleteAssistantMessagesAfter(convId, oldMessage.id);
        }
        await _dbService.updateMessage(editedMsg, conversationId: convId);
      }

      await _regenerateFrom(visibleIndex, systemPromptOverride: sysPrompt);
      if (mounted && !_generationCancelled && _autoRecallEnabled) {
        await _cascadeRegenerate(visibleIndex + 1);
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  void _handleEditMessage(int index) {
    setState(() {
      _editingIndex = index;
    });
  }

  Future<void> _pickModelAndRegenerate(int assistantIndex) async {
    if (_sending || assistantIndex <= 0 || assistantIndex >= _messages.length) {
      return;
    }
    final options = _buildInlineModelOptions();
    if (options.isEmpty) {
      await _openModelSelector();
      return;
    }
    final isVi = Localizations.localeOf(context).languageCode == 'vi';
    final picked = await showModalBottomSheet<InlineModelOption>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.only(bottom: 12),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              child: Text(
                isVi
                    ? 'Đổi model & tạo lại phản hồi'
                    : 'Switch Model & Regenerate',
                style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            for (final opt in options)
              ListTile(
                leading: const Icon(Icons.auto_awesome_outlined, size: 18),
                title: Text(opt.label),
                subtitle: Text(opt.modelId),
                onTap: () => Navigator.of(ctx).pop(opt),
              ),
            const Divider(height: 1),
            ListTile(
              leading: const Icon(Icons.tune_rounded, size: 18),
              title: Text(
                isVi ? 'Mở bộ chọn model đầy đủ...' : 'Open Full Model Hub...',
              ),
              onTap: () {
                Navigator.of(ctx).pop();
                _openModelSelector();
              },
            ),
          ],
        ),
      ),
    );
    if (picked == null || !mounted) return;
    await _handleRegenerateMessage(assistantIndex, selectedModel: picked);
  }

  Future<void> _handleRegenerateMessage(
    int assistantIndex, {
    InlineModelOption? selectedModel,
  }) async {
    if (_sending) return;
    if (assistantIndex <= 0 || assistantIndex >= _messages.length) return;
    final userIndex = assistantIndex - 1;
    if (_messages[userIndex].role != ChatRole.user) return;
    final userMsg = _messages[userIndex];

    // If a specific model was picked or Auto-Branch is active, reuse the
    // unified PromptVersionEngine path so in-chat 1/2, 2/2 versions stay consistent.
    if (selectedModel != null || _autoBranchEnabled) {
      await _handleSubmitInlineEdit(userIndex, userMsg.content, selectedModel);
      return;
    }
    if (_aiManager == null) return;

    final conversationId = _currentConversationId;
    _generationCancelled = false;
    setState(() {
      _sending = true;
      for (var i = assistantIndex; i < _messages.length; i++) {
        if (_messages[i].role == ChatRole.assistant) {
          _removeFromAllMessages(_messages[i].id);
          _messages.removeAt(i);
          i--;
        }
      }
    });

    try {
      if (conversationId != null) {
        await _dbService.deleteAssistantMessagesAfter(
          conversationId,
          userMsg.id,
        );
      }
      final decision = await _orchestrator.orchestrate(
        userInput: userMsg.content,
        availableModels: _models,
        hasImageAttachments: userMsg.attachments.any((a) => a.isImage),
        captureMemory: false,
        autoRecallEnabled: _autoRecallEnabled,
      );
      _lastOrchestration = decision;
      _rebuildAiManager();
      final matchedSkills = await _skillService.matchSkillsForPrompt(
        userMsg.content,
      );
      final sysPrompt = await _promptService.buildSystemPrompt(
        userMsg.content,
        concise: _conciseSystemPrompt,
        skillInstructions: matchedSkills.map((s) => s.instructions).toList(),
        memoryContext: _autoRecallEnabled ? decision.recalledMemories : const [],
        compressedContextSummary: _currentConversation?.contextSummary,
      );
      await _regenerateFrom(userIndex, systemPromptOverride: sysPrompt);
      if (mounted && !_generationCancelled && _autoRecallEnabled) {
        await _cascadeRegenerate(userIndex + 1);
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  // ============================================================
  // STOP GENERATION
  // ============================================================

  void _stopGeneration() {
    if (!_sending || _generationCancelled) return;

    _generationCancelled = true;
    _typingQueue.clear();
    _isTyping = false;

    final subscription = _generationSubscription;
    _generationSubscription = null;
    if (subscription != null) {
      unawaited(subscription.cancel());
    }

    final completer = _generationCompleter;
    if (completer != null && !completer.isCompleted) {
      completer.complete();
    }

    if (mounted) setState(() {});
  }

  // ============================================================
  // SEND MESSAGE
  // ============================================================

  Future<void> _send(ComposerSubmission submission) async {
    final text = submission.text.trim();
    final files = submission.files;

    if (_sending) return;
    if (text.isEmpty && files.isEmpty) return;

    if (!kIsWeb && _aiMode == AiMode.offline) {
      if (!localAi.isReady) {
        final detail = localAi.initializationError;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              detail == null
                  ? AppLocalizations.of(context).localModelLoading
                  : AppLocalizations.of(context).localModelLoadFailed(detail),
            ),
          ),
        );
        return;
      }
    } else if (_aiMode == AiMode.auto &&
        !ApiKeyPoolService.hasAutoEligibleApiKey(_enabledAccounts)) {
      final isVi = Localizations.localeOf(context).languageCode == 'vi';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isVi
                ? 'Chế độ Auto yêu cầu ít nhất 1 API Key trong Cài đặt.'
                : 'Auto mode requires at least 1 API Key in Settings.',
          ),
          action: SnackBarAction(
            label: AppLocalizations.of(context).addApiKey,
            onPressed: () => _quickAddKeyForProvider(null),
          ),
        ),
      );
      return;
    } else if (_aiMode == AiMode.manual &&
        _manualProviderId != null &&
        _manualProviderId!.isNotEmpty &&
        !ApiKeyPoolService.hasProviderConfigured(
          _enabledAccounts,
          _manualProviderId!,
        )) {
      final isVi = Localizations.localeOf(context).languageCode == 'vi';
      final providerName = ProviderRegistry.byId(_manualProviderId!).displayName;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isVi
                ? 'Bạn đã chọn $providerName nên bắt buộc nhập API Key của $providerName.'
                : '$providerName is selected — please add an API Key for $providerName first.',
          ),
          action: SnackBarAction(
            label: AppLocalizations.of(context).addApiKey,
            onPressed: () => _quickAddKeyForProvider(_manualProviderId),
          ),
        ),
      );
      return;
    } else if (_aiManager == null || !_hasConfiguredCredentials) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context).geminiApiKeyRequiredShort),
        ),
      );
      return;
    }

    if (!await _maybeHandleContextCompression(pendingChars: text.length)) {
      return;
    }
    if (!mounted) return;

    _generationCancelled = false;
    _userScrolledUp = false;
    _draftsByConversation.remove(_activeDraftKey);

    final isEditingTurn = _editingIndex != null;
    ChatMessage? optimisticUserMsg;
    ChatMessage? optimisticAssistantMsg;
    int? optimisticAssistantIndex;

    if (!isEditingTurn) {
      final parentId = _messages.isNotEmpty ? _messages.last.id : null;
      optimisticUserMsg = ChatMessage(
        role: ChatRole.user,
        content: text,
        parentId: parentId,
      );
      optimisticAssistantMsg = ChatMessage(
        role: ChatRole.assistant,
        content: '',
        parentId: optimisticUserMsg.id,
      );
      setState(() {
        _sending = true;
        _showScrollToBottom = false;
        _messages.add(optimisticUserMsg!);
        _messages.add(optimisticAssistantMsg!);
        _upsertInAllMessages(optimisticUserMsg);
        _upsertInAllMessages(optimisticAssistantMsg);
        optimisticAssistantIndex = _messages.length - 1;
        _syncMessageKeys([optimisticUserMsg, optimisticAssistantMsg]);
      });
      _scrollToBottom(force: true);
    } else {
      setState(() {
        _sending = true;
        _showScrollToBottom = false;
      });
    }

    var processedFiles = <ProcessedAttachment>[];
    var attachmentsPersisted = false;
    String? conversationId;

    try {
      processedFiles = await _attachmentService.processFiles(
        files,
        retainBinaryData: false,
      );

      if (!mounted || _generationCancelled) {
        if (optimisticAssistantMsg != null && optimisticUserMsg != null) {
          setState(() {
            _messages.removeWhere(
              (m) =>
                  m.id == optimisticAssistantMsg!.id ||
                  m.id == optimisticUserMsg!.id,
            );
          });
        }
        return;
      }

      final newAttachments = processedFiles
          .map((item) => item.attachment)
          .toList();

      final titleSeed = text.isNotEmpty
          ? text
          : (files.isNotEmpty
                ? files.first.name
                : AppLocalizations.of(context).newConversation);
      conversationId = await _ensureCurrentConversation(titleSeed);
      if (!mounted || _generationCancelled) return;

      final decision = await _orchestrator.orchestrate(
        userInput: text,
        availableModels: _models,
        hasImageAttachments: newAttachments.any((a) => a.isImage),
        autoRecallEnabled: _autoRecallEnabled,
      );
      if (!mounted || _generationCancelled) return;
      _lastOrchestration = decision;
      _rebuildAiManager();

      final matchedSkills = await _skillService.matchSkillsForPrompt(text);
      final systemPromptToSend = await _promptService.buildSystemPrompt(
        text,
        concise: _conciseSystemPrompt,
        skillInstructions: matchedSkills.map((s) => s.instructions).toList(),
        memoryContext: _autoRecallEnabled ? decision.recalledMemories : const [],
        compressedContextSummary: _currentConversation?.contextSummary,
      );

      if (!mounted || _generationCancelled) return;

      if (isEditingTurn && _editingIndex != null) {
        final startIndex = _editingIndex!;
        final oldMessage = _messages[startIndex];
        final mergedAttachments = [
          ...oldMessage.attachments,
          ...newAttachments,
        ];
        final editedMessage = oldMessage.copyWith(
          content: text,
          attachments: mergedAttachments,
        );

        if (_autoBranchEnabled) {
          if (_allMessages.isEmpty) {
            _allMessages.addAll(_messages);
          }
          final fork = PromptVersionEngine.forkPromptVersion(
            allMessages: _allMessages,
            targetMessageId: oldMessage.id,
            editedPrompt: editedMessage,
            autoRecall: _autoRecallEnabled,
          );
          setState(() {
            _allMessages
              ..clear()
              ..addAll(fork.allMessages);
            _messages
              ..clear()
              ..addAll(PromptVersionEngine.resolveActiveThread(_allMessages));
            _editingIndex = null;
            _syncMessageKeys(_messages);
          });
          attachmentsPersisted = true;
          await _dbService.persistConversationVersions(
            conversationId,
            _allMessages,
          );
          final newPromptIdx = _messages.indexWhere(
            (m) => m.id == fork.newPromptMessageId,
          );
          if (!mounted || _generationCancelled || newPromptIdx < 0) return;
          await _regenerateFrom(
            newPromptIdx,
            systemPromptOverride: systemPromptToSend,
            versionGroupId: fork.groupId,
            versionIndex: fork.newVersionIndex,
            branchParentVersionId: fork.newPromptMessageId,
          );
          if (_autoRecallEnabled && !_generationCancelled && mounted) {
            for (final downId in fork.downstreamPromptIdsToRegenerate) {
              if (_generationCancelled || !mounted) break;
              final downIdx = _messages.indexWhere((m) => m.id == downId);
              if (downIdx < 0) continue;
              final downSys = await _promptService.buildSystemPrompt(
                _messages[downIdx].content,
                concise: _conciseSystemPrompt,
              );
              await _regenerateFrom(
                downIdx,
                systemPromptOverride: downSys,
                versionGroupId: fork.groupId,
                versionIndex: fork.newVersionIndex,
                branchParentVersionId: fork.newPromptMessageId,
              );
            }
          }
          await _dbService.persistConversationVersions(
            conversationId,
            _allMessages,
          );
          return;
        }

        setState(() {
          _messages[startIndex] = editedMessage;
          _upsertInAllMessages(editedMessage);
          if (_autoRecallEnabled) {
            for (int i = startIndex + 1; i < _messages.length; i++) {
              if (_messages[i].role == ChatRole.assistant) {
                _removeFromAllMessages(_messages[i].id);
                _messages.removeAt(i);
                i--;
              }
            }
          } else {
            final replyIdx = _messages.indexWhere(
              (m) =>
                  m.role == ChatRole.assistant && m.parentId == oldMessage.id,
            );
            if (replyIdx >= 0) {
              _removeFromAllMessages(_messages[replyIdx].id);
              _messages.removeAt(replyIdx);
            }
          }
          _editingIndex = null;
        });
        attachmentsPersisted = true;

        if (_autoRecallEnabled) {
          await _dbService.deleteAssistantMessagesAfter(
            conversationId,
            oldMessage.id,
          );
        }
        await _dbService.updateMessage(
          editedMessage,
          conversationId: conversationId,
        );

        if (!mounted || _generationCancelled) return;

        await _regenerateFrom(
          startIndex,
          systemPromptOverride: systemPromptToSend,
        );

        if (mounted && !_generationCancelled && _autoRecallEnabled) {
          await _cascadeRegenerate(startIndex + 1);
        }
        return;
      }

      // Update optimistic user bubble with processed attachments before saving.
      final finalUserMsg = newAttachments.isNotEmpty
          ? optimisticUserMsg!.copyWith(attachments: newAttachments)
          : optimisticUserMsg!;
      final userIdx = _messages.indexWhere((m) => m.id == finalUserMsg.id);
      if (userIdx >= 0 && newAttachments.isNotEmpty) {
        setState(() {
          _messages[userIdx] = finalUserMsg;
          _upsertInAllMessages(finalUserMsg);
        });
      } else {
        _upsertInAllMessages(finalUserMsg);
      }
      attachmentsPersisted = true;

      await _dbService.saveMessage(
        finalUserMsg,
        conversationId: conversationId,
      );
      if (!mounted || _generationCancelled) return;

      final resolvedUserIdx = _messages.indexWhere(
        (m) => m.id == finalUserMsg.id,
      );
      final resolvedAssistantIdx = _messages.indexWhere(
        (m) => m.id == optimisticAssistantMsg!.id,
      );
      await _regenerateFrom(
        resolvedUserIdx >= 0 ? resolvedUserIdx : _messages.length - 2,
        systemPromptOverride: systemPromptToSend,
        existingAssistantIndex: resolvedAssistantIdx >= 0
            ? resolvedAssistantIdx
            : optimisticAssistantIndex,
      );
    } catch (error, stackTrace) {
      debugPrint('[Chat] Send error: $error');
      debugPrintStack(stackTrace: stackTrace);

      if (mounted && optimisticAssistantMsg != null) {
        final idx = _messages.indexWhere(
          (m) => m.id == optimisticAssistantMsg!.id,
        );
        if (idx >= 0 && _messages[idx].content.isEmpty) {
          final errPayload = AiErrorClassifier.toFriendlyPayload(
            error,
            providerId: _manualProviderId,
            modelId: _manualModel,
          );
          final errMsg = _messages[idx].copyWith(content: errPayload.encode());
          setState(() {
            _messages[idx] = errMsg;
            _upsertInAllMessages(errMsg);
          });
          if (conversationId != null) {
            await _dbService.saveMessage(
              errMsg,
              conversationId: conversationId,
            );
          }
        }
      } else if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppLocalizations.of(context).sendMessageFailed(error.toString()),
            ),
            duration: const Duration(seconds: 5),
          ),
        );
      }
    } finally {
      if (!attachmentsPersisted && processedFiles.isNotEmpty) {
        await _attachmentService.deleteProcessedFiles(processedFiles);
      }
      if (mounted) {
        setState(() => _sending = false);
      }
    }
  }

  // ============================================================
  // ATL
  // ============================================================

  Future<void> _loadAtlTags() async {
    final tags = await _promptService.listAvailableTags();
    if (mounted) setState(() => _atlTags = tags);
  }

  Future<void> _autoCheckAtl() async {
    final autoUpdate = await _settings.getAtlAutoUpdateEnabled();
    if (!autoUpdate) return;
    final hasUpdate = await _atlService.checkAndDownload();
    if (hasUpdate && mounted) {
      await _loadAtlTags();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context).atlUpdated),
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  // ============================================================
  // REGENERATE
  // ============================================================

  Future<void> _regenerateFrom(
    int userIndex, {
    String? systemPromptOverride,
    int? existingAssistantIndex,
    String? versionGroupId,
    int? versionIndex,
    String? branchParentVersionId,
  }) async {
    if (_generationCancelled || !mounted) return;

    final conversationId = _currentConversationId;
    final userMsg = _messages[userIndex];
    final int assistantIndex;
    final ChatMessage assistantMsg;

    if (existingAssistantIndex != null &&
        existingAssistantIndex >= 0 &&
        existingAssistantIndex < _messages.length) {
      assistantIndex = existingAssistantIndex;
      assistantMsg = _messages[assistantIndex];
    } else {
      assistantIndex = userIndex + 1;
      assistantMsg = ChatMessage(
        role: ChatRole.assistant,
        content: '',
        parentId: userMsg.id,
        versionGroupId: versionGroupId ?? userMsg.versionGroupId,
        versionIndex: versionIndex ?? userMsg.versionIndex,
        isActiveVersion: true,
        branchParentVersionId:
            branchParentVersionId ??
            (userMsg.versionGroupId != null ? userMsg.id : null),
      );
      setState(() {
        _messages.insert(assistantIndex, assistantMsg);
        _upsertInAllMessages(assistantMsg);
        _syncMessageKeys([assistantMsg]);
      });
      _scrollToBottom();
    }

    if (conversationId != null) {
      await _dbService.saveMessage(
        assistantMsg,
        conversationId: conversationId,
      );
      if (assistantIndex < _messages.length - 1) {
        await _dbService.syncConversationMessageOrder(
          conversationId,
          _messages,
        );
      }
    }
    if (_generationCancelled || !mounted) {
      await _discardEmptyAssistantMessage(
        assistantIndex,
        assistantMsg.id,
        conversationId,
      );
      return;
    }

    _typingQueue.clear();
    _isTyping = false;

    final completerHolder = <Completer<void>>[];
    Object? streamError;
    StackTrace? streamStackTrace;
    var notifiedFallback = false;

    try {
      final rawHistory = _messages
          .sublist(0, assistantIndex)
          .where(
            (m) =>
                (m.content.isNotEmpty || m.attachments.isNotEmpty) &&
                !AiErrorPayload.isErrorContent(m.content),
          )
          .toList();
      final workingHistory = List<ChatMessage>.from(
        ContextCompressionService.activeMessagesForPayload(
          messages: rawHistory,
          conversation: _currentConversation,
        ),
      );

      final isOnlineMode = _aiMode != AiMode.offline;
      final allSkills = await _skillService.loadSkills();
      final catalogSummary = SkillService.buildCatalogSummary(allSkills);
      final allowWebTools = isOnlineMode && _generationConfig.webSearchMode;
      final allowSkillTools =
          isOnlineMode &&
          allSkills.any((s) => s.enabled && s.slug == 'find-skills');
      final toolLoopEnabled = allowWebTools || allowSkillTools;
      final toolInstruction = toolLoopEnabled
          ? AgentToolService.buildToolPromptInstruction(
              allowWebTools: allowWebTools,
              allowSkillTools: allowSkillTools,
            )
          : '';
      final effectiveSystemPrompt = [
        if (systemPromptOverride != null &&
            systemPromptOverride.trim().isNotEmpty)
          systemPromptOverride.trim(),
        if (catalogSummary.isNotEmpty)
          'DANH MỤC SKILLS ĐANG BẬT (PROGRESSIVE DISCLOSURE):\n$catalogSummary',
        if (toolInstruction.isNotEmpty) toolInstruction,
      ].join('\n\n');

      final maxRounds = toolLoopEnabled
          ? AgentToolService.maxToolRounds + 1
          : 1;

      for (var round = 0; round < maxRounds; round++) {
        if (_generationCancelled || !mounted) break;

        _typingQueue.clear();
        _isTyping = false;
        streamError = null;
        streamStackTrace = null;

        final completer = Completer<void>();
        completerHolder
          ..clear()
          ..add(completer);
        _generationCompleter = completer;

        final stream = _aiManager!.sendStream(
          workingHistory,
          systemPrompt: effectiveSystemPrompt.isEmpty
              ? null
              : effectiveSystemPrompt,
          generationConfig: _generationConfig,
        );

        _generationSubscription = stream.listen(
          (chunk) {
            if (_generationCancelled || !mounted) return;
            final route = _aiManager?.activeRoute.value;
            if (!notifiedFallback && route != null && route.didFallback) {
              notifiedFallback = true;
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    AppLocalizations.of(context).switchedRouteNotice(
                      '${route.keyLabel} • ${route.modelId}',
                    ),
                  ),
                  duration: const Duration(seconds: 2),
                ),
              );
            }
            _typingQueue.append(chunk);
            if (!_isTyping) {
              unawaited(_typeOutText(assistantIndex));
            }
          },
          onError: (Object error, StackTrace stackTrace) {
            streamError = error;
            streamStackTrace = stackTrace;
            if (!completer.isCompleted) completer.complete();
          },
          onDone: () {
            if (!completer.isCompleted) completer.complete();
          },
          cancelOnError: false,
        );

        await completer.future;
        _generationSubscription = null;

        while (_isTyping && !_generationCancelled && mounted) {
          await Future.delayed(const Duration(milliseconds: 24));
        }

        if (_generationCancelled &&
            assistantIndex < _messages.length &&
            _messages[assistantIndex].id == assistantMsg.id &&
            _messages[assistantIndex].content.isEmpty) {
          await _discardEmptyAssistantMessage(
            assistantIndex,
            assistantMsg.id,
            conversationId,
          );
          return;
        }

        if (streamError != null && !_generationCancelled) {
          Error.throwWithStackTrace(streamError!, streamStackTrace!);
        }

        if (!toolLoopEnabled ||
            round >= AgentToolService.maxToolRounds ||
            _generationCancelled ||
            !mounted ||
            assistantIndex >= _messages.length) {
          break;
        }

        final rawRoundContent = _messages[assistantIndex].content;
        final toolCall = AgentToolService.extractToolCall(rawRoundContent);
        if (toolCall == null) {
          break;
        }

        // Strip raw protocol marker before running tool and wait for result.
        final visiblePrefix = AgentToolService.stripToolCallBlocks(
          rawRoundContent,
        );
        setState(() {
          _messages[assistantIndex] = _messages[assistantIndex].copyWith(
            content: visiblePrefix,
          );
        });

        final isVi = Localizations.localeOf(context).languageCode == 'vi';
        final toolResult = await _agentToolService.executeToolCall(
          toolCall,
          isVi: isVi,
          onStatus: (statusText) {
            if (!mounted) return;
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(statusText),
                duration: const Duration(seconds: 2),
              ),
            );
          },
          onConfirmInstall: (pending) async {
            if (!mounted) return false;
            return showSkillInstallConfirmDialog(context, pending: pending);
          },
        );

        if (_generationCancelled || !mounted) break;

        workingHistory.add(
          ChatMessage(role: ChatRole.assistant, content: rawRoundContent),
        );
        workingHistory.add(
          ChatMessage(
            role: ChatRole.user,
            content:
                'TOOL RESULT (${toolCall.tool}):\n$toolResult\n\nUse this real result to answer the user clearly. Do not repeat the tool marker unless another distinct tool call is strictly required.',
          ),
        );

        // Reset visible bubble to waiting spinner while synthesizing next round.
        setState(() {
          _messages[assistantIndex] = _messages[assistantIndex].copyWith(
            content: '',
          );
        });
      }

      if (mounted && assistantIndex < _messages.length) {
        final route = _aiManager?.activeRoute.value;
        if (route != null) {
          final label = _enabledAccounts.length > 1 && route.providerId != 'local'
              ? '${route.shortLabel} (${route.keyLabel})'
              : route.shortLabel;
          setState(() {
            _messages[assistantIndex] = _messages[assistantIndex].copyWith(
              modelLabel: label,
            );
            _upsertInAllMessages(_messages[assistantIndex]);
          });
        }
        if (conversationId != null) {
          await _dbService.updateMessage(
            _messages[assistantIndex],
            conversationId: conversationId,
          );
          if (assistantIndex < _messages.length - 1) {
            await _dbService.syncConversationMessageOrder(
              conversationId,
              _messages,
            );
          }
        }
      }
    } catch (error, stackTrace) {
      debugPrint(
        '[Chat] Generation error: ${AiErrorClassifier.redactSecrets(error.toString())}',
      );
      debugPrintStack(stackTrace: stackTrace);

      if (!_generationCancelled &&
          mounted &&
          assistantIndex < _messages.length) {
        final route = _aiManager?.activeRoute.value;
        final errorPayload = AiErrorClassifier.toFriendlyPayload(
          error,
          providerId: route?.providerId ?? _manualProviderId,
          modelId: route?.modelId ?? _manualModel,
        );
        final errorMsg = _messages[assistantIndex].copyWith(
          content: errorPayload.encode(),
          modelLabel: route?.shortLabel,
        );
        setState(() => _messages[assistantIndex] = errorMsg);
        _upsertInAllMessages(errorMsg);

        if (conversationId != null) {
          await _dbService.updateMessage(
            errorMsg,
            conversationId: conversationId,
          );
        }
      }
    } finally {
      if (completerHolder.isNotEmpty &&
          identical(_generationCompleter, completerHolder.first)) {
        _generationCompleter = null;
      }
      _generationSubscription = null;
    }
  }

  Future<void> _discardEmptyAssistantMessage(
    int assistantIndex,
    String messageId,
    String? conversationId,
  ) async {
    if (assistantIndex < _messages.length &&
        _messages[assistantIndex].id == messageId &&
        _messages[assistantIndex].content.isEmpty) {
      if (mounted) {
        _removeFromAllMessages(messageId);
        setState(() => _messages.removeAt(assistantIndex));
      }
      if (conversationId != null) {
        await _dbService.deleteMessageById(
          messageId,
          conversationId: conversationId,
        );
      }
    }
  }

  // ============================================================
  // CASCADE REGENERATE
  // ============================================================

  Future<void> _cascadeRegenerate(int startIndex) async {
    int i = startIndex;

    while (i < _messages.length && !_generationCancelled && mounted) {
      if (_messages[i].role == ChatRole.user) {
        if (i + 1 >= _messages.length ||
            _messages[i + 1].role == ChatRole.user) {
          final sysPrompt = await _promptService.buildSystemPrompt(
            _messages[i].content,
            concise: _conciseSystemPrompt,
          );

          await _regenerateFrom(i, systemPromptOverride: sysPrompt);
          if (_generationCancelled || !mounted) return;

          i += 2;
          continue;
        }
      }

      i++;
    }
  }

  // ============================================================
  // CLEAR HISTORY
  // ============================================================

  Future<void> _clearHistory() async {
    final id = _currentConversationId;
    if (id == null) {
      _startNewChat();
      return;
    }

    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(AppLocalizations.of(context).deleteConversationTitle),
        content: Text(AppLocalizations.of(context).deleteConversationPermanent),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(AppLocalizations.of(context).cancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(AppLocalizations.of(context).delete),
          ),
        ],
      ),
    );
    if (confirm != true) return;
    await _dbService.deleteConversation(id);
    if (!mounted) return;
    _startNewChat();
    await _refreshConversations();
  }

  // ============================================================
  // TYPE OUT RESPONSE (FRAME-THROTTLED)
  // ============================================================

  Future<void> _typeOutText(int index) async {
    if (_isTyping) return;
    _isTyping = true;

    while (_typingQueue.isNotEmpty && !_generationCancelled && mounted) {
      final slice = _typingQueue.popNextSlice();
      if (slice.isNotEmpty && mounted && index < _messages.length) {
        final route = _aiManager?.activeRoute.value;
        setState(() {
          _messages[index] = _messages[index].copyWith(
            content: _messages[index].content + slice,
            modelLabel: route?.shortLabel,
          );
          _upsertInAllMessages(_messages[index]);
        });
        _scrollToBottom();
      }

      await Future.delayed(TypingSmoother.tickInterval);
    }

    _isTyping = false;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _expiryCheckTimer?.cancel();
    _expiryCheckTimer = null;
    HardwareKeyboard.instance.removeHandler(_handleGlobalHardwareKey);
    AppSettingsEvents.revision.removeListener(_onExternalSettingsChanged);
    KeyboardShortcutsService.revision.removeListener(_loadShortcuts);
    CommandPaletteController.instance.unregisterChatDelegate(_paletteDelegate);
    _scrollController.removeListener(_onScrollChanged);
    unawaited(_generationSubscription?.cancel());
    _generationSubscription = null;
    final completer = _generationCompleter;
    if (completer != null && !completer.isCompleted) completer.complete();
    _scrollController.dispose();
    _atlService.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final screenWidth = MediaQuery.sizeOf(context).width;
    final isWideSidebarLayout = screenWidth >= 850;
    final isCompactPhone = screenWidth < AppBreakpoints.compactMax;

    final isWaitingFirstChunk =
        _sending &&
        _messages.isNotEmpty &&
        _messages.last.role == ChatRole.assistant &&
        _messages.last.content.isEmpty;

    final routeBadge = _activeRouteBadgeLabel(l10n);

    final activeConv = _currentConversation;
    final contextStatus = _messages.isEmpty
        ? null
        : _compressionService.evaluateLoad(
            messages: _messages,
            conversation: activeConv,
            modelContextWindow: _activeModelContextWindow(),
          );
    final hasInChatVersions =
        PromptVersionEngine.hasMultipleVersions(_allMessages);
    final showTopStrip =
        hasInChatVersions ||
        _relatedBranches.length > 1 ||
        activeConv?.hasCompressedContext == true ||
        (contextStatus != null &&
            (contextStatus.ratio >= 0.6 ||
                contextStatus.hasCompressedContext ||
                contextStatus.isDeclined));
    final isVi = Localizations.localeOf(context).languageCode == 'vi';
    final isLobby = _currentConversationId == null && _messages.isEmpty;
    final isTempLobby = _pendingTemporaryChat && activeConv == null && _messages.isEmpty;
    final isTempModeActive =
        _pendingTemporaryChat || (activeConv?.isTemporary == true);
    final showTopBarTempToggle = !isCompactPhone || isLobby;
    const tempAmber = AnimatedHourglassIcon.defaultActiveAmber;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final chatBody = Column(
      children: [
        if (!isTempLobby)
          TemporaryChatBanner(
            conversation: activeConv,
            isPending: _pendingTemporaryChat && activeConv == null,
            now: _tempClockNow,
            onExtendOneDay: _extendCurrentTemporaryChat,
            onConvertPermanent: _convertCurrentTemporaryToPermanent,
          ),
        if (showTopStrip)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceContainerLow,
              border: Border(
                bottom: BorderSide(
                  color: Theme.of(context).dividerColor.withValues(alpha: 0.4),
                ),
              ),
            ),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  if (hasInChatVersions || _relatedBranches.length > 1)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ActionChip(
                        key: const ValueKey('ab-compare-btn'),
                        visualDensity: VisualDensity.compact,
                        avatar: Icon(
                          Icons.compare_arrows_rounded,
                          size: 14,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                        label: const Text(
                          'A/B',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        onPressed: _sending
                            ? null
                            : () {
                                if (hasInChatVersions) {
                                  showDialog<void>(
                                    context: context,
                                    builder: (_) => AbComparisonDialog(
                                      allMessages: _allMessages,
                                      onActivateVersion:
                                          _handleSelectPromptVersion,
                                    ),
                                  );
                                } else {
                                  _showAbComparisonDialog();
                                }
                              },
                      ),
                    ),
                  if (activeConv?.hasCompressedContext == true)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ActionChip(
                        key: const ValueKey('compressed-context-chip'),
                        visualDensity: VisualDensity.compact,
                        avatar: Icon(
                          Icons.summarize_outlined,
                          size: 14,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                        label: Text(
                          isVi ? 'Ngữ cảnh nén' : 'Compressed Context',
                          style: const TextStyle(fontSize: 11),
                        ),
                        onPressed: () =>
                            _showCompressedContextDialog(activeConv!),
                      ),
                    ),
                  if (contextStatus != null &&
                      (contextStatus.ratio >= 0.6 ||
                          contextStatus.hasCompressedContext ||
                          contextStatus.isDeclined))
                    ActionChip(
                      visualDensity: VisualDensity.compact,
                      avatar: Icon(
                        Icons.compress_rounded,
                        size: 14,
                        color: contextStatus.ratio >= 0.78
                            ? Theme.of(context).colorScheme.error
                            : Theme.of(context).colorScheme.primary,
                      ),
                      label: Text(
                        contextStatus.isDeclined
                            ? (isVi
                                  ? 'Ngữ cảnh ${contextStatus.percent}% (Chưa nén)'
                                  : 'Context ${contextStatus.percent}% (Uncompressed)')
                            : (isVi
                                  ? 'Ngữ cảnh ${contextStatus.percent}%'
                                  : 'Context ${contextStatus.percent}%'),
                        style: const TextStyle(fontSize: 11),
                      ),
                      onPressed: _sending ? null : _compressContextInteractive,
                    ),
                ],
              ),
            ),
          ),
        Expanded(
          child: ChatMessageList(
            messages: _messages,
            allMessages: _allMessages,
            scrollController: _scrollController,
            isWaitingFirstChunk: isWaitingFirstChunk,
            isSending: _sending,
            isEditing: _editingIndex != null,
            editingIndex: _editingIndex,
            inlineModelOptions: _buildInlineModelOptions(),
            initialInlineModelKey: _manualProviderId != null && _manualModel != null
                ? '$_manualProviderId::$_manualModel'
                : null,
            onSubmitInlineEdit: _handleSubmitInlineEdit,
            onCancelInlineEdit: () => setState(() {
              _editingIndex = null;
            }),
            onSelectVersion: _handleSelectPromptVersion,
            isDevMode: _workMode == WorkMode.dev,
            hasConfiguredApiKey: _hasConfiguredCredentials,
            isLocalReady: !kIsWeb && localAi.isReady,
            isTemporaryChat: isTempLobby,
            showScrollToBottom: _showScrollToBottom,
            compressedUpToMessageId: activeConv?.compressedUpToMessageId,
            onScrollToBottom: () {
              setState(() {
                _userScrolledUp = false;
                _showScrollToBottom = false;
              });
              _scrollToBottom(force: true);
            },
            onEditMessage: _handleEditMessage,
            onRegenerateMessage: _handleRegenerateMessage,
            onChangeModel: _openModelSelector,
            onChangeModelForMessage: _pickModelAndRegenerate,
            onBranchMessage: _handleBranchMessage,
            onRecallMessage: _handleRecallMessage,
            onDownloadAttachment: _downloadAttachment,
            onOpenSettings: _openSettings,
            onSwitchToLocal: _switchToLocalAi,
            onSuggestedPrompt: (prompt) {
              _composerKey.currentState?.setText(prompt);
            },
            messageKeys: _messageKeys,
          ),
        ),
        Builder(
          builder: (context) {
            final shouldHideComposer =
                _composerHiddenByScroll &&
                !_composerHasFocus &&
                !_sending &&
                MediaQuery.viewInsetsOf(context).bottom == 0;
            final composerWidget = Composer(
              key: _composerKey,
              onSend: _send,
              onStop: _stopGeneration,
              isGenerating: _sending,
              enabled: true,
              activeRouteLabel: routeBadge,
              onTapRoutePill: _sending ? null : _openModelSelector,
              availableAtlTags: _atlTags,
              promptShortcuts: _promptShortcuts,
              isDevMode: _workMode == WorkMode.dev,
              isTemporaryChat: isTempModeActive,
              generationConfig: _generationConfig,
              onOpenAiControls: _openAiControls,
              onTextChanged: _saveDraft,
              onFocusChanged: (focused) {
                if (_composerHasFocus == focused) return;
                setState(() {
                  _composerHasFocus = focused;
                  if (focused) _composerHiddenByScroll = false;
                });
              },
            );

            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (shouldHideComposer)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: ActionChip(
                      key: const ValueKey('composer-restore-pill'),
                      avatar: const Icon(
                        Icons.keyboard_arrow_up_rounded,
                        size: 16,
                      ),
                      label: Text(
                        isVi ? 'Hiện thanh nhập' : 'Show Input',
                        style: const TextStyle(fontSize: 12),
                      ),
                      onPressed: () =>
                          setState(() => _composerHiddenByScroll = false),
                    ),
                  ),
                ClipRect(
                  child: AnimatedAlign(
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOutCubic,
                    alignment: Alignment.topCenter,
                    heightFactor: shouldHideComposer ? 0.0 : 1.0,
                    child: AnimatedSlide(
                      duration: const Duration(milliseconds: 220),
                      curve: Curves.easeOutCubic,
                      offset: shouldHideComposer
                          ? const Offset(0, 1)
                          : Offset.zero,
                      child: AnimatedOpacity(
                        duration: const Duration(milliseconds: 180),
                        opacity: shouldHideComposer ? 0.0 : 1.0,
                        child: IgnorePointer(
                          ignoring: shouldHideComposer,
                          child: composerWidget,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ],
    );

    final currentConversation = _conversations.where(
      (c) => c.id == _currentConversationId,
    );
    final currentTitle = currentConversation.isEmpty
        ? AppConstants.appName
        : currentConversation.first.title;

    final chatAppBar = AppBar(
      leading: isWideSidebarLayout
          ? (!_desktopSidebarVisible
                ? IconButton(
                    tooltip: l10n.chatList,
                    icon: const Icon(Icons.view_sidebar_outlined),
                    onPressed: _toggleSidebar,
                  )
                : null)
          : Builder(
              builder: (context) => IconButton(
                tooltip: l10n.chatList,
                icon: Icon(
                  _mobileDrawerOpen
                      ? Icons.menu_open_rounded
                      : Icons.menu_rounded,
                ),
                onPressed: _toggleSidebar,
              ),
            ),
      title: Row(
        children: [
          if (!isWideSidebarLayout || _currentConversationId != null)
            Flexible(
              child: Padding(
                padding: const EdgeInsets.only(right: 10),
                child: Text(
                  currentTitle,
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          if (!isCompactPhone)
            Material(
              color: Theme.of(context)
                  .colorScheme
                  .surfaceContainerHighest
                  .withValues(alpha: 0.6),
              borderRadius: BorderRadius.circular(18),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: _sending ? null : _openModelSelector,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        switch (_aiMode) {
                          AiMode.auto => Icons.auto_awesome_rounded,
                          AiMode.manual => Icons.tune_rounded,
                          AiMode.offline => Icons.memory_rounded,
                        },
                        size: 16,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                      const SizedBox(width: 6),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 220),
                        child: Text(
                          routeBadge,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.labelLarge
                              ?.copyWith(fontWeight: FontWeight.w600),
                        ),
                      ),
                      const SizedBox(width: 4),
                      Icon(
                        Icons.keyboard_arrow_down_rounded,
                        size: 16,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
      titleSpacing: isWideSidebarLayout && _desktopSidebarVisible ? 16 : 6,
      elevation: 0,
      scrolledUnderElevation: 0,
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(side: BorderSide.none),
      actions: [
        if (!isCompactPhone && _messages.isNotEmpty)
          IconButton(
            tooltip: l10n.messageSearch,
            icon: const Icon(Icons.search_rounded),
            onPressed: _showMessageSearch,
          ),
        if (showTopBarTempToggle)
          Padding(
            padding: const EdgeInsets.only(right: 4),
            child: Tooltip(
              message: isTempModeActive
                  ? (isVi ? 'Tắt trò chuyện tạm thời' : 'Exit Temporary Chat')
                  : (isVi ? 'Trò chuyện tạm thời' : 'Temporary Chat'),
              child: Material(
                color: isTempModeActive
                    ? tempAmber.withValues(alpha: isDark ? 0.22 : 0.14)
                    : Colors.transparent,
                shape: StadiumBorder(
                  side: BorderSide(
                    color: isTempModeActive
                        ? tempAmber.withValues(alpha: 0.72)
                        : Colors.transparent,
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  key: const ValueKey('topbar-temp-chat-btn'),
                  onTap: _sending
                      ? null
                      : () => _startNewChat(temporary: !isTempModeActive),
                  child: Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: (!isCompactPhone && isTempModeActive)
                          ? 10
                          : 8,
                      vertical: 7,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        AnimatedHourglassIcon(
                          active: isTempModeActive,
                          size: 19,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                          activeColor: tempAmber,
                        ),
                        if (!isCompactPhone && isTempModeActive) ...[
                          const SizedBox(width: 6),
                          Text(
                            isVi ? 'Tạm thời' : 'Temp',
                            style: Theme.of(context).textTheme.labelMedium
                                ?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: isDark
                                      ? const Color(0xFFFBBF24)
                                      : const Color(0xFF92400E),
                                ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        IconButton(
          tooltip: l10n.createNewConversation,
          icon: Icon(
            Icons.edit_square,
            size: 20,
            color: Theme.of(context).colorScheme.primary,
          ),
          onPressed: _sending ? null : _startNewChat,
        ),
        PopupMenuButton<String>(
          key: const ValueKey('chat-more-menu'),
          tooltip: l10n.options,
          icon: const Icon(Icons.more_horiz_rounded),
          onSelected: (action) {
            switch (action) {
              case 'mode_auto':
                setState(() {
                  _aiMode = AiMode.auto;
                  _rebuildAiManager();
                });
                unawaited(_settings.saveAiMode(AiConstants.autoMode));
              case 'mode_manual':
                _openModelSelector();
              case 'mode_local':
                _switchToLocalAi();
              case 'paid_toggle':
                setState(() {
                  _preferPaidSlot = !_preferPaidSlot;
                  _rebuildAiManager();
                });
              case 'search':
                if (_messages.isNotEmpty) _showMessageSearch();
              case 'branch':
                _branchFromLastPrompt();
              case 'compress':
                if (_messages.length >= 2 && !_sending) {
                  _compressContextInteractive();
                }
              case 'export':
                _exportCurrentConversationJson();
              case 'import':
                _importConversationsJson();
              case 'bubble_toggle':
                final next = !FloatingBubbleController.instance.enabled;
                FloatingBubbleController.instance.configure(enabled: next);
                unawaited(_settings.saveBubbleEnabled(next));
              case 'skills':
                _openScreen(const SkillsHubScreen());
            }
          },
          itemBuilder: (_) => [
            PopupMenuItem(
              value: 'mode_auto',
              enabled: !_sending,
              child: ListTile(
                dense: true,
                leading: const Icon(Icons.auto_awesome_rounded),
                title: Text(isVi ? 'Chế độ Auto' : 'Auto Mode'),
                trailing: _aiMode == AiMode.auto
                    ? const Icon(Icons.check_rounded, size: 18)
                    : null,
              ),
            ),
            PopupMenuItem(
              value: 'mode_manual',
              enabled: !_sending,
              child: ListTile(
                dense: true,
                leading: const Icon(Icons.tune_rounded),
                title: Text(isVi ? 'Chế độ thủ công' : 'Manual Mode'),
                trailing: _aiMode == AiMode.manual
                    ? const Icon(Icons.check_rounded, size: 18)
                    : null,
              ),
            ),
            if (!kIsWeb)
              PopupMenuItem(
                value: 'mode_local',
                enabled: !_sending,
                child: ListTile(
                  dense: true,
                  leading: const Icon(Icons.memory_rounded),
                  title: Text(
                    isVi ? 'Local (${LocalAiConstants.modelName})' : 'Local (${LocalAiConstants.modelName})',
                  ),
                  trailing: _aiMode == AiMode.offline
                      ? const Icon(Icons.check_rounded, size: 18)
                      : null,
                ),
              ),
            const PopupMenuDivider(),
            if (_workMode == WorkMode.dev)
              PopupMenuItem(
                value: 'paid_toggle',
                child: ListTile(
                  dense: true,
                  leading: Icon(
                    _preferPaidSlot
                        ? Icons.payments_rounded
                        : Icons.shield_outlined,
                  ),
                  title: Text(
                    isVi
                        ? (_preferPaidSlot ? 'Chỉ dùng Paid key' : 'Tự động key')
                        : (_preferPaidSlot ? 'Paid Key Only' : 'Auto Key'),
                  ),
                  trailing: Icon(
                    _preferPaidSlot
                        ? Icons.check_circle_rounded
                        : Icons.circle_outlined,
                    size: 18,
                  ),
                ),
              ),
            if (isCompactPhone)
              PopupMenuItem(
                value: 'search',
                enabled: _messages.isNotEmpty,
                child: ListTile(
                  dense: true,
                  leading: const Icon(Icons.search_rounded),
                  title: Text(l10n.messageSearch),
                ),
              ),
            PopupMenuItem(
              value: 'branch',
              enabled: _messages.isNotEmpty && !_sending,
              child: ListTile(
                dense: true,
                leading: const Icon(Icons.call_split_rounded),
                title: Text(
                  isVi ? 'Tạo nhánh hội thoại' : 'Branch Conversation',
                ),
              ),
            ),
            PopupMenuItem(
              value: 'compress',
              enabled: _messages.length >= 2 && !_sending,
              child: ListTile(
                dense: true,
                leading: const Icon(Icons.compress_rounded),
                title: Text(isVi ? 'Nén ngữ cảnh' : 'Compress Context'),
              ),
            ),
            if (_workMode == WorkMode.dev) ...[
              PopupMenuItem(
                value: 'export',
                enabled: _currentConversationId != null,
                child: ListTile(
                  dense: true,
                  leading: const Icon(Icons.file_download_outlined),
                  title: Text(isVi ? 'Xuất hội thoại JSON' : 'Export JSON'),
                ),
              ),
              PopupMenuItem(
                value: 'import',
                child: ListTile(
                  dense: true,
                  leading: const Icon(Icons.file_upload_outlined),
                  title: Text(isVi ? 'Nhập hội thoại JSON' : 'Import JSON'),
                ),
              ),
            ],
            PopupMenuItem(
              value: 'bubble_toggle',
              child: ListTile(
                dense: true,
                leading: const Icon(Icons.chat_bubble_outline_rounded),
                title: Text(isVi ? 'Bong bóng chat' : 'Chat Bubble'),
                trailing: Icon(
                  FloatingBubbleController.instance.enabled
                      ? Icons.check_circle_rounded
                      : Icons.circle_outlined,
                  size: 18,
                ),
              ),
            ),
            PopupMenuItem(
              value: 'skills',
              child: ListTile(
                dense: true,
                leading: const Icon(Icons.extension_outlined),
                title: const Text('Skills'),
              ),
            ),
          ],
        ),
        const SizedBox(width: 4),
      ],
    );

    return Scaffold(
      key: _scaffoldKey,
      drawerEdgeDragWidth: 44,
      onDrawerChanged: (opened) {
        if (mounted && _mobileDrawerOpen != opened) {
          setState(() => _mobileDrawerOpen = opened);
        }
      },
      drawer: isWideSidebarLayout
          ? null
          : Drawer(
              width: 300,
              child: _buildConversationSidebar(
                isDrawer: true,
                closeDrawer: () => Navigator.of(context).pop(),
              ),
            ),
      appBar: isWideSidebarLayout ? null : chatAppBar,
      body: isWideSidebarLayout
          ? LayoutBuilder(
              builder: (context, constraints) {
                const sidebarWidth = AppBreakpoints.sidebarWidth;
                final dragProgress =
                    _sidebarDragProgress ?? (_desktopSidebarVisible ? 1.0 : 0.0);
                final animationDuration = _sidebarDragProgress != null
                    ? Duration.zero
                    : const Duration(milliseconds: 240);

                return ClipRect(
                  child: Stack(
                    children: [
                      AnimatedPositioned(
                        duration: animationDuration,
                        curve: Curves.easeOutCubic,
                        left: (sidebarWidth + 1) * dragProgress,
                        right: 0,
                        top: 0,
                        bottom: 0,
                        child: Scaffold(
                          appBar: chatAppBar,
                          body: chatBody,
                        ),
                      ),
                      AnimatedPositioned(
                        duration: animationDuration,
                        curve: Curves.easeOutCubic,
                        left: -sidebarWidth * (1.0 - dragProgress),
                        top: 0,
                        bottom: 0,
                        width: sidebarWidth + 1,
                        child: GestureDetector(
                          behavior: HitTestBehavior.translucent,
                          onHorizontalDragStart: _onSidebarDragStart,
                          onHorizontalDragUpdate: _onSidebarDragUpdate,
                          onHorizontalDragEnd: _onSidebarDragEnd,
                          child: Row(
                            children: [
                              Expanded(child: _buildConversationSidebar()),
                              Container(
                                width: 1,
                                color: Theme.of(context).dividerColor,
                              ),
                            ],
                          ),
                        ),
                      ),
                      if (dragProgress < 0.99)
                        Positioned(
                          left: 0,
                          top: 0,
                          bottom: 0,
                          width: 28,
                          child: GestureDetector(
                            behavior: HitTestBehavior.translucent,
                            onHorizontalDragStart: _onSidebarDragStart,
                            onHorizontalDragUpdate: _onSidebarDragUpdate,
                            onHorizontalDragEnd: _onSidebarDragEnd,
                            onTap: _desktopSidebarVisible ? null : _toggleSidebar,
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: !_desktopSidebarVisible
                                  ? Container(
                                      margin: const EdgeInsets.only(left: 4),
                                      width: 4,
                                      height: 40,
                                      decoration: BoxDecoration(
                                        color: Theme.of(context)
                                            .colorScheme
                                            .outline
                                            .withValues(alpha: 0.6),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                    )
                                  : const SizedBox.shrink(),
                            ),
                          ),
                        ),
                    ],
                  ),
                );
              },
            )
          : chatBody,
    );
  }
}

class _AbComparisonDialog extends StatefulWidget {
  final List<Conversation> branches;
  final Map<String, List<ChatMessage>> messagesByBranchId;
  final String? currentBranchId;
  final int initialLeftIndex;
  final int initialRightIndex;
  final ValueChanged<Conversation> onSelectBranch;

  const _AbComparisonDialog({
    required this.branches,
    required this.messagesByBranchId,
    required this.currentBranchId,
    required this.initialLeftIndex,
    required this.initialRightIndex,
    required this.onSelectBranch,
  });

  @override
  State<_AbComparisonDialog> createState() => _AbComparisonDialogState();
}

class _AbComparisonDialogState extends State<_AbComparisonDialog> {
  late int _leftIndex;
  late int _rightIndex;

  @override
  void initState() {
    super.initState();
    _leftIndex = widget.initialLeftIndex.clamp(0, widget.branches.length - 1);
    _rightIndex = widget.initialRightIndex.clamp(0, widget.branches.length - 1);
  }

  String _branchLabel(int index, bool isVi) {
    final branch = widget.branches[index];
    return branch.isBranch
        ? (isVi ? 'Nhánh $index' : 'Branch $index')
        : (isVi ? 'Gốc' : 'Main');
  }

  String _branchMenuTitle(int index, bool isVi) {
    final base = widget.branches[index].title
        .trim()
        .replaceFirst(RegExp(r'\s*•\s*(Nhánh|Branch)\s+\d+$'), '');
    final label = _branchLabel(index, isVi);
    return base.isEmpty ? label : '$label • $base';
  }

  int _firstDiffIndex(List<ChatMessage> a, List<ChatMessage> b) {
    final minLen = a.length < b.length ? a.length : b.length;
    for (var i = 0; i < minLen; i++) {
      if (a[i].role != b[i].role || a[i].content != b[i].content) {
        return i;
      }
    }
    return a.length == b.length ? -1 : minLen;
  }

  @override
  Widget build(BuildContext context) {
    final isVi = Localizations.localeOf(context).languageCode == 'vi';
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    final leftBranch = widget.branches[_leftIndex];
    final rightBranch = widget.branches[_rightIndex];
    final leftMessages =
        widget.messagesByBranchId[leftBranch.id] ?? const <ChatMessage>[];
    final rightMessages =
        widget.messagesByBranchId[rightBranch.id] ?? const <ChatMessage>[];
    final diffIndex = _firstDiffIndex(leftMessages, rightMessages);

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 980, maxHeight: 740),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              LayoutBuilder(
                builder: (context, headerConstraints) {
                  final compact = headerConstraints.maxWidth < 520;
                  final diffBadge = diffIndex >= 0
                      ? Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: colors.primaryContainer,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            isVi
                                ? 'Rẽ nhánh từ tin nhắn #${diffIndex + 1}'
                                : 'Diverges at message #${diffIndex + 1}',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: colors.onPrimaryContainer,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        )
                      : null;

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.compare_arrows_rounded,
                            size: 20,
                            color: colors.primary,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              isVi
                                  ? 'So sánh nhánh A/B'
                                  : 'A/B Branch Comparison',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          if (!compact && diffBadge != null) ...[
                            diffBadge,
                            const SizedBox(width: 4),
                          ],
                          IconButton(
                            icon: const Icon(Icons.close_rounded),
                            onPressed: () => Navigator.of(context).pop(),
                          ),
                        ],
                      ),
                      if (compact && diffBadge != null) ...[
                        const SizedBox(height: 2),
                        diffBadge,
                      ],
                    ],
                  );
                },
              ),
              const SizedBox(height: 12),
              LayoutBuilder(
                builder: (context, selectorConstraints) {
                  final leftSelector = DropdownButtonFormField<int>(
                    initialValue: _leftIndex,
                    isExpanded: true,
                    decoration: InputDecoration(
                      isDense: true,
                      labelText: isVi ? 'Phiên bản A' : 'Version A',
                      border: const OutlineInputBorder(),
                    ),
                    items: [
                      for (var i = 0; i < widget.branches.length; i++)
                        DropdownMenuItem(
                          value: i,
                          child: Text(
                            _branchMenuTitle(i, isVi),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: (value) {
                      if (value == null) return;
                      setState(() => _leftIndex = value);
                    },
                  );
                  final swapButton = IconButton(
                    tooltip: isVi ? 'Đổi A / B' : 'Swap A / B',
                    icon: const Icon(Icons.swap_horiz_rounded),
                    onPressed: () => setState(() {
                      final temp = _leftIndex;
                      _leftIndex = _rightIndex;
                      _rightIndex = temp;
                    }),
                  );
                  final rightSelector = DropdownButtonFormField<int>(
                    initialValue: _rightIndex,
                    isExpanded: true,
                    decoration: InputDecoration(
                      isDense: true,
                      labelText: isVi ? 'Phiên bản B' : 'Version B',
                      border: const OutlineInputBorder(),
                    ),
                    items: [
                      for (var i = 0; i < widget.branches.length; i++)
                        DropdownMenuItem(
                          value: i,
                          child: Text(
                            _branchMenuTitle(i, isVi),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: (value) {
                      if (value == null) return;
                      setState(() => _rightIndex = value);
                    },
                  );

                  if (selectorConstraints.maxWidth >= 520) {
                    return Row(
                      children: [
                        Expanded(child: leftSelector),
                        const SizedBox(width: 8),
                        swapButton,
                        const SizedBox(width: 8),
                        Expanded(child: rightSelector),
                      ],
                    );
                  }
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(child: leftSelector),
                          const SizedBox(width: 4),
                          swapButton,
                        ],
                      ),
                      const SizedBox(height: 8),
                      rightSelector,
                    ],
                  );
                },
              ),
              const SizedBox(height: 12),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final leftPane = _AbBranchPane(
                      slotTitle: 'A • ${_branchLabel(_leftIndex, isVi)}',
                      branch: leftBranch,
                      messages: leftMessages,
                      diffIndex: diffIndex,
                      isActive: leftBranch.id == widget.currentBranchId,
                      onSelect: () => widget.onSelectBranch(leftBranch),
                    );
                    final rightPane = _AbBranchPane(
                      slotTitle: 'B • ${_branchLabel(_rightIndex, isVi)}',
                      branch: rightBranch,
                      messages: rightMessages,
                      diffIndex: diffIndex,
                      isActive: rightBranch.id == widget.currentBranchId,
                      onSelect: () => widget.onSelectBranch(rightBranch),
                    );
                    if (constraints.maxWidth >= 680) {
                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(child: leftPane),
                          const SizedBox(width: 12),
                          Expanded(child: rightPane),
                        ],
                      );
                    }
                    return ListView(
                      children: [
                        SizedBox(height: 250, child: leftPane),
                        const SizedBox(height: 12),
                        SizedBox(height: 250, child: rightPane),
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AbBranchPane extends StatelessWidget {
  final String slotTitle;
  final Conversation branch;
  final List<ChatMessage> messages;
  final int diffIndex;
  final bool isActive;
  final VoidCallback onSelect;

  const _AbBranchPane({
    required this.slotTitle,
    required this.branch,
    required this.messages,
    required this.diffIndex,
    required this.isActive,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    final isVi = Localizations.localeOf(context).languageCode == 'vi';
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final assistantChars = messages
        .where((m) => m.role == ChatRole.assistant)
        .fold<int>(0, (sum, m) => sum + m.content.length);

    return Container(
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isActive ? colors.primary : colors.outlineVariant,
          width: isActive ? 1.5 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        slotTitle,
                        style: theme.textTheme.labelLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        isVi
                            ? '${messages.length} tin nhắn • $assistantChars ký tự AI'
                            : '${messages.length} messages • $assistantChars AI chars',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                FilledButton.tonal(
                  onPressed: isActive ? null : onSelect,
                  style: FilledButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                  ),
                  child: Text(
                    isActive
                        ? (isVi ? 'Đang mở' : 'Active')
                        : (isVi ? 'Chọn nhánh' : 'Open Branch'),
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: messages.isEmpty
                ? Center(
                    child: Text(
                      isVi ? 'Chưa có tin nhắn' : 'No messages yet',
                      style: theme.textTheme.bodySmall,
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.all(10),
                    itemCount: messages.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final m = messages[index];
                      final isUser = m.role == ChatRole.user;
                      final highlighted =
                          diffIndex >= 0 && index >= diffIndex;
                      return Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: highlighted
                              ? colors.primaryContainer.withValues(alpha: 0.28)
                              : colors.surface,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: highlighted
                                ? colors.primary.withValues(alpha: 0.45)
                                : colors.outlineVariant.withValues(alpha: 0.6),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  isUser
                                      ? Icons.person_outline_rounded
                                      : Icons.auto_awesome_rounded,
                                  size: 13,
                                  color: isUser
                                      ? colors.secondary
                                      : colors.primary,
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  isUser ? 'User' : 'AI',
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                if (m.modelLabel != null &&
                                    m.modelLabel!.trim().isNotEmpty) ...[
                                  const SizedBox(width: 6),
                                  Flexible(
                                    child: Text(
                                      m.modelLabel!,
                                      overflow: TextOverflow.ellipsis,
                                      style: theme.textTheme.labelSmall
                                          ?.copyWith(
                                        color: colors.onSurfaceVariant,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            const SizedBox(height: 4),
                            SelectableText(
                              m.content,
                              style: theme.textTheme.bodySmall?.copyWith(
                                height: 1.4,
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
