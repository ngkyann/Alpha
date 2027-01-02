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
  String get systemMode => 'Theo hệ thống';

  @override
  String get lightMode => 'Chế độ sáng';

  @override
  String get darkMode => 'Chế độ tối';

  @override
  String get grayMode => 'Chế độ xám';

  @override
  String get showApiKey => 'Hiện API key';

  @override
  String get hideApiKey => 'Ẩn API key';

  @override
  String get save => 'Lưu';

  @override
  String get apiKeySaved => 'Đã lưu API key.';

  @override
  String get atlVersion => 'Phiên bản ATL';

  @override
  String get loading => 'Đang tải...';

  @override
  String get alphaAiAssistant => 'Ứng dụng trợ lý AI';

  @override
  String get appVersion => 'Phiên bản ứng dụng';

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
  String modelLoadFailed(Object error) {
    return 'Không tải được danh sách model: $error';
  }

  @override
  String get modelNoCategory => 'Không có model trong nhóm này.';

  @override
  String get selectAiModel => 'Chọn model AI';

  @override
  String get reloadModels => 'Tải lại danh sách model';

  @override
  String get auto => 'Tự động';

  @override
  String get manual => 'Thủ công';

  @override
  String get localAi => 'Local';

  @override
  String modelsCount(Object count) {
    return '$count model';
  }

  @override
  String historyLoadFailed(Object error) {
    return 'Không thể tải lịch sử: $error';
  }

  @override
  String get atlUpdated => 'Đã tự động cập nhật bộ quy tắc ATL mới nhất!';

  @override
  String get thinking => 'Đang suy nghĩ...';

  @override
  String get stopGeneration => 'Dừng tạo phản hồi';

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
  String get copiedCommand => 'Đã sao chép lệnh';

  @override
  String get copiedCode => 'Đã sao chép code';

  @override
  String get code => 'CODE';

  @override
  String get terminal => 'TERMINAL';

  @override
  String get responseModel => 'Mô hình phản hồi';

  @override
  String get otherModelGroups => 'Nhóm model khác';

  @override
  String get addApiKeyToLoadModels =>
      'Thêm API key Gemini trong cài đặt để tải model.';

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
  String get deleteConversationPermanent =>
      'Toàn bộ tin nhắn trong cuộc trò chuyện này sẽ bị xóa vĩnh viễn.';

  @override
  String get geminiApiKeyRequiredShort =>
      'Chế độ tự động/thủ công cần ít nhất một API key.';

  @override
  String get modelCategoryTextOut => 'Mô hình phản hồi';

  @override
  String get modelCategoryImage => 'Tạo hình ảnh';

  @override
  String get modelCategoryVideo => 'Tạo video';

  @override
  String get modelCategoryAudio => 'Âm thanh';

  @override
  String get modelCategoryEmbedding => 'Nhúng';

  @override
  String get modelCategoryOther => 'Khác';

  @override
  String get shortcutPalette => 'Bảng lệnh – Tìm kiếm & hành động';

  @override
  String get shortcutFile => 'Tệp – Tải tệp lên';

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
  String get shortcutBranch => 'Nhánh – Rẽ nhánh từ prompt cuối';

  @override
  String get shortcutCompress => 'Nén – Nén ngữ cảnh';

  @override
  String get shortcutExport => 'Xuất – Xuất hội thoại JSON';

  @override
  String get shortcutStats => 'Thống kê – Phân tích model';

  @override
  String get shortcutSkills => 'Skills – Quản lý skills';

  @override
  String get apiKeysAndProviders => 'API Keys';

  @override
  String get addApiKey => 'Thêm API key';

  @override
  String get provider => 'Nhà cung cấp';

  @override
  String get keyLabel => 'Tên gợi nhớ';

  @override
  String get apiKey => 'API key';

  @override
  String get apiKeyHint => 'Dán API key vào đây';

  @override
  String get baseUrl => 'Base URL';

  @override
  String get baseUrlOptional => 'Base URL';

  @override
  String get baseUrlHint => 'https://api.example.com/v1';

  @override
  String get advancedOptional => 'Nâng cao';

  @override
  String get customModelsLabel => 'Model tùy chỉnh';

  @override
  String get customModelsHint => 'gemini-3.5-flash-lite, deepseek-chat';

  @override
  String get noUrlRequiredHint =>
      'Không cần nhập URL — Alpha tự dùng endpoint chính thức.';

  @override
  String autoDetectedProvider(Object provider) {
    return 'Tự nhận diện: $provider';
  }

  @override
  String get validateKey => 'Kiểm tra key';

  @override
  String keyValidModelsFound(Object count) {
    return 'Key hợp lệ • $count model chat khả dụng';
  }

  @override
  String keyValidationFailed(Object error) {
    return 'Kiểm tra thất bại: $error';
  }

  @override
  String get noApiKeysConfigured => 'Chưa cấu hình API key nào';

  @override
  String get noApiKeysSubtitle =>
      'Thêm key cho Google Gemini, ChatGPT, OpenRouter, Groq, DeepSeek hoặc bất kỳ API chuẩn OpenAI nào.';

  @override
  String activeKeysSummary(Object active, Object total) {
    return 'Đang bật $active/$total key';
  }

  @override
  String get editKey => 'Sửa key';

  @override
  String get deleteKey => 'Xóa key';

  @override
  String get moveUp => 'Tăng ưu tiên';

  @override
  String get moveDown => 'Giảm ưu tiên';

  @override
  String get rotationStrategy => 'Chiến lược xoay key & model';

  @override
  String get strategySmartFallback => 'Fallback thông minh';

  @override
  String get strategySmartFallbackDesc =>
      'Giữ route tốt nhất; lỗi thì xoay key rồi đổi model.';

  @override
  String get strategyRoundRobin => 'Xoay đều';

  @override
  String get strategyRoundRobinDesc =>
      'Chia đều lượt gửi qua các key đang bật.';

  @override
  String get strategyPriorityOrder => 'Theo thứ tự ưu tiên';

  @override
  String get strategyPriorityOrderDesc =>
      'Thử tuần tự theo danh sách key từ trên xuống.';

  @override
  String get conciseSystemPrompt => 'System prompt ngắn gọn';

  @override
  String get conciseSystemPromptDesc =>
      'Rút gọn chỉ dẫn hệ thống để tiết kiệm token.';

  @override
  String get searchModelsHint => 'Tìm model theo tên hoặc nhà cung cấp...';

  @override
  String get filterAll => 'Tất cả';

  @override
  String get filterFree => 'Miễn phí';

  @override
  String get filterVision => 'Nhìn ảnh';

  @override
  String get filterReasoning => 'Suy luận';

  @override
  String get allProviders => 'Tất cả nhà cung cấp';

  @override
  String get testSingleModel => 'Thử model này';

  @override
  String modelTestSuccess(Object model) {
    return '$model phản hồi thành công.';
  }

  @override
  String modelTestUnavailable(Object model) {
    return '$model không khả dụng hoặc không được hỗ trợ.';
  }

  @override
  String modelTestUncertain(Object model) {
    return '$model chưa phản hồi kịp.';
  }

  @override
  String get freeBadge => 'MIỄN PHÍ';

  @override
  String get visionBadge => 'ẢNH';

  @override
  String get reasoningBadge => 'SUY LUẬN';

  @override
  String get noModelsMatchingFilter =>
      'Không có model chat nào khớp bộ lọc hiện tại.';

  @override
  String get emptyWelcomeTitle => 'Alpha có thể giúp gì?';

  @override
  String get emptyWelcomeSubtitle => 'Đa nhà cung cấp • lọc model 0-token.';

  @override
  String get addKeyToStart => 'Thêm API key';

  @override
  String get useLocalAi => 'Dùng AI cục bộ';

  @override
  String get scrollToBottom => 'Cuộn xuống cuối';

  @override
  String get regenerate => 'Tạo lại';

  @override
  String get retry => 'Thử lại';

  @override
  String get thinkingProcess => 'Quá trình suy luận';

  @override
  String switchedRouteNotice(Object route) {
    return 'Đã xoay sang $route do giới hạn tạm thời';
  }

  @override
  String get composerDesktopHint => 'Enter để gửi • Shift+Enter xuống dòng';

  @override
  String get today => 'Hôm nay';

  @override
  String get last7Days => '7 ngày qua';

  @override
  String get older => 'Cũ hơn';

  @override
  String get apiKeyAndUrlRequired =>
      'Vui lòng nhập API key và Base URL hợp lệ.';
}
