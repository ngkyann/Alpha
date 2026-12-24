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
              ? 'Mã nguồn mở để kiểm chứng bảo mật & học hỏi (Source-Available), nghiêm cấm thương mại.'
              : 'Source-Available license for security audit & learning; commercial use prohibited.',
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

### 1. Giấy phép Source-Available nghiêm khắc (`Version 1.1`)
Alpha công khai mã nguồn theo giấy phép **Source-Available (Non-Commercial Research & Security Audit License v1.1)** tại **`https://github.com/ngkyann/Alpha`** nhằm phục vụ mục đích minh bạch hóa, cho phép người dùng tự kiểm chứng tính an toàn bảo mật và học hỏi nghiên cứu cá nhân.

- **Được phép:** xem mã nguồn, kiểm tra bảo mật, học hỏi, nghiên cứu cá nhân, tự biên dịch bản gốc chưa chỉnh sửa để dùng cá nhân và giữ bản fork riêng tư chỉ để kiểm toán/PR.
- **Nghiêm cấm:** sử dụng thương mại, phân phối lại bản sao hoặc bản chỉnh sửa, đăng tải lên kho ứng dụng/trang tải bên thứ ba, tạo fork công khai/rebrand/sản phẩm cạnh tranh, sửa đổi/tắt cơ chế bảo mật rồi phát tán như bản chính thức, thu thập mã nguồn/tài liệu/asset để huấn luyện mô hình AI/ML, hoặc xóa ghi công tác giả (`ngkyann`) khi chưa có sự đồng ý bằng văn bản.

### 2. Mô hình BYOK & trách nhiệm tài khoản
Alpha không bán token hay cung cấp sẵn hạn mức AI miễn phí từ máy chủ riêng. Bạn tự chịu trách nhiệm quản lý API key hợp lệ của mình, theo dõi hạn mức yêu cầu (RPM/RPD), chi phí phát sinh đối với tài khoản trả phí và tuân thủ đầy đủ quy định sử dụng của từng nhà cung cấp AI.

### 3. Giới hạn trách nhiệm về kết quả AI
Các phản hồi do AI tạo ra, bảng chấm điểm P/P, đề xuất chọn model tự động và bản tóm tắt ngữ cảnh có thể tồn tại sai sót. Người dùng có trách nhiệm tự kiểm tra lại mã nguồn, số liệu tài chính, thông tin pháp lý, y tế hoặc nội dung quan trọng trước khi áp dụng vào môi trường thực tế.

### 4. Kỹ năng mở rộng (`SKILL.md`), duyệt web & cổng API cục bộ
Khi cài kỹ năng từ nguồn bên ngoài, dùng tool duyệt web realtime hoặc bật cổng API cục bộ cho công cụ thứ ba gọi vào (VSCode, Cursor, Python, n8n), bạn tự chịu trách nhiệm kiểm duyệt nội dung trước khi xác nhận cài đặt và bảo vệ Bearer token cục bộ trên thiết bị.

### 5. Cập nhật & điều khoản thay đổi
Phần mềm được cung cấp theo hiện trạng thực tế ("AS-IS"). Tác giả có quyền cập nhật tính năng, thay đổi định dạng cấu hình hoặc điều chỉnh chính sách sử dụng cho các phiên bản kế tiếp.
'''
            : '''
# Terms of Use & Source-Available License — Alpha

### 1. Strict Source-Available License (`Version 1.1`)
Alpha's source code is published under the **Source-Available (Non-Commercial Research & Security Audit License v1.1)** at **`https://github.com/ngkyann/Alpha`** solely for transparency, independent security auditing, and personal learning/research.

- **Permitted:** reading source code, verifying security claims, personal study, research, running unmodified personal builds, and keeping strictly private forks solely for auditing or upstream PRs.
- **Prohibited:** commercial use, redistribution of unmodified or modified copies, uploading to third-party app stores or download mirrors, creating public forks/rebrands/competing products, tampering with security controls to publish unofficial builds, scraping source/docs/assets for AI/ML model training or fine-tuning, or removing author attribution (`ngkyann`) without prior written consent.

### 2. BYOK Responsibility
Alpha does not sell tokens or proxy credits. You remain solely responsible for securing your API keys, monitoring rate limits and billing on paid provider tiers, and complying with each third-party provider's terms of service.

### 3. AI Output Disclaimer
Model responses, automated routing decisions, P/P scores, and compressed context summaries may contain inaccuracies. You should independently review generated code and critical outputs before production use or high-stakes decisions.

### 4. External Skills, Web Tools & Local API Gateway
When installing third-party `SKILL.md` modules (always gated behind confirmation), running live web search tools, or exposing Alpha's local OpenAI-compatible gateway to external tools, you are responsible for auditing instructions and safeguarding your local Bearer token.

### 5. Warranty & Updates
Alpha is provided "AS-IS" without express or implied warranties. Feature updates and policy revisions may ship in future releases.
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
