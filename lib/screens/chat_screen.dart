import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import '../models/chat_message.dart';
import '../services/googleai_client.dart';
import '../services/settings_service.dart';
import '../widgets/composer.dart';
import '../widgets/message_bubble.dart';
import 'settings_screen.dart';
import '../services/database_service.dart';
import 'dart:async';
import '../services/atl_service.dart';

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
  final List<String> _typingQueue = [];
  final _atlService = AtlService();

  bool _isTyping = false;
  bool _sending = false;
  String? _apiKey;
  GoogleAiClient? _aiClient;

  String? _editingText;
  int? _editingIndex;

  @override
  void initState() {
    super.initState();
    _loadKey();
    _loadHistory();
    _autoCheckAtl();
  }

  Future<void> _loadKey() async {
    final key = await _settings.getApiKey();
    if (mounted) {
      setState(() {
        _apiKey = key;
        if (key != null && key.isNotEmpty) {
          _aiClient = GoogleAiClient(apiKey: key);
        }
      });
    }
  }

  Future<void> _loadHistory() async {
    if (kIsWeb) return;
    final savedMessages = await _dbService.getAllMessages();
    if (savedMessages.isNotEmpty && mounted) {
      setState(() {
        _messages.addAll(savedMessages);
      });
      _scrollToBottom();
    }
  }

  Future<void> _openSettings() async {
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => const SettingsScreen()),
    );
    if (saved == true) await _loadKey();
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

  void _handleEditMessage(int index) {
    final msg = _messages[index];
    setState(() {
      _editingText = msg.content;
      _editingIndex = index;
    });
  }

  Future<void> _send(String text) async {
    if (_apiKey == null || _aiClient == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Chưa có API key.')),
      );
      return;
    }

    // --- BẮT ĐẦU XỬ LÝ ATL (LOOKUP TABLE) ---
    String systemPromptToSend = '';
    final atlData = await _atlService.getLocalAtl();
    final atlRules = atlData['rules'] ?? '';

    if (atlRules.isNotEmpty) {
      // Regex tìm các tag dạng [tên_tag], ví dụ [result], [list], [file:csv]
      final tagRegex = RegExp(r'\[([a-zA-Z0-9_:]+)\]');
      final matches = tagRegex.allMatches(text);

      final appliedRules = <String>[];
      for (final match in matches) {
        final fullTag = match.group(0)!; // ví dụ: [result]

        // Tìm trong file RULES.md xem có dòng nào chứa tag này không
        final lines = atlRules.split('\n');
        for (final line in lines) {
          if (line.contains(fullTag) && line.contains(':')) {
            // Lấy phần giải thích (sau dấu : )
            appliedRules.add(line.trim());
            break;
          }
        }
      }

      if (appliedRules.isNotEmpty) {
        systemPromptToSend = '''
Bạn là AI tuân thủ hệ thống ATL (AI Tag Language).
Người dùng đã sử dụng các tag sau trong câu lệnh:
${appliedRules.map((e) => '- $e').join('\n')}

Hãy THỰC HIỆN ĐÚNG các quy tắc này khi trả lời (ví dụ: nếu có [result] thì chỉ trả kết quả, không giải thích).
''';
      }
    }
    // --- KẾT THÚC XỬ LÝ ATL ---

    // TRƯỜNG HỢP 1: ĐANG SỬA TIN NHẮN CŨ
    if (_editingIndex != null) {
      final startIndex = _editingIndex!;

      setState(() {
        _messages[startIndex] = _messages[startIndex].copyWith(content: text);

        if (startIndex + 1 < _messages.length &&
            _messages[startIndex + 1].role == ChatRole.assistant) {
          _messages.removeAt(startIndex + 1);
        }

        for (int i = startIndex + 1; i < _messages.length; i++) {
          if (_messages[i].role == ChatRole.assistant) {
            _messages.removeAt(i);
            i--;
          }
        }

        _sending = true;
        _editingText = null;
        _editingIndex = null;
      });

      // Gọi API sinh lại, truyền theo system prompt
      await _regenerateFrom(startIndex,
          systemPromptOverride: systemPromptToSend);

      // Cập nhật dây chuyền cho các prompt bên dưới
      await _cascadeRegenerate(startIndex + 1);
      return;
    }

    // TRƯỜNG HỢP 2: GỬI TIN NHẮN MỚI
    final parentId = _messages.isNotEmpty ? _messages.last.id : null;
    final userMsg = ChatMessage(
      role: ChatRole.user,
      content: text, // UI hiển thị text gốc (có chứa [result])
      parentId: parentId,
    );

    setState(() {
      _messages.add(userMsg);
      _sending = true;
    });
    _scrollToBottom();

    if (!kIsWeb) {
      await _dbService.saveMessage(userMsg);
    }

    // Gọi API sinh câu trả lời, truyền system prompt
    await _regenerateFrom(_messages.length - 1,
        systemPromptOverride: systemPromptToSend);

    if (mounted) setState(() => _sending = false);
  }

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

  Future<void> _regenerateFrom(int userIndex,
      {String? systemPromptOverride}) async {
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

    if (!kIsWeb) {
      await _dbService.saveMessage(assistantMsg);
    }

    _typingQueue.clear();
    _isTyping = false;

    try {
      final historyToSend = _messages
          .sublist(0, assistantIndex)
          .where((m) => m.content.isNotEmpty)
          .toList();

      // Truyền systemPrompt vào client
      await for (final chunk in _aiClient!.sendStream(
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
        await _dbService.saveMessage(_messages[assistantIndex]);
      }
    } catch (e) {
      if (mounted) {
        final errorMsg = _messages[assistantIndex].copyWith(content: 'Lỗi: $e');
        setState(() {
          _messages[assistantIndex] = errorMsg;
        });
        if (!kIsWeb) await _dbService.saveMessage(errorMsg);
      }
    }
  }

  Future<void> _cascadeRegenerate(int startIndex) async {
    int i = startIndex;

    while (i < _messages.length) {
      if (_messages[i].role == ChatRole.user) {
        if (i + 1 >= _messages.length ||
            _messages[i + 1].role == ChatRole.user) {
          // Lấy lại system prompt cho các câu bị cascade (nếu có tag)
          String sysPrompt = '';
          final atlData = await _atlService.getLocalAtl();
          final atlRules = atlData['rules'] ?? '';
          final tagRegex = RegExp(r'\[([a-zA-Z0-9_:]+)\]');
          final matches = tagRegex.allMatches(_messages[i].content);
          final appliedRules = <String>[];
          for (final match in matches) {
            final fullTag = match.group(0)!;
            final lines = atlRules.split('\n');
            for (final line in lines) {
              if (line.contains(fullTag) && line.contains(':')) {
                appliedRules.add(line.trim());
                break;
              }
            }
          }
          if (appliedRules.isNotEmpty) {
            sysPrompt =
                'Bạn là AI tuân thủ ATL. Áp dụng luật:\n${appliedRules.join('\n')}';
          }

          await _regenerateFrom(i, systemPromptOverride: sysPrompt);
          i += 2;
          continue;
        }
      }
      i++;
    }

    if (mounted) setState(() => _sending = false);
  }

  Future<void> _clearHistory() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Xóa lịch sử?'),
        content: const Text('Toàn bộ cuộc trò chuyện sẽ bị xóa vĩnh viễn.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Hủy')),
          TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Xóa')),
        ],
      ),
    );

    if (confirm == true) {
      if (!kIsWeb) {
        await _dbService.clearAll();
      }
      setState(() => _messages.clear());
    }
  }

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

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isWaitingFirstChunk = _sending &&
        _messages.isNotEmpty &&
        _messages.last.role == ChatRole.assistant &&
        _messages.last.content.isEmpty;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Alpha_AI'),
        actions: [
          IconButton(
            tooltip: 'Xóa lịch sử',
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
      body: Column(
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
                              vertical: 12, horizontal: 16),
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
                          onEdit: (msg.role == ChatRole.user &&
                                  !_sending &&
                                  _editingIndex == null)
                              ? () => _handleEditMessage(i)
                              : null,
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
      ),
    );
  }
}
