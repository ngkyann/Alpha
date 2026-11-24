import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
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

class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _messages = <ChatMessage>[];
  final _scrollController = ScrollController();
  final _settings = SettingsService();
  final _dbService = DatabaseService();
  final _attachmentService = AttachmentService();
  final List<Conversation> _conversations = [];
  String? _currentConversationId;
  final List<String> _typingQueue = [];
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

  String? _apiKey;
  AiManager? _aiManager;

  String? _editingText;
  int? _editingIndex;

  @override
  void initState() {
    super.initState();

    _promptService = PromptService(atlService: _atlService);

    _loadKey();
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
          SnackBar(content: Text('Không tìm thấy tệp: ${attachment.name}')),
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

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Đã lưu tệp: ${attachment.name}')));
    } catch (error, stackTrace) {
      debugPrint('[Chat] Download attachment error: $error');
      debugPrintStack(stackTrace: stackTrace);

      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Không thể tải tệp: $error')));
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

      _aiMode =
          mode == AiConstants.manualMode && model != null && model.isNotEmpty
          ? AiMode.manual
          : AiMode.auto;

      _manualModel = model;

      if (newKey != null && newKey.isNotEmpty) {
        _aiManager = AiManager(
          apiKey: newKey,
          mode: _aiMode,
          manualModel: _manualModel,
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
        const SnackBar(
          content: Text('Vui lòng nhập Gemini API Key trong Settings.'),
        ),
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
          content: Text('Không tải được danh sách model: $e'),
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
    if (_apiKey == null || _apiKey!.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Vui lòng nhập Gemini API Key trong Settings.'),
        ),
      );
      return;
    }

    // Chỉ tải khi chưa có dữ liệu.
    // Nếu đã có cache thì không chạy test lại.
    if (_models.isEmpty) {
      await _refreshModels();
    }

    if (!mounted) return;

    var selectedMode = _aiMode;
    String? selectedModel = _manualModel;

    // Chỉ model Text-out Available mới được chọn để chat.
    final selectableModels = _models.where((model) {
      return model.category == ModelCategory.textOut &&
          model.status == ModelStatus.available;
    }).toList();

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            final categories = ModelCategory.values.where(
              (category) => _models.any((model) => model.category == category),
            );

            return SafeArea(
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  20,
                  20,
                  20,
                  20 + MediaQuery.of(context).viewInsets.bottom,
                ),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'AI Model',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),

                      const SizedBox(height: 16),

                      // AUTO MODE
                      RadioListTile<AiMode>(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Auto'),
                        subtitle: const Text(
                          'Tự động chuyển model khi gặp lỗi phù hợp.',
                        ),
                        value: AiMode.auto,
                        groupValue: selectedMode,
                        onChanged: (value) async {
                          if (value == null) return;

                          await _settings.saveAiMode(AiConstants.autoMode);

                          if (!mounted) return;

                          setState(() {
                            _aiMode = AiMode.auto;
                            _aiManager = AiManager(
                              apiKey: _apiKey!,
                              mode: AiMode.auto,
                            );
                          });

                          if (sheetContext.mounted) {
                            Navigator.pop(sheetContext);
                          }
                        },
                      ),

                      // MANUAL MODE
                      RadioListTile<AiMode>(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Manual'),
                        subtitle: const Text(
                          'Sử dụng model Text-out do bạn lựa chọn.',
                        ),
                        value: AiMode.manual,
                        groupValue: selectedMode,
                        onChanged: (value) {
                          if (value == null) return;

                          setSheetState(() {
                            selectedMode = AiMode.manual;
                          });
                        },
                      ),

                      if (selectedMode == AiMode.manual) ...[
                        const SizedBox(height: 8),
                        if (selectableModels.isEmpty)
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 12),
                            child: Text(
                              'Không có model Text-out nào đã kiểm tra '
                              'và khả dụng.',
                            ),
                          )
                        else
                          DropdownButtonFormField<String>(
                            isExpanded: true,
                            value:
                                selectableModels.any(
                                  (m) => m.name == selectedModel,
                                )
                                ? selectedModel
                                : null,
                            decoration: const InputDecoration(
                              labelText: 'Chọn model Text-out',
                              border: OutlineInputBorder(),
                            ),
                            items: [
                              // Nhóm Text-out.
                              DropdownMenuItem<String>(
                                enabled: false,
                                child: Text(
                                  'TEXT-OUT / CHAT',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: Theme.of(
                                      context,
                                    ).colorScheme.primary,
                                  ),
                                ),
                              ),

                              ...selectableModels.map(
                                (model) => DropdownMenuItem<String>(
                                  value: model.name,
                                  child: Padding(
                                    padding: const EdgeInsets.only(left: 12),
                                    child: Text(
                                      model.displayName,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                            onChanged: (value) {
                              setSheetState(() {
                                selectedModel = value;
                              });
                            },
                          ),
                        const SizedBox(height: 8),
                        if (selectedModel != null)
                          Builder(
                            builder: (context) {
                              final model = _models.firstWhere(
                                (m) => m.name == selectedModel,
                              );

                              return Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    model.description,
                                    style: Theme.of(
                                      context,
                                    ).textTheme.bodySmall,
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    '${model.categoryLabel} • '
                                    '${model.statusLabel}',
                                    style: Theme.of(
                                      context,
                                    ).textTheme.bodySmall,
                                  ),
                                ],
                              );
                            },
                          ),
                        const SizedBox(height: 16),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton(
                            onPressed:
                                selectedModel == null ||
                                    !selectableModels.any(
                                      (m) => m.name == selectedModel,
                                    )
                                ? null
                                : () async {
                                    await _settings.saveAiMode(
                                      AiConstants.manualMode,
                                    );

                                    await _settings.saveManualModel(
                                      selectedModel!,
                                    );

                                    if (!mounted) return;

                                    setState(() {
                                      _aiMode = AiMode.manual;
                                      _manualModel = selectedModel;

                                      _aiManager = AiManager(
                                        apiKey: _apiKey!,
                                        mode: AiMode.manual,
                                        manualModel: selectedModel,
                                      );
                                    });

                                    if (sheetContext.mounted) {
                                      Navigator.pop(sheetContext);
                                    }
                                  },
                            child: const Text('Áp dụng model'),
                          ),
                        ),
                      ],

                      const Divider(height: 28),

                      // CÁC NHÓM MODEL KHÁC
                      const Text(
                        'Các nhóm model khác',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),

                      const SizedBox(height: 8),

                      for (final category in categories)
                        if (category != ModelCategory.textOut) ...[
                          ExpansionTile(
                            tilePadding: EdgeInsets.zero,
                            title: Text(switch (category) {
                              ModelCategory.image => 'Image Generation',
                              ModelCategory.video => 'Video Generation',
                              ModelCategory.audio => 'Audio / Live',
                              ModelCategory.embedding => 'Embedding',
                              ModelCategory.other => 'Other / Specialized',
                              ModelCategory.textOut => 'Text-out / Chat',
                            }),
                            subtitle: Text(
                              '${_models.where((m) => m.category == category).length} model',
                            ),
                            children: _models
                                .where((m) => m.category == category)
                                .map(
                                  (model) => ListTile(
                                    dense: true,
                                    title: Text(model.displayName),
                                    subtitle: Text(model.statusLabel),
                                    leading: const Icon(Icons.memory_outlined),
                                  ),
                                )
                                .toList(),
                          ),
                        ],

                      const SizedBox(height: 8),

                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton.icon(
                          onPressed: _loadingModels
                              ? null
                              : () async {
                                  await _refreshModels();

                                  if (sheetContext.mounted) {
                                    setSheetState(() {});
                                  }
                                },
                          icon: _loadingModels
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.refresh),
                          label: Text(
                            _loadingModels
                                ? 'Đang tải...'
                                : 'Tải lại danh sách',
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  // ============================================================
  // CHAT HISTORY
  // ============================================================

  Future<void> _loadConversations() async {
    if (kIsWeb) return;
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
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Không tải được lịch sử: $e')));
      }
    }
  }

  Future<void> _refreshConversations() async {
    if (kIsWeb) return;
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
    if (value.isEmpty) return 'Cuộc trò chuyện mới';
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
    );
  }

  Future<void> _openSettings() async {
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => const SettingsScreen()),
    );

    if (saved == true) {
      await _loadKey();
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
  // SEND MESSAGE
  // ============================================================

  Future<void> _send(ComposerSubmission submission) async {
    final text = submission.text.trim();
    final files = submission.files;

    if (_sending) return;

    if (text.isEmpty && files.isEmpty) return;

    if (_apiKey == null || _aiManager == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Chưa có API key.')));
      return;
    }

    setState(() => _sending = true);

    try {
      // 1. Xử lý các tệp đính kèm.
      final processedFiles = await _attachmentService.processFiles(files);

      if (!mounted) return;

      final newAttachments = processedFiles
          .map((item) => item.attachment)
          .toList();

      final titleSeed = text.isNotEmpty
          ? text
          : (files.isNotEmpty ? files.first.name : 'Cuộc trò chuyện mới');
      final conversationId = await _ensureCurrentConversation(titleSeed);
      if (!mounted) return;

      // 2. Tạo system prompt.
      final systemPromptToSend = await _promptService.buildSystemPrompt(text);

      if (!mounted) return;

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

        if (!kIsWeb) {
          await _dbService.saveMessage(
            _messages[startIndex],
            conversationId: conversationId,
          );
        }

        if (!mounted) return;

        await _regenerateFrom(
          startIndex,
          systemPromptOverride: systemPromptToSend,
        );

        if (!mounted) return;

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

      _scrollToBottom();

      // 5. Lưu tin nhắn vào SQLite.
      if (!kIsWeb) {
        await _dbService.saveMessage(userMsg, conversationId: conversationId);
      }

      if (!mounted) return;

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
            content: Text('Không thể gửi tin nhắn: $error'),
            duration: const Duration(seconds: 5),
          ),
        );
      }
    } finally {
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
        const SnackBar(
          content: Text('Đã tự động cập nhật bộ quy tắc ATL mới nhất!'),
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

    if (!kIsWeb && _currentConversationId != null) {
      await _dbService.saveMessage(
        assistantMsg,
        conversationId: _currentConversationId!,
      );
    }

    _typingQueue.clear();
    _isTyping = false;

    try {
      final historyToSend = _messages
          .sublist(0, assistantIndex)
          .where((m) => m.content.isNotEmpty || m.attachments.isNotEmpty)
          .toList();
      await for (final chunk in _aiManager!.sendStream(
        historyToSend,
        systemPrompt: systemPromptOverride,
      )) {
        _typingQueue.add(chunk);

        if (!_isTyping) {
          _typeOutText(assistantIndex);
        }
      }

      while (_isTyping) {
        await Future.delayed(const Duration(milliseconds: 50));
      }

      if (!kIsWeb) {
        await _dbService.saveMessage(
          _messages[assistantIndex],
          conversationId: _currentConversationId!,
        );
      }
    } catch (e) {
      if (mounted) {
        final errorMsg = _messages[assistantIndex].copyWith(content: 'Lỗi: $e');

        setState(() {
          _messages[assistantIndex] = errorMsg;
        });

        if (!kIsWeb) {
          await _dbService.saveMessage(
            errorMsg,
            conversationId: _currentConversationId!,
          );
        }
      }
    }
  }

  // ============================================================
  // CASCADE REGENERATE
  // ============================================================

  Future<void> _cascadeRegenerate(int startIndex) async {
    int i = startIndex;

    while (i < _messages.length) {
      if (_messages[i].role == ChatRole.user) {
        if (i + 1 >= _messages.length ||
            _messages[i + 1].role == ChatRole.user) {
          final sysPrompt = await _promptService.buildSystemPrompt(
            _messages[i].content,
          );

          await _regenerateFrom(i, systemPromptOverride: sysPrompt);

          i += 2;
          continue;
        }
      }

      i++;
    }

    if (mounted) {
      setState(() => _sending = false);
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
        title: const Text('Xóa cuộc trò chuyện?'),
        content: const Text(
          'Toàn bộ tin nhắn trong cuộc trò chuyện này sẽ bị xóa vĩnh viễn.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Hủy'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Xóa'),
          ),
        ],
      ),
    );
    if (confirm != true || kIsWeb) return;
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

    while (_typingQueue.isNotEmpty) {
      final chunk = _typingQueue.removeAt(0);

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
    _scrollController.dispose();

    // Không gọi localAi.dispose() ở đây
    // vì nó dùng chung cho toàn app.

    super.dispose();
  }

  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(BuildContext context) {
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
          onSend: _send,
          enabled: !_sending,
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
                  tooltip: 'Danh sách hội thoại',
                  icon: const Icon(Icons.menu),
                  onPressed: () => Scaffold.of(context).openDrawer(),
                ),
              ),
        title: Text(currentTitle),
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(side: BorderSide.none),
        actions: [
          TextButton.icon(
            onPressed: _sending ? null : _openModelSelector,
            icon: const Icon(Icons.memory_rounded),
            label: Text(_aiMode == AiMode.auto ? 'Auto' : 'Manual'),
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
                  AppThemeMode.light => 'Light Mode',
                  AppThemeMode.dark => 'Dark Mode',
                  AppThemeMode.gray => 'Gray Mode',
                },
                icon: Icon(icon),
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
            tooltip: 'Xóa cuộc trò chuyện',
            icon: const Icon(Icons.delete_outline),
            onPressed: _messages.isEmpty ? null : _clearHistory,
          ),
          IconButton(
            tooltip: 'Settings',
            icon: const Icon(Icons.settings),
            onPressed: _openSettings,
          ),
        ],
      ),
      body: isDesktop
          ? Row(
              children: [
                SizedBox(width: 290, child: _buildConversationSidebar()),
                const VerticalDivider(width: 1),
                Expanded(child: chatBody),
              ],
            )
          : chatBody,
    );
  }
}
