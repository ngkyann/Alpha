import '../../models/chat_message.dart';
import '../../models/conversation.dart';
import '../../services/database_service.dart';

class ChatHistoryService {
  final DatabaseService _databaseService;

  ChatHistoryService({required DatabaseService databaseService})
    : _databaseService = databaseService;

  // ============================================================
  // CONVERSATION
  // ============================================================

  /// Tạo cuộc trò chuyện mới.
  Future<Conversation> createConversation({
    String title = 'Cuộc trò chuyện mới',
  }) {
    return _databaseService.createConversation(title: title);
  }

  /// Lấy danh sách cuộc trò chuyện.
  Future<List<Conversation>> getConversations({bool includeArchived = false}) {
    return _databaseService.getConversations(includeArchived: includeArchived);
  }

  /// Lấy thông tin cuộc trò chuyện.
  Future<Conversation?> getConversation(String id) {
    return _databaseService.getConversation(id);
  }

  /// Đổi tên cuộc trò chuyện.
  Future<void> renameConversation(String id, String title) {
    return _databaseService.renameConversation(id, title);
  }

  /// Lưu trữ hoặc khôi phục cuộc trò chuyện.
  Future<void> setArchived(String id, bool archived) {
    return _databaseService.setConversationArchived(id, archived);
  }

  /// Ghim hoặc bỏ ghim cuộc trò chuyện.
  Future<void> setPinned(String id, bool pinned) {
    return _databaseService.setConversationPinned(id, pinned);
  }

  /// Xóa cuộc trò chuyện.
  Future<void> deleteConversation(String id) {
    return _databaseService.deleteConversation(id);
  }

  // ============================================================
  // MESSAGE HISTORY
  // ============================================================

  /// Lấy lịch sử của một cuộc trò chuyện.
  ///
  /// Nếu không truyền ID, lấy toàn bộ tin nhắn để tương thích
  /// với phiên bản cũ.
  Future<List<ChatMessage>> getHistory({String? conversationId}) async {
    if (conversationId == null) {
      return _databaseService.getAllMessages();
    }

    return _databaseService.getMessages(conversationId);
  }

  /// Lưu một tin nhắn.
  Future<void> saveMessage(
    ChatMessage message, {
    String conversationId = DatabaseService.legacyConversationId,
  }) {
    return _databaseService.saveMessage(
      message,
      conversationId: conversationId,
    );
  }

  /// Lưu nhiều tin nhắn.
  Future<void> saveMessages(
    List<ChatMessage> messages, {
    String conversationId = DatabaseService.legacyConversationId,
  }) async {
    for (final message in messages) {
      await saveMessage(message, conversationId: conversationId);
    }
  }

  /// Xóa toàn bộ lịch sử.
  Future<void> clearHistory() {
    return _databaseService.clearAll();
  }

  /// Lấy tin nhắn theo ID.
  Future<ChatMessage?> getMessageById(
    String id, {
    String? conversationId,
  }) async {
    final messages = await getHistory(conversationId: conversationId);

    for (final message in messages) {
      if (message.id == id) return message;
    }

    return null;
  }

  /// Lấy các tin nhắn con dựa trên parentId.
  Future<List<ChatMessage>> getChildMessages(
    String parentId, {
    String? conversationId,
  }) async {
    final messages = await getHistory(conversationId: conversationId);

    return messages.where((message) => message.parentId == parentId).toList();
  }
}
