import 'dart:async';
import 'dart:collection';
import 'dart:io';

import 'package:flutter/foundation.dart'
    show kIsWeb, defaultTargetPlatform, TargetPlatform;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:file_picker/file_picker.dart';
import '../../services/attachment/attachment_service.dart';
import '../../core/constants.dart';
import '../../models/chat_message.dart';
import '../../models/attachment.dart';
import '../../models/conversation.dart';
import 'widgets/conversation_sidebar.dart';
import '../../services/settings_service.dart';
import '../../widgets/composer.dart';
import '../../widgets/message_bubble.dart';
import '../settings_screen.dart';
import '../../services/database_service.dart';
import '../../services/atl_service.dart';
import '../../services/ai_manager.dart';
import '../../core/theme_manager.dart';
import '../../core/app_dependencies.dart';
import 'prompt_service.dart';
import '../../services/model_discovery_service.dart';
import '../../services/keyboard_shortcuts_service.dart';
import '../../l10n/app_localizations.dart';

class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _messages = <ChatMessage>[];
  final _scrollController = ScrollController();
  final _scaffoldKey = GlobalKey<ScaffoldState>();
  final _composerKey = GlobalKey<ComposerState>();
  final _shortcutsService = KeyboardShortcutsService();
  Map<String, String> _shortcuts = {
    'file': 'Ctrl + F',
    'search': 'Ctrl + K',
    'new': 'Ctrl + N',
    'delete': 'Ctrl + D',
    'sidebar': 'Esc',
    'keymap': r'Ctrl + \',
    'stop': 'Ctrl + Enter',
  };
  bool _desktopSidebarVisible = true;
  final _settings = SettingsService();
  final _dbService = DatabaseService();
  final _attachmentService = AttachmentService();
  final List<Conversation> _conversations = [];
  String? _currentConversationId;
  final Queue<String> _typingQueue = Queue<String>();
  final _atlService = AtlService();

  late final PromptService _promptService;

  final _modelDiscovery = ModelDiscoveryService();

  AiMode _aiMode = AiMode.auto;
  String? _manualModel;

  List<AvailableAiModel> _models = [];
  bool _loadingModels = false;
  Future<void>? _refreshModelsFuture;

  bool _isTyping = false;
  bool _sending = false;

  // Quản lý stream hiện tại để nút Stop có thể hủy nhận dữ liệu.
  StreamSubscription<String>? _generationSubscription;
  Completer<void>? _generationCompleter;
  bool _generationCancelled = false;

  String? _apiKey;
  AiManager? _aiManager;

  String? _editingText;
  int? _editingIndex;

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_handleGlobalHardwareKey);

    _promptService = PromptService(atlService: _atlService);

    _loadKey();
    _loadShortcuts();
    _loadConversations();
    _autoCheckAtl();

    if (!kIsWeb) {
      localAi.initModelFromAssets().then((_) {
        if (mounted) setState(() {});
      });
    }
  }

  // ============================================================
  // DOWNLOAD ATTACHMENTS
  // ============================================================

  Future<void> _downloadAttachment(Attachment attachment) async {
    try {
      final source = File(attachment.path);

      if (!await source.exists()) {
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

      final bytes = await source.readAsBytes();
      if (!mounted) return;

      final savedUri = await FilePicker.saveFile(
        dialogTitle: 'Lưu tệp đính kèm',
        fileName: attachment.name,
        bytes: bytes,
        mimeType: attachment.mimeType ?? 'application/octet-stream',
      );

      if (!mounted || savedUri == null) return;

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
  // LOAD SETTINGS
  // ============================================================

  Future<void> _loadKey() async {
    final key = await _settings.getApiKey();
    final mode = await _settings.getAiMode();
    final model = await _settings.getManualModel();

    if (!mounted) return;

    final oldKey = _apiKey?.trim();
    final newKey = key?.trim();

    final keyChanged = oldKey != newKey;

    setState(() {
      _apiKey = newKey;

      // Local AI không được hỗ trợ trên Web. Nếu người dùng từng lưu
      // Offline trên nền tảng native, Web sẽ dùng Auto thay thế.
      _aiMode = !kIsWeb && mode == 'offline'
          ? AiMode.offline
          : mode == AiConstants.manualMode && model != null && model.isNotEmpty
          ? AiMode.manual
          : AiMode.auto;

      _manualModel = model;

      if (_aiMode == AiMode.offline) {
        _aiManager = AiManager(mode: AiMode.offline, localService: localAi);
      } else if (newKey != null && newKey.isNotEmpty) {
        _aiManager = AiManager(
          apiKey: newKey,
          mode: _aiMode,
          manualModel: _manualModel,
          localService: localAi,
        );
      } else {
        _aiManager = null;
        _models = [];
      }
    });
    if (keyChanged && newKey != null && newKey.isNotEmpty) {
      await _refreshModels();
    }
  }

  // ============================================================
  // MODEL DISCOVERY
  // ============================================================

  Future<void> _refreshModels() {
    // Nếu đang tải, các nơi gọi khác sẽ chờ cùng một Future,
    // không tạo thêm request kiểm tra model.
    final current = _refreshModelsFuture;
    if (current != null) return current;

    final future = _performRefreshModels();
    _refreshModelsFuture = future;

    return future.whenComplete(() {
      if (identical(_refreshModelsFuture, future)) {
        _refreshModelsFuture = null;
      }
    });
  }

  Future<void> _performRefreshModels() async {
    final key = _apiKey?.trim();

    if (key == null || key.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).enterApiKeyFirst)),
      );
      return;
    }

    setState(() => _loadingModels = true);

    try {
      final models = await _modelDiscovery.getModels(key);

      if (!mounted || key != _apiKey?.trim()) return;

      setState(() {
        _models = models;
      });
    } catch (e, stackTrace) {
      debugPrint('[ModelDiscovery] $e');
      debugPrintStack(stackTrace: stackTrace);

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLocalizations.of(context).modelLoadFailed(e.toString()),
          ),
          duration: const Duration(seconds: 5),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _loadingModels = false);
      }
    }
  }

  Future<void> _openModelSelector() async {
    var selectedMode = _aiMode;
    String? selectedModel = _manualModel;
    StateSetter? refreshDialog;

    List<AvailableAiModel> getResponseModels() =>
        _models
            .where(
              (model) =>
                  model.methods.contains('generateContent') &&
                  model.status == ModelStatus.available,
            )
            .toList()
          ..sort(
            (a, b) => a.displayName.toLowerCase().compareTo(
              b.displayName.toLowerCase(),
            ),
          );

    final l10n = AppLocalizations.of(context);
    String categoryName(ModelCategory category) => switch (category) {
      ModelCategory.textOut => l10n.modelCategoryTextOut,
      ModelCategory.image => l10n.modelCategoryImage,
      ModelCategory.video => l10n.modelCategoryVideo,
      ModelCategory.audio => l10n.modelCategoryAudio,
      ModelCategory.embedding => l10n.modelCategoryEmbedding,
      ModelCategory.other => l10n.modelCategoryOther,
    };

    Future<void> showCategoryMenu(ModelCategory category) async {
      final items = _models.where((m) => m.category == category).toList();
      await showDialog<void>(
        context: context,
        builder: (menuContext) => AlertDialog(
          title: Text(categoryName(category)),
          content: SizedBox(
            width: 420,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 420),
              child: items.isEmpty
                  ? Text(AppLocalizations.of(context).modelNoCategory)
                  : ListView.separated(
                      shrinkWrap: true,
                      itemCount: items.length,
                      separatorBuilder: (_, _) => const Divider(height: 1),
                      itemBuilder: (context, index) {
                        final model = items[index];
                        return ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 8,
                          ),
                          title: Text(model.displayName),
                          subtitle: Text(model.statusLabel),
                          leading: const Icon(Icons.memory_outlined),
                          trailing: model.status == ModelStatus.available
                              ? const Icon(Icons.check_circle_outline, size: 18)
                              : null,
                          onTap: () => Navigator.pop(menuContext),
                        );
                      },
                    ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(menuContext),
              child: Text(AppLocalizations.of(context).close),
            ),
          ],
        ),
      );
    }

    final dialogFuture = showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) {
          refreshDialog = setDialogState;
          final responseModels = getResponseModels();
          final otherCategories = ModelCategory.values
              .where(
                (category) =>
                    category != ModelCategory.textOut &&
                    _models.any((model) => model.category == category),
              )
              .toList();
          final selectedMatches = _models
              .where((m) => m.name == selectedModel)
              .toList();
          final selected = selectedMatches.isEmpty
              ? null
              : selectedMatches.first;

          Widget modeOption(
            AiMode mode,
            String title,
            String subtitle,
            IconData icon,
          ) {
            final active = selectedMode == mode;
            return InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () {
                if (mode != AiMode.offline &&
                    (_apiKey == null || _apiKey!.isEmpty)) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                        'Chế độ Auto/Manual cần Gemini API Key trong Settings.',
                      ),
                    ),
                  );
                  return;
                }
                setDialogState(() => selectedMode = mode);
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: active
                      ? Theme.of(
                          context,
                        ).colorScheme.primaryContainer.withValues(alpha: 0.48)
                      : Theme.of(context).colorScheme.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: active
                        ? Theme.of(context).colorScheme.primary
                        : Theme.of(context).colorScheme.outlineVariant,
                    width: active ? 1.4 : 0.8,
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      icon,
                      color: active
                          ? Theme.of(context).colorScheme.primary
                          : null,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            subtitle,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    if (active)
                      Icon(
                        Icons.check_circle,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                  ],
                ),
              ),
            );
          }

          return AlertDialog(
            titlePadding: const EdgeInsets.fromLTRB(22, 20, 16, 8),
            contentPadding: const EdgeInsets.fromLTRB(22, 8, 22, 12),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(22),
            ),
            title: Row(
              children: [
                Expanded(
                  child: Text(AppLocalizations.of(context).selectAiModel),
                ),
                IconButton(
                  tooltip: AppLocalizations.of(context).reloadModels,
                  onPressed: _loadingModels
                      ? null
                      : () async {
                          await _refreshModels();
                          if (context.mounted) setDialogState(() {});
                        },
                  icon: _loadingModels
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.refresh_rounded),
                ),
              ],
            ),
            content: SizedBox(
              width: 500,
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      AppLocalizations.of(context).modeSelection,
                      style: Theme.of(context).textTheme.labelLarge,
                    ),
                    const SizedBox(height: 10),
                    modeOption(
                      AiMode.auto,
                      AppLocalizations.of(context).auto,
                      AppLocalizations.of(context).autoDescription,
                      Icons.auto_awesome_rounded,
                    ),
                    const SizedBox(height: 8),
                    modeOption(
                      AiMode.manual,
                      AppLocalizations.of(context).manual,
                      AppLocalizations.of(context).manualDescription,
                      Icons.format_list_bulleted_rounded,
                    ),
                    if (!kIsWeb) ...[
                      const SizedBox(height: 8),
                      modeOption(
                        AiMode.offline,
                        AppLocalizations.of(context).localAi,
                        localAi.isReady
                            ? AppLocalizations.of(
                                context,
                              ).localModelReady(LocalAiConstants.modelName)
                            : localAi.initializationError != null
                            ? AppLocalizations.of(
                                context,
                              ).localModelNotInitialized
                            : AppLocalizations.of(context).localModelPreparing,
                        Icons.memory_rounded,
                      ),
                    ],
                    if (selectedMode == AiMode.manual) ...[
                      const SizedBox(height: 20),
                      Text(
                        AppLocalizations.of(context).responseModel,
                        style: Theme.of(context).textTheme.labelLarge,
                      ),
                      const SizedBox(height: 8),
                      if (_loadingModels && responseModels.isEmpty)
                        const LinearProgressIndicator(minHeight: 2)
                      else if (responseModels.isEmpty)
                        Text(
                          _apiKey == null || _apiKey!.isEmpty
                              ? AppLocalizations.of(
                                  context,
                                ).addApiKeyToLoadModels
                              : AppLocalizations.of(
                                  context,
                                ).noAvailableModelsRetry,
                          style: Theme.of(context).textTheme.bodySmall,
                        )
                      else
                        DropdownButtonFormField<String>(
                          isExpanded: true,
                          initialValue:
                              responseModels.any((m) => m.name == selectedModel)
                              ? selectedModel
                              : null,
                          borderRadius: BorderRadius.circular(16),
                          menuMaxHeight: 360,
                          decoration: InputDecoration(
                            filled: true,
                            fillColor: Theme.of(
                              context,
                            ).colorScheme.surfaceContainerLow,
                            hintText: AppLocalizations.of(context).selectModel,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 14,
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: BorderSide(
                                color: Theme.of(
                                  context,
                                ).colorScheme.outlineVariant,
                              ),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: BorderSide(
                                color: Theme.of(context).colorScheme.primary,
                                width: 1.5,
                              ),
                            ),
                          ),
                          items: responseModels
                              .map(
                                (model) => DropdownMenuItem<String>(
                                  value: model.name,
                                  child: Text(
                                    model.displayName,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              )
                              .toList(),
                          onChanged: (value) =>
                              setDialogState(() => selectedModel = value),
                        ),
                      if (selected != null) ...[
                        const SizedBox(height: 8),
                        Text(
                          selected.description,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        Text(
                          '${selected.name} • ${selected.statusLabel}',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ],
                    if (otherCategories.isNotEmpty) ...[
                      const SizedBox(height: 22),
                      Text(
                        'Nhóm model khác',
                        style: Theme.of(context).textTheme.labelLarge,
                      ),
                      const SizedBox(height: 8),
                      for (final category in otherCategories) ...[
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Material(
                            color: Theme.of(
                              context,
                            ).colorScheme.surfaceContainerLow,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(13),
                              side: BorderSide(
                                color: Theme.of(
                                  context,
                                ).colorScheme.outlineVariant,
                              ),
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: ListTile(
                              dense: true,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(13),
                              ),
                              title: Text(categoryName(category)),
                              subtitle: Text(
                                AppLocalizations.of(context).modelsCount(
                                  _models
                                      .where((m) => m.category == category)
                                      .length,
                                ),
                              ),
                              trailing: const Icon(Icons.chevron_right_rounded),
                              onTap: () => showCategoryMenu(category),
                            ),
                          ),
                        ),
                      ],
                    ],
                    if (_loadingModels) ...[
                      const SizedBox(height: 8),
                      Text(
                        AppLocalizations.of(context).modelListLoading,
                        style: TextStyle(fontSize: 12),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: Text(AppLocalizations.of(context).cancel),
              ),
              FilledButton(
                onPressed:
                    selectedMode == AiMode.manual &&
                        (selectedModel == null ||
                            !responseModels.any((m) => m.name == selectedModel))
                    ? null
                    : () async {
                        // Phòng vệ bổ sung: không lưu Offline trên Web,
                        // kể cả khi selectedMode bị đặt từ trạng thái cũ.
                        final effectiveMode =
                            kIsWeb && selectedMode == AiMode.offline
                            ? AiMode.auto
                            : selectedMode;

                        if (effectiveMode == AiMode.manual) {
                          await _settings.saveAiMode(AiConstants.manualMode);
                          await _settings.saveManualModel(selectedModel!);
                        } else {
                          await _settings.saveAiMode(
                            effectiveMode == AiMode.offline
                                ? 'offline'
                                : AiConstants.autoMode,
                          );
                        }
                        if (!mounted) return;
                        setState(() {
                          _aiMode = effectiveMode;
                          if (effectiveMode == AiMode.manual) {
                            _manualModel = selectedModel;
                          }
                          _aiManager = effectiveMode == AiMode.offline
                              ? AiManager(
                                  mode: AiMode.offline,
                                  localService: localAi,
                                )
                              : AiManager(
                                  apiKey: _apiKey!,
                                  mode: effectiveMode,
                                  manualModel: effectiveMode == AiMode.manual
                                      ? selectedModel
                                      : null,
                                  localService: localAi,
                                );
                        });
                        if (dialogContext.mounted) Navigator.pop(dialogContext);
                      },
                child: Text(AppLocalizations.of(context).apply),
              ),
            ],
          );
        },
      ),
    );

    // Hiển thị menu ngay; việc khám phá model chạy nền, không chặn thao tác.
    if (_apiKey != null && _apiKey!.isNotEmpty && _models.isEmpty) {
      unawaited(
        _refreshModels().then((_) {
          if (mounted) refreshDialog?.call(() {});
        }),
      );
    }
    await dialogFuture;
  }

  Future<void> _loadShortcuts() async {
    final values = await _shortcutsService.load();
    if (mounted) setState(() => _shortcuts = values);
  }

  bool _matchesShortcut(String id, KeyEvent event) {
    final configured = _shortcuts[id];
    if (configured == null) return false;
    final keys = HardwareKeyboard.instance;
    final actual = KeyboardShortcutsService.formatCombination(
      key: KeyboardShortcutsService.normalizeKey(event.logicalKey),
      control: keys.isControlPressed,
      shift: keys.isShiftPressed,
      alt: keys.isAltPressed,
    );
    return actual.toLowerCase() == configured.toLowerCase();
  }

  bool _handleGlobalHardwareKey(KeyEvent event) {
    if (event is! KeyDownEvent || !mounted) return false;
    final isDesktop =
        defaultTargetPlatform == TargetPlatform.windows ||
        defaultTargetPlatform == TargetPlatform.linux ||
        defaultTargetPlatform == TargetPlatform.macOS;
    if (!isDesktop) return false;

    if (_matchesShortcut('stop', event)) {
      if (_sending) _stopGeneration();
      return true;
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
    if (_matchesShortcut('keymap', event)) {
      _showKeymap();
      return true;
    }
    if (_matchesShortcut('sidebar', event)) {
      _toggleSidebar();
      return true;
    }
    return false;
  }

  void _toggleSidebar() {
    if (!mounted) return;
    if (MediaQuery.sizeOf(context).width >= 850) {
      setState(() => _desktopSidebarVisible = !_desktopSidebarVisible);
      return;
    }
    final scaffold = _scaffoldKey.currentState;
    if (scaffold == null) return;
    if (scaffold.isDrawerOpen) {
      Navigator.of(context).pop();
    } else {
      scaffold.openDrawer();
    }
  }

  Future<void> _showMessageSearch() async {
    final controller = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) {
          final query = controller.text.trim().toLowerCase();
          final matches = <int>[];
          for (var i = 0; i < _messages.length; i++) {
            if (query.isNotEmpty &&
                _messages[i].content.toLowerCase().contains(query)) {
              matches.add(i);
            }
          }
          return AlertDialog(
            title: Text(AppLocalizations.of(context).messageSearch),
            content: SizedBox(
              width: 520,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: controller,
                    autofocus: true,
                    decoration: InputDecoration(
                      hintText: AppLocalizations.of(context).messageSearchHint,
                      prefixIcon: Icon(Icons.search),
                    ),
                    onChanged: (_) => setDialogState(() {}),
                  ),
                  const SizedBox(height: 12),
                  if (query.isNotEmpty)
                    SizedBox(
                      height: 280,
                      child: matches.isEmpty
                          ? Center(
                              child: Text(
                                AppLocalizations.of(context).noMessagesFound,
                              ),
                            )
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
                                    if (_scrollController.hasClients) {
                                      _scrollController.animateTo(
                                        (messageIndex * 180.0).clamp(
                                          0.0,
                                          _scrollController
                                              .position
                                              .maxScrollExtent,
                                        ),
                                        duration: const Duration(
                                          milliseconds: 250,
                                        ),
                                        curve: Curves.easeOut,
                                      );
                                    }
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
                child: Text(AppLocalizations.of(context).close),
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
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(AppLocalizations.of(context).keyboardShortcutsTitle),
        content: SizedBox(
          width: 420,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: KeyboardShortcutsService.definitions
                .map(
                  (definition) => ListTile(
                    dense: true,
                    title: Text(definition.label),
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
            child: Text(AppLocalizations.of(context).close),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // CHAT HISTORY
  // ============================================================

  Future<void> _loadConversations() async {
    try {
      final items = await _dbService.getConversations(includeArchived: true);
      if (!mounted) return;
      setState(() {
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
  }

  Future<void> _openConversation(Conversation conversation) async {
    if (_sending) return;
    final messages = await _dbService.getMessages(conversation.id);
    if (!mounted) return;
    setState(() {
      _currentConversationId = conversation.id;
      _messages
        ..clear()
        ..addAll(messages);
      _editingText = null;
      _editingIndex = null;
    });
    _scrollToBottom();
  }

  void _startNewChat() {
    if (_sending) return;
    setState(() {
      _currentConversationId = null;
      _messages.clear();
      _editingText = null;
      _editingIndex = null;
    });
    _scrollToBottom();
  }

  String _makeConversationTitle(String text) {
    final value = text.trim();
    if (value.isEmpty) return AppLocalizations.of(context).newConversation;
    return value.length <= 40 ? value : '${value.substring(0, 40)}...';
  }

  Future<String> _ensureCurrentConversation(String firstMessage) async {
    if (_currentConversationId != null) return _currentConversationId!;
    final conversation = await _dbService.createConversation(
      title: _makeConversationTitle(firstMessage),
    );
    if (mounted) {
      setState(() => _currentConversationId = conversation.id);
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

  Widget _buildConversationSidebar({VoidCallback? closeDrawer}) {
    return ConversationSidebar(
      conversations: _conversations,
      selectedConversationId: _currentConversationId,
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
      onClose: closeDrawer ?? _toggleSidebar,
    );
  }

  Future<void> _openSettings() async {
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => const SettingsScreen()),
    );

    if (saved == true) {
      await _loadKey();
      await _loadShortcuts();
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
        );
      }
    });
  }

  // ============================================================
  // EDIT MESSAGE
  // ============================================================

  void _handleEditMessage(int index) {
    final msg = _messages[index];

    setState(() {
      _editingText = msg.content;
      _editingIndex = index;
    });
  }

  // ============================================================
  // STOP GENERATION
  // ============================================================

  void _stopGeneration() {
    if (!_sending || _generationCancelled) return;

    _generationCancelled = true;
    _typingQueue.clear();
    _isTyping = false;

    // cancel() ngừng nhận chunk và yêu cầu stream đóng subscription.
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

    if (_aiManager == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).aiNotInitialized)),
      );
      return;
    }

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
    } else if (_apiKey == null || _apiKey!.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context).geminiApiKeyRequiredShort),
        ),
      );
      return;
    }

    _generationCancelled = false;
    setState(() => _sending = true);

    var processedFiles = <ProcessedAttachment>[];
    var attachmentsPersisted = false;

    try {
      // 1. Xử lý các tệp đính kèm.
      processedFiles = await _attachmentService.processFiles(
        files,
        retainBinaryData: false,
      );

      if (!mounted || _generationCancelled) return;

      final newAttachments = processedFiles
          .map((item) => item.attachment)
          .toList();

      final titleSeed = text.isNotEmpty
          ? text
          : (files.isNotEmpty ? files.first.name : 'Cuộc trò chuyện mới');
      final conversationId = await _ensureCurrentConversation(titleSeed);
      if (!mounted || _generationCancelled) return;

      // 2. Tạo system prompt.
      final systemPromptToSend = await _promptService.buildSystemPrompt(text);

      if (!mounted || _generationCancelled) return;

      // 3. Trường hợp đang chỉnh sửa tin nhắn cũ.
      if (_editingIndex != null) {
        final startIndex = _editingIndex!;

        final oldMessage = _messages[startIndex];

        // Giữ các tệp cũ và bổ sung tệp mới.
        final mergedAttachments = [
          ...oldMessage.attachments,
          ...newAttachments,
        ];

        setState(() {
          _messages[startIndex] = oldMessage.copyWith(
            content: text,
            attachments: mergedAttachments,
          );

          // Xóa câu trả lời ngay sau tin nhắn đang sửa.
          if (startIndex + 1 < _messages.length &&
              _messages[startIndex + 1].role == ChatRole.assistant) {
            _messages.removeAt(startIndex + 1);
          }

          // Xóa các câu trả lời phía sau để tạo lại.
          for (int i = startIndex + 1; i < _messages.length; i++) {
            if (_messages[i].role == ChatRole.assistant) {
              _messages.removeAt(i);
              i--;
            }
          }

          _editingText = null;
          _editingIndex = null;
        });
        // The UI now owns these copied files even if the DB write fails.
        attachmentsPersisted = true;

        await _dbService.deleteAssistantMessagesAfter(
          conversationId,
          oldMessage.id,
        );

        await _dbService.updateMessage(
          _messages[startIndex],
          conversationId: conversationId,
        );

        if (!mounted || _generationCancelled) return;

        await _regenerateFrom(
          startIndex,
          systemPromptOverride: systemPromptToSend,
        );

        if (!mounted || _generationCancelled) return;

        await _cascadeRegenerate(startIndex + 1);
        return;
      }

      // 4. Tạo tin nhắn mới.
      final parentId = _messages.isNotEmpty ? _messages.last.id : null;

      final userMsg = ChatMessage(
        role: ChatRole.user,
        content: text,
        parentId: parentId,
        attachments: newAttachments,
      );

      setState(() {
        _messages.add(userMsg);
      });
      // The visible chat now owns these files; keep them if persistence fails.
      attachmentsPersisted = true;

      _scrollToBottom();

      // 5. Lưu tin nhắn vào SQLite.
      await _dbService.saveMessage(userMsg, conversationId: conversationId);
      if (!mounted || _generationCancelled) return;

      // 6. Gửi tin nhắn và tệp đến AI.
      await _regenerateFrom(
        _messages.length - 1,
        systemPromptOverride: systemPromptToSend,
      );
    } catch (error, stackTrace) {
      debugPrint('[Chat] Send error: $error');
      debugPrintStack(stackTrace: stackTrace);

      if (mounted) {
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
        setState(() {
          _sending = false;
        });
      }
    }
  }

  // ============================================================
  // ATL
  // ============================================================

  Future<void> _autoCheckAtl() async {
    final hasUpdate = await _atlService.checkAndDownload();

    if (hasUpdate && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context).atlUpdated),
          duration: Duration(seconds: 2),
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
  }) async {
    if (_generationCancelled || !mounted) return;

    // Keep all persistence operations bound to the conversation that started
    // this generation, even if the surrounding UI changes unexpectedly.
    final conversationId = _currentConversationId;
    final userMsg = _messages[userIndex];
    final assistantIndex = userIndex + 1;
    final assistantMsg = ChatMessage(
      role: ChatRole.assistant,
      content: '',
      parentId: userMsg.id,
    );

    setState(() {
      _messages.insert(assistantIndex, assistantMsg);
    });
    _scrollToBottom();

    if (conversationId != null) {
      await _dbService.saveMessage(
        assistantMsg,
        conversationId: conversationId,
      );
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

    final completer = Completer<void>();
    _generationCompleter = completer;
    Object? streamError;
    StackTrace? streamStackTrace;

    try {
      final historyToSend = _messages
          .sublist(0, assistantIndex)
          .where((m) => m.content.isNotEmpty || m.attachments.isNotEmpty)
          .toList();

      final stream = _aiManager!.sendStream(
        historyToSend,
        systemPrompt: systemPromptOverride,
      );

      _generationSubscription = stream.listen(
        (chunk) {
          if (_generationCancelled || !mounted) return;
          _typingQueue.add(chunk);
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

      // Đợi phần hiển thị các chunk đã nhận xong, trừ khi người dùng Stop.
      while (_isTyping && !_generationCancelled && mounted) {
        await Future.delayed(const Duration(milliseconds: 40));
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

      if (conversationId != null && mounted) {
        await _dbService.updateMessage(
          _messages[assistantIndex],
          conversationId: conversationId,
        );
      }
    } catch (error, stackTrace) {
      debugPrint('[Chat] Generation error: $error');
      debugPrintStack(stackTrace: stackTrace);

      if (!_generationCancelled &&
          mounted &&
          assistantIndex < _messages.length) {
        final errorMsg = _messages[assistantIndex].copyWith(
          content: AppLocalizations.of(
            context,
          ).generationError(error.toString()),
        );
        setState(() => _messages[assistantIndex] = errorMsg);

        if (conversationId != null) {
          await _dbService.updateMessage(
            errorMsg,
            conversationId: conversationId,
          );
        }
      }
    } finally {
      if (identical(_generationCompleter, completer)) {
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
  // TYPE OUT RESPONSE
  // ============================================================

  Future<void> _typeOutText(int index) async {
    if (_isTyping) return;

    _isTyping = true;

    while (_typingQueue.isNotEmpty && !_generationCancelled && mounted) {
      final chunk = _typingQueue.removeFirst();

      if (mounted) {
        setState(() {
          _messages[index] = _messages[index].copyWith(
            content: _messages[index].content + chunk,
          );
        });

        _scrollToBottom();
      }

      await Future.delayed(const Duration(milliseconds: 20));
    }

    _isTyping = false;
  }

  // ============================================================
  // DISPOSE
  // ============================================================

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_handleGlobalHardwareKey);
    unawaited(_generationSubscription?.cancel());
    _generationSubscription = null;
    final completer = _generationCompleter;
    if (completer != null && !completer.isCompleted) completer.complete();
    _scrollController.dispose();
    _atlService.dispose();

    // Không gọi localAi.dispose() ở đây
    // vì nó dùng chung cho toàn app.

    super.dispose();
  }

  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    final isWaitingFirstChunk =
        _sending &&
        _messages.isNotEmpty &&
        _messages.last.role == ChatRole.assistant &&
        _messages.last.content.isEmpty;
    final isDesktop = MediaQuery.sizeOf(context).width >= 850;

    final chatBody = Column(
      children: [
        Expanded(
          child: _messages.isEmpty
              ? const Center(
                  child: Text(
                    'Nhập API key ở Settings, sau đó bắt đầu chat.',
                    textAlign: TextAlign.center,
                  ),
                )
              : ListView.builder(
                  controller: _scrollController,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  itemCount: _messages.length + (isWaitingFirstChunk ? 1 : 0),
                  itemBuilder: (_, i) {
                    if (isWaitingFirstChunk && i == _messages.length) {
                      return const Padding(
                        padding: EdgeInsets.symmetric(
                          vertical: 12,
                          horizontal: 16,
                        ),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        ),
                      );
                    }
                    final msg = _messages[i];
                    return RepaintBoundary(
                      child: MessageBubble(
                        message: msg,
                        onEdit:
                            msg.role == ChatRole.user &&
                                !_sending &&
                                _editingIndex == null
                            ? () => _handleEditMessage(i)
                            : null,
                        onDownloadAttachment: _downloadAttachment,
                      ),
                    );
                  },
                ),
        ),
        Composer(
          key: _composerKey,
          onSend: _send,
          onStop: _stopGeneration,
          isGenerating: _sending,
          enabled: true,
          initialText: _editingText,
          onClearInitialText: () => _editingText = null,
        ),
      ],
    );

    final currentConversation = _conversations.where(
      (c) => c.id == _currentConversationId,
    );
    final currentTitle = currentConversation.isEmpty
        ? AppConstants.appName
        : currentConversation.first.title;

    return Scaffold(
      key: _scaffoldKey,
      drawer: isDesktop
          ? null
          : Drawer(
              width: 300,
              child: _buildConversationSidebar(
                closeDrawer: () => Navigator.of(context).pop(),
              ),
            ),
      appBar: AppBar(
        leading: isDesktop
            ? null
            : Builder(
                builder: (context) => IconButton(
                  tooltip: AppLocalizations.of(context).chatList,
                  icon: const Icon(Icons.menu),
                  onPressed: () => Scaffold.of(context).openDrawer(),
                ),
              ),
        title: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(24),
          ),
          child: Text(
            currentTitle,
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.fade,
            style: Theme.of(
              context,
            ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
        ),
        titleSpacing: 8,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(side: BorderSide.none),
        actions: [
          IconButton(
            tooltip: l10n.selectAiModel,
            icon: Icon(
              switch (_aiMode) {
                AiMode.auto => Icons.auto_awesome_rounded,
                AiMode.manual => Icons.format_list_bulleted_rounded,
                AiMode.offline => Icons.memory_rounded,
              },
              size: 20,
              color: Theme.of(context).colorScheme.primary,
            ),
            onPressed: _sending ? null : _openModelSelector,
          ),
          ValueListenableBuilder<AppThemeMode>(
            valueListenable: ThemeManager().themeMode,
            builder: (context, mode, _) {
              final icon = switch (mode) {
                AppThemeMode.light => Icons.light_mode_rounded,
                AppThemeMode.dark => Icons.dark_mode_rounded,
                AppThemeMode.gray => Icons.contrast_rounded,
              };
              return IconButton(
                tooltip: switch (mode) {
                  AppThemeMode.light => AppLocalizations.of(context).lightMode,
                  AppThemeMode.dark => AppLocalizations.of(context).darkMode,
                  AppThemeMode.gray => AppLocalizations.of(context).grayMode,
                },
                icon: Icon(icon, color: Theme.of(context).colorScheme.primary),
                onPressed: () {
                  final nextMode = switch (mode) {
                    AppThemeMode.light => AppThemeMode.dark,
                    AppThemeMode.dark => AppThemeMode.gray,
                    AppThemeMode.gray => AppThemeMode.light,
                  };
                  ThemeManager().setTheme(nextMode);
                },
              );
            },
          ),
          IconButton(
            tooltip: AppLocalizations.of(context).createNewConversation,
            icon: Icon(
              Icons.add_comment_outlined,
              color: Theme.of(context).colorScheme.primary,
            ),
            onPressed: _sending ? null : _startNewChat,
          ),
          IconButton(
            tooltip: AppLocalizations.of(context).settings,
            icon: const Icon(Icons.settings),
            onPressed: _openSettings,
          ),
        ],
      ),
      body: isDesktop
          ? LayoutBuilder(
              builder: (context, constraints) {
                const sidebarWidth = 290.0;
                const animationDuration = Duration(milliseconds: 280);

                return ClipRect(
                  child: Stack(
                    children: [
                      // Chat chiếm phần không gian còn lại và mở rộng đồng thời
                      // với lúc sidebar trượt ra ngoài.
                      AnimatedPositioned(
                        duration: animationDuration,
                        curve: Curves.easeInOutCubic,
                        left: _desktopSidebarVisible ? sidebarWidth + 1 : 0,
                        right: 0,
                        top: 0,
                        bottom: 0,
                        child: chatBody,
                      ),

                      // Sidebar luôn giữ nguyên chiều rộng 290px; chỉ dịch
                      // chuyển nguyên khối nên chữ/widget không bị ép hẹp.
                      AnimatedPositioned(
                        duration: animationDuration,
                        curve: Curves.easeInOutCubic,
                        left: _desktopSidebarVisible ? 0 : -sidebarWidth,
                        top: 0,
                        bottom: 0,
                        width: sidebarWidth,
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

                      if (!_desktopSidebarVisible)
                        Positioned(
                          left: 0,
                          top: 0,
                          bottom: 0,
                          width: 12,
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: _toggleSidebar,
                            child: Center(
                              child: Container(
                                width: 3,
                                height: 36,
                                decoration: BoxDecoration(
                                  color: Theme.of(context).colorScheme.outline,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                              ),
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
