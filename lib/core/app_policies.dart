import 'package:flutter/material.dart';
import 'package:flutter_smooth_markdown/flutter_smooth_markdown.dart';

/// Bilingual Privacy Policy, Terms of Use, and Security Governance for Alpha.
enum AppPolicyDocument { privacy, terms, security }

abstract final class AppPolicies {
  static String title(AppPolicyDocument doc, {required bool isVi}) =>
      switch (doc) {
        AppPolicyDocument.privacy =>
          isVi ? 'Chính sách quyền riêng tư' : 'Privacy Policy',
        AppPolicyDocument.terms =>
          isVi ? 'Điều khoản sử dụng & bản quyền' : 'Terms of Use & License',
        AppPolicyDocument.security =>
          isVi ? 'Chính sách bảo mật & BYOK' : 'Security & BYOK Policy',
      };

  static String summary(AppPolicyDocument doc, {required bool isVi}) =>
      switch (doc) {
        AppPolicyDocument.privacy =>
          isVi
              ? 'Lưu trữ cục bộ 100%, không máy chủ trung gian và toàn quyền xóa dữ liệu.'
              : '100% local-first storage, zero telemetry servers, and full user control.',
        AppPolicyDocument.terms =>
          isVi
              ? 'Phần mềm mã nguồn đóng (Closed-Source), quyền sử dụng và trách nhiệm BYOK.'
              : 'Closed-source proprietary terms, permitted usage, and BYOK responsibility.',
        AppPolicyDocument.security =>
          isVi
              ? 'Phân tách 2 ngăn key, bảo vệ token cục bộ và kiểm tra model an toàn.'
              : 'Two-slot key separation, local API token security, and safe discovery.',
      };

  static String content(AppPolicyDocument doc, {required bool isVi}) {
    switch (doc) {
      case AppPolicyDocument.privacy:
        return isVi
            ? '''
# Chính sách quyền riêng tư — Alpha

### 1. Kiến trúc lưu trữ 100% trên thiết bị
Toàn bộ API key, lịch sử hội thoại SQLite, các nhánh rẽ hội thoại, bản tóm tắt ngữ cảnh đã nén, ký ức bộ nhớ dài hạn, đồ thị thực thể liên kết, bảng thống kê hiệu năng/chi phí và các tệp kỹ năng `SKILL.md` đều được lưu trực tiếp trong bộ nhớ cục bộ trên thiết bị của bạn. Ứng dụng không bắt buộc tạo tài khoản đám mây để hoạt động.

### 2. Không máy chủ thu thập hay theo dõi
Alpha hoạt động như một phần mềm khách độc lập. Nhà phát triển **không** vận hành máy chủ trung gian, không ghi nhật ký nội dung trò chuyện, không chèn SDK theo dõi quảng cáo, không thu thập dữ liệu sử dụng và không tiếp cận hay sao lưu API key của bạn ra bên ngoài thiết bị.

### 3. Truyền dữ liệu trực tiếp tới nhà cung cấp AI
Khi bạn gửi tin nhắn, đính kèm tài liệu hoặc làm mới danh sách model qua chuẩn `GET /models`, ứng dụng thiết lập kết nối trực tiếp tới máy chủ chính thức của nhà cung cấp do bạn tự cấu hình (Google Gemini, OpenAI, OpenRouter, NVIDIA NIM, Groq, DeepSeek, Anthropic, Cerebras...) hoặc máy chủ Ollama / Local do bạn tự chạy.

### 4. Tệp đính kèm, bộ nhớ AI & Auto-Recall
- Các tệp bạn tải lên (PDF, Word, Excel, PowerPoint, mã nguồn, văn bản) được trích xuất nội dung ngay trên thiết bị trước khi gửi kèm prompt.
- Bộ nhớ AI và Auto-Recall chỉ tự động truy xuất dữ liệu nằm trong cơ sở dữ liệu cục bộ của bạn để tăng độ chính xác khi trò chuyện.
- Dữ liệu sau khi gửi qua API tuân theo chính sách quyền riêng tư và chính sách lưu giữ của từng nhà cung cấp AI mà bạn lựa chọn (ví dụ gói miễn phí công khai so với gói trả phí).

### 5. Quyền kiểm soát, sao lưu & xóa vĩnh viễn
Bạn giữ toàn quyền kiểm soát đối với mọi dữ liệu trên máy: bật/tắt tức thời từng API key, xuất toàn bộ lịch sử hội thoại sang tệp `.json` để tự chuyển sang thiết bị khác hoặc xóa vĩnh viễn từng ký ức, thống kê model và cuộc trò chuyện bất cứ lúc nào.
'''
            : '''
# Privacy Policy — Alpha

### 1. 100% Local-First Storage Architecture
All API keys, SQLite conversation logs, conversation branches, compressed context summaries, durable memories, entity relationship graphs, model analytics telemetry, and `SKILL.md` modules reside strictly in local storage on your device. No proprietary cloud account is required.

### 2. Zero Telemetry or Relay Servers
Alpha operates as a standalone client application. The author does **not** operate relay proxy servers, capture prompt transcripts, embed third-party ad trackers, or inspect or exfiltrate your configured API keys.

### 3. Direct Provider Communication
Whenever you send a message, inspect model catalogs (`GET /models`), or trigger model execution, Alpha communicates directly over HTTPS with the official endpoint of the provider you chose (Google Gemini, OpenAI, OpenRouter, NVIDIA NIM, Groq, DeepSeek, Anthropic, etc.) or your own local server.

### 4. Attachments, AI Memory & Auto-Recall
- Uploaded documents (PDF, DOCX, XLSX, PPTX, code, and plain text) are extracted locally on your device prior to prompt assembly.
- Auto-Recall retrieves only memories stored in your local SQLite database.
- Requests transmitted to external AI providers are governed by those respective providers' privacy terms.

### 5. Full Data Ownership & Deletion Rights
You retain complete control to disable or delete any API key, remove stored memory records, clear statistics, permanently delete conversations, or export clean `.json` backups across your devices.
''';
      case AppPolicyDocument.terms:
        return isVi
            ? '''
# Điều khoản sử dụng & bản quyền — Alpha

### 1. Phần mềm mã nguồn đóng
Alpha là phần mềm **mã nguồn đóng** thuộc quyền sở hữu và bản quyền của tác giả. Hiện tại dự án **chưa công khai mã nguồn và chưa có kế hoạch mở mã nguồn trong tương lai gần**. Toàn bộ giao diện, kiến trúc điều phối, quy tắc tối ưu và tài nguyên nhị phân đi kèm đều được bảo hộ bản quyền.

### 2. Phạm vi sử dụng được phép
Bạn được cấp quyền sử dụng miễn phí bản dựng chính thức của Alpha cho nhu cầu cá nhân, nghiên cứu hoặc làm việc nội bộ trên các nền tảng được hỗ trợ (Android, iOS, Web, Windows và Linux). Nghiêm cấm các hành vi dịch ngược mã nguồn, giải mã ứng dụng, trích xuất tài sản trái phép, giả mạo thương hiệu hoặc đóng gói phân phối lại sản phẩm thương mại khi chưa có chấp thuận bằng văn bản từ tác giả.

### 3. Mô hình BYOK & trách nhiệm tài khoản
Alpha không bán token hay cung cấp sẵn hạn mức AI miễn phí từ máy chủ riêng. Bạn tự chịu trách nhiệm quản lý API key hợp lệ của mình, theo dõi hạn mức yêu cầu (RPM/RPD), chi phí phát sinh đối với tài khoản trả phí và tuân thủ đầy đủ quy định sử dụng của từng nhà cung cấp AI.

### 4. Giới hạn trách nhiệm về kết quả AI
Các phản hồi do AI tạo ra, bảng chấm điểm P/P, đề xuất chọn model tự động và bản tóm tắt ngữ cảnh có thể tồn tại sai sót. Người dùng có trách nhiệm tự kiểm tra lại mã nguồn, số liệu tài chính, thông tin pháp lý, y tế hoặc nội dung quan trọng trước khi áp dụng vào môi trường thực tế.

### 5. Kỹ năng mở rộng (`SKILL.md`) & cổng API cục bộ
Khi tự thêm liên kết kỹ năng từ bên ngoài hoặc bật tính năng cổng API cục bộ cho công cụ thứ ba gọi vào (VSCode, Cursor, Python, n8n), bạn tự chịu trách nhiệm đánh giá độ an toàn của nội dung hướng dẫn và bảo vệ Bearer token cục bộ trên thiết bị.

### 6. Cập nhật & điều khoản thay đổi
Phần mềm được cung cấp theo hiện trạng thực tế. Tác giả có quyền cập nhật tính năng, thay đổi định dạng cấu hình hoặc điều chỉnh chính sách sử dụng cho các phiên bản kế tiếp nhằm phù hợp với định hướng phát triển ứng dụng mã nguồn đóng.
'''
            : '''
# Terms of Use & Proprietary License — Alpha

### 1. Closed-Source Proprietary Software
Alpha is **proprietary closed-source software** owned by its author. The project is **currently closed-source and has no plans to open-source its codebase in the foreseeable future**. All application binaries, UI components, orchestration logic, and bundled assets remain protected intellectual property.

### 2. Permitted Use & Restrictions
You are granted a non-exclusive, non-transferable right to run official Alpha builds for personal or internal workflow use on supported platforms (Android, iOS, Web, Windows, and Linux). Reverse engineering, decompiling, disassembling, removing attribution, or redistributing modified builds commercially without written authorization is strictly prohibited.

### 3. BYOK Responsibility
Alpha does not sell tokens or proxy credits. You remain solely responsible for securing your API keys, monitoring rate limits and billing on paid provider tiers, and complying with each third-party provider's terms of service.

### 4. AI Output Disclaimer
Model responses, automated routing decisions, P/P scores, and compressed context summaries may contain inaccuracies. You should independently review generated code and critical outputs before production use or high-stakes decisions.

### 5. External Skills & Local API Gateway
When installing third-party `SKILL.md` modules or exposing Alpha's local OpenAI-compatible gateway to external tools, you are responsible for auditing imported instructions and safeguarding your local Bearer token.

### 6. Warranty & Updates
Alpha is provided "AS-IS" without express or implied warranties. Feature updates and policy revisions may ship in future releases in accordance with closed-source product maintenance.
''';
      case AppPolicyDocument.security:
        return isVi
            ? '''
# Chính sách bảo mật & BYOK — Alpha

### 1. Kiến trúc 2 ngăn key
- **Ngăn 1** là ngăn bắt buộc đầu tiên cho mỗi nhà cung cấp, tiếp nhận key miễn phí hoặc trả phí cho các prompt thông thường.
- **Ngăn 2** chỉ tiếp nhận API key trả phí. Khi AI nhận diện prompt hoặc bộ nhớ đi kèm chứa thông tin nhạy cảm (email, số điện thoại, số tài khoản, chuỗi khóa bí mật) hoặc khi bạn bật ưu tiên ngăn 2, hệ thống tự động định tuyến yêu cầu qua ngăn 2 để giảm nguy cơ lưu vết trên các gói miễn phí công khai.

### 2. Bảo vệ hiển thị & xác thực ít tiêu hao
Alpha tự động rút gọn chuỗi key hiển thị thành dạng `AIza••••5Ufg` nhằm hạn chế lộ lọt khi chia sẻ ảnh chụp màn hình. Quá trình kiểm tra key và lọc model sử dụng endpoint metadata `GET /models`, không tự động gửi prompt sinh văn bản ẩn làm hao tốn token của người dùng.

### 3. Cơ chế cô lập lỗi & xoay vòng an toàn
Khi gặp lỗi xác thực (`401`/`403`) hoặc vượt giới hạn tốc độ (`429`), khóa hoặc cặp model đang lỗi sẽ được đưa vào trạng thái tạm nghỉ và chuyển hướng sang key/nhà cung cấp khả dụng tiếp theo, tránh gửi lặp lại hàng loạt yêu cầu hỏng dẫn đến khóa tài khoản.

### 4. Bảo mật cho cổng API cục bộ
- Mặc định máy chủ HTTP nội bộ chỉ lắng nghe ở địa chỉ `127.0.0.1` trên máy của bạn.
- Mọi kết nối tới `/v1/*` đều yêu cầu tiêu đề `Authorization: Bearer <token>`.
- Chỉ bật quyền truy cập mạng LAN khi đang kết nối mạng nội bộ an toàn và hãy tạo mới token sau mỗi lần chia sẻ tạm thời.
'''
            : '''
# Security & BYOK Policy — Alpha

### 1. Two-Slot Key Separation Architecture
- **Slot 1** is required first per provider and handles general or free-tier prompts.
- **Slot 2** is strictly reserved for Paid keys. When sensitive or personal data is detected in a prompt, or when Paid priority is selected, requests route cleanly to Slot 2 to help protect sensitive workloads.

### 2. Key Masking & Safe Validation
Alpha masks keys on screen (for example `AIza••••5Ufg`) to protect against shoulder-surfing and accidental screenshots. Account validation and catalog discovery query `GET /models` metadata directly without hidden chat completion probes.

### 3. Fault Isolation & Cooldowns
Authentication errors (`401`/`403`) and rate limits (`429`) trigger isolated per-key or per-pair cooldowns while rotating to healthy backup keys, preventing retry storms.

### 4. Local API Gateway Hardening
- Binds strictly to loopback (`127.0.0.1`) by default.
- Requires valid `Authorization: Bearer <token>` headers on all `/v1/*` routes.
- Enable LAN exposure only on trusted private networks and rotate the Bearer token regularly.
''';
    }
  }

  static Future<void> showPolicyDialog(
    BuildContext context,
    AppPolicyDocument doc,
  ) {
    final isVi = Localizations.localeOf(context).languageCode == 'vi';
    return showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title(doc, isVi: isVi)),
        content: SizedBox(
          width: 560,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 460),
            child: SingleChildScrollView(
              child: SmoothMarkdown(
                data: content(doc, isVi: isVi),
                selectable: true,
              ),
            ),
          ),
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(isVi ? 'Đã hiểu' : 'Close'),
          ),
        ],
      ),
    );
  }
}
