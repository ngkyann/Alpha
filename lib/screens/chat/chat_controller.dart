import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../models/chat_message.dart';
import '../../services/ai_client.dart';
import '../../services/chat_history_service.dart';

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

  StreamIterator<String>? _streamIterator;
  Future<void>? _initializationFuture;
  bool _disposed = false;
  bool _cancelRequested = false;

  void _notifySafely() {
    if (!_disposed) notifyListeners();
  }

  Future<void> initialize() {
    if (_disposed || _isInitialized) return Future<void>.value();
    return _initializationFuture ??= _initialize();
  }

  Future<void> _initialize() async {
    try {
      final history = await _historyService.getHistory();
      if (_disposed) return;
      _messages
        ..clear()
        ..addAll(history);
      _isInitialized = true;
      _error = null;
    } catch (error) {
      if (!_disposed) _error = 'Không thể tải lịch sử hội thoại: $error';
    } finally {
      _initializationFuture = null;
      _notifySafely();
    }
  }

  Future<void> sendMessage(String text, {String? systemPrompt}) async {
    final content = text.trim();
    if (_disposed || content.isEmpty || _isLoading) return;

    _error = null;
    _isLoading = true;
    _cancelRequested = false;
    _streamingContent = '';

    final userMessage = ChatMessage(
      role: ChatRole.user,
      content: content,
      parentId: _messages.isNotEmpty ? _messages.last.id : null,
    );
    _messages.add(userMessage);
    _notifySafely();

    final assistantBuffer = StringBuffer();
    StreamIterator<String>? iterator;

    try {
      await _historyService.saveMessage(userMessage);
      if (_disposed || _cancelRequested) return;

      iterator = StreamIterator<String>(
        _aiClient.sendStream(_messages, systemPrompt: systemPrompt),
      );
      _streamIterator = iterator;

      while (await iterator.moveNext()) {
        if (_disposed || _cancelRequested) break;
        final chunk = iterator.current;
        if (chunk.isEmpty) continue;
        assistantBuffer.write(chunk);
        _streamingContent = assistantBuffer.toString();
        _notifySafely();
      }

      // Keep already-generated partial text when the user stops generation.
      final response = assistantBuffer.toString();
      if (response.isNotEmpty && !_disposed) {
        final assistantMessage = ChatMessage(
          role: ChatRole.assistant,
          content: response,
          parentId: userMessage.id,
        );
        _messages.add(assistantMessage);
        await _historyService.saveMessage(assistantMessage);
      }
    } catch (error) {
      if (!_disposed && !_cancelRequested) {
        _error = 'Lỗi khi gửi tin nhắn: $error';
      }
    } finally {
      if (iterator != null) {
        try {
          await iterator.cancel();
        } catch (cancelError) {
          debugPrint(
            '[ChatController] Stream cancellation failed: $cancelError',
          );
        }
      }
      if (identical(_streamIterator, iterator)) _streamIterator = null;
      _streamingContent = '';
      _isLoading = false;
      _notifySafely();
    }
  }

  Future<void> clearHistory() async {
    if (_disposed || _isLoading) return;
    try {
      await _historyService.clearHistory();
      if (_disposed) return;
      _messages.clear();
      _error = null;
    } catch (error) {
      if (!_disposed) _error = 'Không thể xóa lịch sử: $error';
    }
    _notifySafely();
  }

  /// Cancels the active stream subscription, not merely the visible loading
  /// state. The in-flight send owns final state cleanup in its finally block.
  Future<void> cancelGeneration() async {
    if (_disposed || !_isLoading) return;
    _cancelRequested = true;
    final iterator = _streamIterator;
    _streamIterator = null;
    if (iterator != null) await iterator.cancel();
  }

  @override
  void dispose() {
    _disposed = true;
    final iterator = _streamIterator;
    _streamIterator = null;
    if (iterator != null) {
      unawaited(iterator.cancel());
    }
    super.dispose();
  }
}
