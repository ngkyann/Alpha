import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import '../models/chat_message.dart';
import '../services/settings_service.dart';
import '../widgets/composer.dart';
import '../widgets/message_bubble.dart';
import 'settings_screen.dart';
import '../services/database_service.dart';
import 'dart:async';
import '../services/atl_service.dart';
import '../services/orchestrator.dart';
import '../main.dart';
import '../services/ai_manager.dart';
import '../core/theme_manager.dart';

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
  late final Orchestrator _orchestrator;

  bool _isTyping = false;
  bool _sending = false;
  String? _apiKey;
  AiManager? _aiManager;

  String? _editingText;
  int? _editingIndex;

  @override
  void initState() {
    super.initState();
    // Dùng chung instance localAi từ main.dart
    _orchestrator = Orchestrator(localAi);

    _loadKey();
    _loadHistory();
    _autoCheckAtl();

    if (!kIsWeb) {
      localAi.initModelFromAssets().then((_) {
        if (mounted) setState(() {});
      });
    }
  }

  Future<void> _loadKey() async {
    final key = await _settings.getApiKey();

    if (!mounted) return;

    setState(() {
      _apiKey = key;

      if (key != null && key.isNotEmpty) {
        _aiManager = AiManager(apiKey: key);
      } else {
        _aiManager = null;
      }
    });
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

  Future<String> _buildSystemPrompt(String text) async {
    final atlData = await _atlService.getLocalAtl();
    final atlRules = (atlData['rules'] ?? '').toString();

    final appliedRules = <String>[];
    final tagMarkers = <String>[];

    // 1. Phân tích ATL
    if (localAi.isReady) {
      final appliedTags = await _orchestrator.analyzeInput(text);

      for (final tag in appliedTags) {
        tagMarkers.add('[$tag]');
      }
    } else {
      // Fallback: Regex khi AI Local chưa sẵn sàng
      final tagRegex = RegExp(r'\[([a-zA-Z0-9_:]+)\]');
      final matches = tagRegex.allMatches(text);

      for (final match in matches) {
        tagMarkers.add(match.group(0)!);
      }
    }

    // 2. Lấy các quy tắc ATL tương ứng
    final lines = atlRules.split('\n');

    for (final marker in tagMarkers) {
      for (final line in lines) {
        if (line.contains(marker) && line.contains(':')) {
          if (!appliedRules.contains(line.trim())) {
            appliedRules.add(line.trim());
          }
          break;
        }
      }
    }

    const formattingRules = '''
QUY TẮC ĐỊNH DẠNG VÀ TRÌNH BÀY:

1. NGUYÊN TẮC CHUNG
- Ưu tiên câu trả lời tự nhiên, rõ ràng, dễ đọc và đúng trọng tâm.
- Chọn cách trình bày phù hợp với nội dung, không áp dụng markdown một cách máy móc.
- Không lạm dụng tiêu đề, danh sách, chữ in đậm hoặc code block.

2. CODE VÀ CODE BLOCK
- Dùng inline code cho tên biến, hàm, class, API, đường dẫn, cú pháp và đoạn lệnh ngắn được nhắc đến trong câu văn.
- Dùng fenced code block cho code độc lập cần đọc, sao chép hoặc giữ nguyên định dạng.
- Luôn khai báo ngôn ngữ khi có thể xác định, ví dụ: dart, cpp, python, javascript, json, rust, golang, cs,...
- Không giới hạn số dòng của code block. Hãy căn cứ vào mục đích sử dụng và khả năng đọc.
- Không đặt code block bên trong câu văn.
- Không tự ý thay đổi code do người dùng cung cấp nếu nhiệm vụ không yêu cầu chỉnh sửa.

3. TERMINAL VÀ COMMAND
- Dùng inline code cho lệnh ngắn được nhắc đến trong lời giải thích.
- Dùng fenced code block với nhãn terminal cho nhóm lệnh mà người dùng cần sao chép và thực thi.
- Dùng bash, powershell hoặc ngôn ngữ shell tương ứng khi trình bày script thực sự.
- Không gộp code nguồn với lệnh biên dịch hoặc thực thi vào cùng một code block.
- Giữ thứ tự các lệnh và không tự ý bỏ tham số quan trọng.

4. VĂN BẢN VÀ DANH SÁCH
- Dùng đoạn văn cho giải thích thông thường.
- Dùng danh sách khi có nhiều ý độc lập hoặc các bước thực hiện.
- Có thể đặt code block trong một bước hướng dẫn nếu cần thiết để người đọc dễ theo dõi.
- Chỉ sử dụng bảng khi cần so sánh hoặc tổ chức dữ liệu.
- Tránh chia nội dung thành quá nhiều mục nhỏ.

5. TÍNH NHẤT QUÁN
- Không trộn lẫn code, terminal command và văn bản thông thường.
- Không tạo code block rỗng hoặc khai báo sai ngôn ngữ.
- Không đặt dấu Markdown thừa hoặc để code fence không được đóng.
- Không lặp lại cùng một thông tin ở nhiều định dạng.
- Khi không chắc chắn về định dạng, ưu tiên cách trình bày
  đơn giản và ít gây nhầm lẫn nhất.

5. PHONG CÁCH
- Trả lời tự nhiên, chuyên nghiệp và phù hợp với ngữ cảnh.
- Có thể thân thiện nhưng không gượng ép hoặc suồng sã.
- Giải thích đủ để người dùng hiểu và thực hiện được.
- Không giải thích lại những điều người dùng đã biết,
  trừ khi cần thiết để tránh hiểu nhầm.
''';

    // 4. Ghép System Prompt
    final atlSection = appliedRules.isNotEmpty
        ? '''
QUY TẮC ATL ĐƯỢC KÍCH HOẠT:
${appliedRules.map((e) => '- $e').join('\n')}

Hãy tuân thủ đầy đủ các quy tắc ATL trên.
'''
        : '';

    return '''
Bạn là một trợ lý AI hữu ích, chính xác và có khả năng giải quyết vấn đề.

$formattingRules

$atlSection
''';
  }

  Future<void> _send(String text) async {
    if (_apiKey == null || _aiManager == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Chưa có API key.')),
      );
      return;
    }

    setState(() => _sending = true);

    final systemPromptToSend = await _buildSystemPrompt(text);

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

        _editingText = null;
        _editingIndex = null;
      });

      await _regenerateFrom(startIndex,
          systemPromptOverride: systemPromptToSend);
      await _cascadeRegenerate(startIndex + 1);
      return;
    }

    // TRƯỜNG HỢP 2: GỬI TIN NHẮN MỚI
    final parentId = _messages.isNotEmpty ? _messages.last.id : null;
    final userMsg = ChatMessage(
      role: ChatRole.user,
      content: text,
      parentId: parentId,
    );

    setState(() {
      _messages.add(userMsg);
    });
    _scrollToBottom();

    if (!kIsWeb) {
      _dbService.saveMessage(userMsg);
    }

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
      _dbService.saveMessage(assistantMsg);
    }

    _typingQueue.clear();
    _isTyping = false;

    try {
      final historyToSend = _messages
          .sublist(0, assistantIndex)
          .where((m) => m.content.isNotEmpty)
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
          final sysPrompt = await _buildSystemPrompt(_messages[i].content);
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
    // Không gọi localAi.dispose() ở đây vì nó dùng chung cho toàn app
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
          if (!kIsWeb && !localAi.isReady)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16.0),
              child: Center(
                child: Text(
                  'Đang tải AI Local...',
                  style: TextStyle(fontSize: 12, color: Colors.grey),
                ),
              ),
            ),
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
