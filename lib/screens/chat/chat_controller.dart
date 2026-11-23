import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../models/chat_message.dart';
import '../../services/ai_client.dart';
import 'chat_history_service.dart';

class ChatController extends ChangeNotifier {
  final AiClient _aiClient;
  final ChatHistoryService _historyService;

  ChatController({
    required AiClient aiClient,
    required ChatHistoryService historyService,
  }) : _aiClient = aiClient,
       _historyService = historyService;

  final List<ChatMessage> _messages = [];

  List<ChatMessage> get messages => List.unmodifiable(_messages);

  bool _isLoading = false;
  bool get isLoading => _isLoading;

  bool _isInitialized = false;
  bool get isInitialized => _isInitialized;

  String? _error;
  String? get error => _error;

  String _streamingContent = '';
  String get streamingContent => _streamingContent;

  StreamSubscription<String>? _streamSubscription;

  /// Khởi tạo và tải lịch sử hội thoại.
  Future<void> initialize() async {
    if (_isInitialized) return;

    try {
      _messages
        ..clear()
        ..addAll(await _historyService.getHistory());

      _isInitialized = true;
      _error = null;
    } catch (e) {
      _error = 'Không thể tải lịch sử hội thoại: $e';
    }

    notifyListeners();
  }

  /// Gửi tin nhắn đến AI.
  Future<void> sendMessage(String text, {String? systemPrompt}) async {
    final content = text.trim();

    if (content.isEmpty || _isLoading) return;

    _error = null;
    _isLoading = true;
    _streamingContent = '';

    final userMessage = ChatMessage(
      role: ChatRole.user,
      content: content,
      parentId: _messages.isNotEmpty ? _messages.last.id : null,
    );

    _messages.add(userMessage);
    notifyListeners();

    try {
      await _historyService.saveMessage(userMessage);

      final assistantBuffer = StringBuffer();

      await for (final chunk in _aiClient.sendStream(
        _messages,
        systemPrompt: systemPrompt,
      )) {
        if (chunk.isEmpty) continue;

        assistantBuffer.write(chunk);
        _streamingContent = assistantBuffer.toString();

        notifyListeners();
      }

      final response = assistantBuffer.toString();

      if (response.isNotEmpty) {
        final assistantMessage = ChatMessage(
          role: ChatRole.assistant,
          content: response,
          parentId: userMessage.id,
        );

        _messages.add(assistantMessage);

        await _historyService.saveMessage(assistantMessage);
      }
    } catch (e) {
      _error = 'Lỗi khi gửi tin nhắn: $e';
    } finally {
      _streamingContent = '';
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Xóa toàn bộ lịch sử hội thoại.
  Future<void> clearHistory() async {
    if (_isLoading) return;

    try {
      await _historyService.clearHistory();

      _messages.clear();
      _error = null;

      notifyListeners();
    } catch (e) {
      _error = 'Không thể xóa lịch sử: $e';
      notifyListeners();
    }
  }

  /// Hủy quá trình nhận dữ liệu từ AI.
  Future<void> cancelGeneration() async {
    await _streamSubscription?.cancel();
    _streamSubscription = null;

    _streamingContent = '';
    _isLoading = false;

    notifyListeners();
  }

  @override
  void dispose() {
    _streamSubscription?.cancel();
    super.dispose();
  }
}
