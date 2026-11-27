// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Vietnamese (`vi`).
class AppLocalizationsVi extends AppLocalizations {
  AppLocalizationsVi([String locale = 'vi']) : super(locale);

  @override
  String get settings => 'Cài đặt';

  @override
  String get language => 'Ngôn ngữ';

  @override
  String get vietnamese => 'Tiếng Việt';

  @override
  String get english => 'English';

  @override
  String get appearance => 'Giao diện';

  @override
  String get theme => 'Chủ đề';

  @override
  String get lightMode => 'Chế độ sáng';

  @override
  String get darkMode => 'Chế độ tối';

  @override
  String get grayMode => 'Chế độ xám';

  @override
  String get changeTheme => 'Thay đổi giao diện';

  @override
  String get geminiApiKey => 'Gemini API Key';

  @override
  String get apiKeyNotSet => 'Chưa thiết lập API Key';

  @override
  String get showApiKey => 'Hiện API Key';

  @override
  String get hideApiKey => 'Ẩn API Key';

  @override
  String get save => 'Lưu';

  @override
  String get editApiKey => 'Chỉnh sửa API Key';

  @override
  String get apiKeySaved => 'Đã lưu API Key.';

  @override
  String get atlVersion => 'Phiên bản ATL';

  @override
  String get loading => 'Đang tải...';

  @override
  String get updateAtl => 'Cập nhật ATL';

  @override
  String get alphaAiAssistant => 'Ứng dụng trợ lý AI';

  @override
  String get appVersion => 'Phiên bản ứng dụng';

  @override
  String get systemInformation => 'Thông tin hệ thống';

  @override
  String get keyboardShortcuts => 'Phím tắt';

  @override
  String get function => 'Chức năng';

  @override
  String get shortcut => 'Phím tắt';

  @override
  String get editShortcut => 'Chỉnh sửa phím tắt';

  @override
  String get fixedShortcut => 'Phím tắt cố định';

  @override
  String get invalidShortcut =>
      'Dùng tối đa một phím bổ trợ + một phím chức năng.';

  @override
  String get duplicateShortcut => 'Tổ hợp phím này đã được sử dụng.';

  @override
  String get pressShortcut => 'Nhấn tổ hợp phím...';

  @override
  String get shortcutInstruction =>
      'Nhấn một phím hoặc tổ hợp gồm phím bổ trợ và một phím khác.';

  @override
  String get cancel => 'Hủy';

  @override
  String get apply => 'Áp dụng';

  @override
  String get close => 'Đóng';

  @override
  String get chatList => 'Danh sách hội thoại';

  @override
  String get newConversation => 'Cuộc trò chuyện mới';

  @override
  String get createNewConversation => 'Tạo cuộc trò chuyện mới';

  @override
  String get deleteConversation => 'Xóa cuộc trò chuyện';

  @override
  String get deleteConversationTitle => 'Xóa cuộc trò chuyện?';

  @override
  String get deleteConversationContent =>
      'Cuộc trò chuyện và các tin nhắn sẽ bị xóa.';

  @override
  String get delete => 'Xóa';

  @override
  String get renameConversation => 'Đổi tên cuộc trò chuyện';

  @override
  String get conversationName => 'Tên cuộc trò chuyện';

  @override
  String get rename => 'Đổi tên';

  @override
  String get pin => 'Ghim';

  @override
  String get unpin => 'Bỏ ghim';

  @override
  String get archive => 'Lưu trữ';

  @override
  String get unarchive => 'Khôi phục';

  @override
  String get options => 'Tùy chọn';

  @override
  String get closeSidebar => 'Đóng thanh bên';

  @override
  String get searchConversations => 'Tìm cuộc trò chuyện';

  @override
  String get recent => 'Gần đây';

  @override
  String get saved => 'Đã lưu';

  @override
  String get noConversations => 'Chưa có cuộc trò chuyện';

  @override
  String get messageSearch => 'Tìm tin nhắn trong cuộc trò chuyện';

  @override
  String get messageSearchHint => 'Nhập nội dung cần tìm...';

  @override
  String get noMessagesFound => 'Không tìm thấy tin nhắn.';

  @override
  String get addAttachment => 'Đính kèm tệp';

  @override
  String get removeAttachment => 'Bỏ tệp';

  @override
  String get messagePlaceholder => 'Nhắn tin cho Alpha...';

  @override
  String get stop => 'Dừng';

  @override
  String get send => 'Gửi';

  @override
  String get copy => 'Sao chép';

  @override
  String get copied => 'Đã sao chép';

  @override
  String get edit => 'Chỉnh sửa';

  @override
  String get download => 'Tải xuống';

  @override
  String get downloadAttachmentTitle => 'Lưu tệp đính kèm';

  @override
  String fileNotFound(Object name) {
    return 'Không tìm thấy tệp: $name';
  }

  @override
  String fileSaved(Object name) {
    return 'Đã lưu tệp: $name';
  }

  @override
  String fileLoadFailed(Object error) {
    return 'Không thể tải tệp: $error';
  }

  @override
  String get enterApiKeyFirst => 'Vui lòng nhập Gemini API Key trong Cài đặt.';

  @override
  String modelLoadFailed(Object error) {
    return 'Không tải được danh sách model: $error';
  }

  @override
  String get modelNoCategory => 'Không có model trong nhóm này.';

  @override
  String get selectAiModel => 'Chọn AI Model';

  @override
  String get reloadModels => 'Tải lại danh sách model';

  @override
  String get selectModel => 'Chọn model';

  @override
  String get auto => 'Tự động';

  @override
  String get manual => 'Thủ công';

  @override
  String get localAi => 'AI nội bộ';

  @override
  String get autoDescription => 'Tự động chuyển model khi gặp lỗi phù hợp.';

  @override
  String get manualDescription => 'Sử dụng model Text-out do bạn lựa chọn.';

  @override
  String get localAiDescription => 'Sử dụng model GGUF nội bộ trên thiết bị.';

  @override
  String get modelTextOut => 'Văn bản';

  @override
  String get modelImage => 'Hình ảnh';

  @override
  String get modelVideo => 'Video';

  @override
  String get modelAudio => 'Âm thanh';

  @override
  String get modelEmbedding => 'Nhúng';

  @override
  String get modelOther => 'Khác';

  @override
  String get modelAvailable => 'Khả dụng';

  @override
  String get modelUnavailable => 'Không khả dụng';

  @override
  String get modelNotTested => 'Chưa kiểm tra';

  @override
  String get noModelsInCategory => 'Không có model trong nhóm này.';

  @override
  String get noTextModels =>
      'Không có model Text-out nào đã kiểm tra và khả dụng.';

  @override
  String get selectTextModel => 'Chọn model Text-out';

  @override
  String get textOutChat => 'TEXT-OUT / CHAT';

  @override
  String modelsCount(Object count) {
    return '$count model';
  }

  @override
  String get retryModelList => 'Thử tải lại danh sách model';

  @override
  String get modelListLoading => 'Đang tải danh sách model...';

  @override
  String get aiNotInitialized => 'Chưa khởi tạo được AI.';

  @override
  String get geminiApiKeyRequired =>
      'Chế độ Tự động/Thủ công cần Gemini API Key.';

  @override
  String sendMessageFailed(Object error) {
    return 'Không thể gửi tin nhắn: $error';
  }

  @override
  String historyLoadFailed(Object error) {
    return 'Không thể tải lịch sử: $error';
  }

  @override
  String get atlUpdated => 'Đã tự động cập nhật bộ quy tắc ATL mới nhất!';

  @override
  String get atlUpdateNone => 'Không có bản cập nhật mới.';

  @override
  String atlUpdateFailed(Object error) {
    return 'Cập nhật ATL thất bại: $error';
  }

  @override
  String clearConversationFailed(Object error) {
    return 'Không thể xóa cuộc trò chuyện: $error';
  }

  @override
  String get conversationCreated => 'Đã tạo cuộc trò chuyện mới';

  @override
  String get thinking => 'Đang suy nghĩ...';

  @override
  String get stopGeneration => 'Dừng tạo phản hồi';

  @override
  String get modelCooldown => 'Tất cả model AI đang trong thời gian tạm ngưng.';

  @override
  String get noModelsConfigured => 'Chưa cấu hình model AI.';

  @override
  String get localAiUnavailable => 'AI nội bộ không khả dụng.';

  @override
  String get warningFileRead => 'Cảnh báo khi đọc tệp';

  @override
  String get cannotExtractFile => 'Không thể trích xuất nội dung tệp';

  @override
  String get unknownSize => 'Dung lượng không rõ';

  @override
  String get alphaDisclaimer =>
      'Alpha có thể mắc lỗi. Hãy kiểm tra thông tin quan trọng.';

  @override
  String get pinned => 'Đã ghim';

  @override
  String get archived => 'Đã lưu trữ';

  @override
  String get noConversationSearchResult => 'Không tìm thấy cuộc trò chuyện.';

  @override
  String get noArchivedConversations => 'Chưa có cuộc trò chuyện được lưu trữ.';

  @override
  String get atlNeverLoaded => 'Chưa có (chưa từng tải)';

  @override
  String get copiedCommand => 'Đã sao chép lệnh';

  @override
  String get copiedCode => 'Đã sao chép code';

  @override
  String get code => 'CODE';

  @override
  String get terminal => 'TERMINAL';

  @override
  String get modeSelection => 'Chế độ sử dụng';

  @override
  String get responseModel => 'Mô hình phản hồi';

  @override
  String get otherModelGroups => 'Nhóm model khác';

  @override
  String get addApiKeyToLoadModels =>
      'Thêm Gemini API Key trong Cài đặt để tải model.';

  @override
  String get noAvailableModelsRetry =>
      'Chưa có model khả dụng. Nhấn nút tải lại để thử lại.';

  @override
  String localModelReady(Object model) {
    return '$model • Sẵn sàng trên thiết bị';
  }

  @override
  String get localModelNotInitialized => 'Model chưa khởi tạo thành công';

  @override
  String get localModelPreparing => 'Đang chuẩn bị model trên thiết bị...';

  @override
  String get localModelLoading => 'Model Local đang tải hoặc chưa sẵn sàng.';

  @override
  String localModelLoadFailed(Object detail) {
    return 'Không thể tải model Local: $detail';
  }

  @override
  String get keyboardShortcutsTitle => 'Phím tắt';

  @override
  String get noAvailableApiKey =>
      'Nhập API key ở Cài đặt, sau đó bắt đầu chat.';

  @override
  String get oldConversation => 'Cuộc trò chuyện cũ';

  @override
  String get noAvailableApiKeyChat =>
      'Nhập API key ở Cài đặt, sau đó bắt đầu trò chuyện.';

  @override
  String get deleteConversationPermanent =>
      'Toàn bộ tin nhắn trong cuộc trò chuyện này sẽ bị xóa vĩnh viễn.';

  @override
  String generationError(Object error) {
    return 'Lỗi: $error';
  }

  @override
  String get localModelLoadingOrUnavailable =>
      'Model Local đang tải hoặc chưa sẵn sàng.';

  @override
  String localModelLoadFailedDetail(Object detail) {
    return 'Không thể tải model Local: $detail';
  }

  @override
  String get geminiApiKeyRequiredShort =>
      'Chế độ Tự động/Thủ công cần Gemini API Key.';

  @override
  String get modelStatusAvailable => 'Khả dụng';

  @override
  String get modelStatusUnavailable => 'Không khả dụng';

  @override
  String get modelStatusNotTested => 'Chưa kiểm tra / lỗi tạm thời';

  @override
  String get modelCategoryTextOut => 'Mô hình phản hồi';

  @override
  String get modelCategoryImage => 'Tạo hình ảnh';

  @override
  String get modelCategoryVideo => 'Tạo video';

  @override
  String get modelCategoryAudio => 'Âm thanh / Trực tiếp';

  @override
  String get modelCategoryEmbedding => 'Nhúng';

  @override
  String get modelCategoryOther => 'Khác / Chuyên biệt';

  @override
  String get shortcutFind => 'Tìm – Thêm tệp';

  @override
  String get shortcutSearch => 'Tìm kiếm – Tìm tin nhắn';

  @override
  String get shortcutNew => 'Mới – Cuộc trò chuyện mới';

  @override
  String get shortcutDelete => 'Xóa – Xóa cuộc trò chuyện';

  @override
  String get shortcutSidebar => 'Thanh bên – Mở/đóng thanh bên';

  @override
  String get shortcutKeymap => 'Phím tắt – Danh sách phím tắt';

  @override
  String get shortcutStop => 'Dừng tạo phản hồi';

  @override
  String modelCooldownRemaining(Object model, Object seconds) {
    return '$model: còn $seconds giây';
  }

  @override
  String get oldConversationTitle => 'Cuộc trò chuyện mới';
}
