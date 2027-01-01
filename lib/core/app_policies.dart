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
              ? 'Lưu trữ cục bộ 100%, kiểm soát Lưu trữ .alpha.zip và Hồ sơ cá nhân opt-in.'
              : '100% local-first storage, .alpha.zip control, and opt-in Personal Profile.',
        AppPolicyDocument.terms =>
          isVi
              ? 'Mã nguồn mở để kiểm chứng bảo mật & học hỏi (Source-Available), nghiêm cấm thương mại.'
              : 'Source-Available license for security audit & learning; commercial use prohibited.',
        AppPolicyDocument.security =>
          isVi
              ? 'Phân tách API Key / API Key Paid, Allowlist Gateway không wildcard và chống ZIP bomb.'
              : 'API Key / API Key Paid isolation, strict Gateway origin allowlist, and ZIP-bomb guards.',
      };

  static String content(AppPolicyDocument doc, {required bool isVi}) {
    switch (doc) {
      case AppPolicyDocument.privacy:
        return isVi
            ? '''
# Chính sách quyền riêng tư — Alpha

### 1. Kiến trúc lưu trữ 100% trên thiết bị
Toàn bộ API key, lịch sử hội thoại SQLite, các nhánh rẽ hội thoại, bản tóm tắt ngữ cảnh đã nén, ảnh/tệp trong **Lưu trữ (`Storage`)**, ký ức bộ nhớ dài hạn, đồ thị thực thể liên kết, **Hồ sơ cá nhân (`Memory Summary`)**, bảng thống kê hiệu năng/chi phí và các tệp kỹ năng `SKILL.md` đều được lưu trực tiếp trong bộ nhớ cục bộ trên thiết bị của bạn. Ứng dụng không bắt buộc tạo tài khoản đám mây để hoạt động.

### 2. Không máy chủ thu thập hay theo dõi
Alpha hoạt động như một phần mềm khách độc lập. Nhà phát triển **không** vận hành máy chủ trung gian, không ghi nhật ký nội dung trò chuyện, không chèn SDK theo dõi quảng cáo, không thu thập dữ liệu sử dụng và không tiếp cận hay sao lưu API key của bạn ra bên ngoài thiết bị.

### 3. Truyền dữ liệu trực tiếp tới nhà cung cấp AI
Khi bạn gửi tin nhắn, đính kèm tài liệu hoặc làm mới danh sách model qua chuẩn `GET /models`, ứng dụng thiết lập kết nối trực tiếp tới máy chủ chính thức của nhà cung cấp do bạn tự cấu hình (Google Gemini, OpenAI, OpenRouter, NVIDIA NIM, Groq, DeepSeek, Anthropic, Cerebras...) hoặc máy chủ Ollama / Local do bạn tự chạy. Ở chế độ `Auto` với **API Key** (Free/General), tối đa `3` route có thể chạy đua song song để rút ngắn thời gian phản hồi đầu tiên; **API Key Paid không bao giờ đua song song**.

### 4. Hồ sơ cá nhân (`Memory Summary`) & lời chào thời gian thực
- Thống kê khung giờ mở app và trích xuất `Memory Summary` (`Cốt lõi`, `Lập trình & Dự án`, `Thói quen & Lịch trình`) diễn ra **100% cục bộ** trên thiết bị.
- **Cuộc trò chuyện tạm thời (`24h`) luôn bị loại trừ tuyệt đối** khỏi bộ trích xuất thói quen và `Memory Summary`.
- Mặc định công tắc **`Tham chiếu dữ liệu cá nhân trong hội thoại`** ở trạng thái **TẮT**; chỉ khi bạn chủ động bật, `Memory Summary` mới được đưa vào system prompt. Bạn có thể xem, chỉnh sửa hoặc xóa từng mục bất kỳ lúc nào.

### 5. Quản lý `Lưu trữ`, hạn mức & sao lưu `.alpha.zip`
- Hạn mức lưu trữ cục bộ: **Web `1–5 GB` (mặc định `1 GB`)**, **Native `5–50 GB` (mặc định `10 GB`)**.
- Gói sao lưu toàn bộ **`.alpha.zip`** là định dạng ZIP chuẩn do bạn tự quản lý; việc khôi phục kiểm tra nghiêm ngặt chống ZIP bomb, path traversal và hạn mức dung lượng.
- Bạn giữ toàn quyền xóa từng ảnh, từng tệp, từng cuộc trò chuyện hoặc toàn bộ dữ liệu bất kỳ lúc nào ngay trong **Lưu trữ**.

### 6. Cuộc trò chuyện tạm thời (`24h`), `Module` & `Link`
- Cuộc trò chuyện tạm thời tự xóa sau `24` giờ kể từ tin nhắn đầu tiên (trừ khi bạn gia hạn hoặc chuyển thành vĩnh viễn).
- Mục **`Module → Link`** chỉ lưu bookmark `http://` / `https://` cục bộ (không giả lập OAuth). Khi bạn mở URL ngoài, quyền riêng tư tuân theo trang đích tương ứng.
'''
            : '''
# Privacy Policy — Alpha

### 1. 100% Local-First Storage Architecture
All API keys, SQLite conversation logs, conversation branches, compressed context summaries, images/files inside **Storage**, durable memories, entity relationship graphs, **Personal Profile (`Memory Summary`)**, model analytics telemetry, and `SKILL.md` modules reside strictly in local storage on your device. No proprietary cloud account is required.

### 2. Zero Telemetry or Relay Servers
Alpha operates as a standalone client application. The author does **not** operate relay proxy servers, capture prompt transcripts, embed third-party ad trackers, or inspect or exfiltrate your configured API keys.

### 3. Direct Provider Communication
Whenever you send a message, inspect model catalogs (`GET /models`), or trigger model execution, Alpha communicates directly over HTTPS with the official endpoint of the provider you chose (Google Gemini, OpenAI, OpenRouter, NVIDIA NIM, Groq, DeepSeek, Anthropic, etc.) or your own local server. In `Auto` mode with **API Key** (Free/General) keys, up to `3` routes may run hedged parallel racing to reduce time-to-first-token; **API Key Paid keys are never raced in parallel**.

### 4. Personal Profile (`Memory Summary`) & Real-Time Greetings
- Local open-hour statistics and `Memory Summary` extraction (`Core`, `Coding & Projects`, `Habits & Schedule`) execute **100% on-device**.
- **24-hour Temporary Chats are strictly excluded** from habit tracking and `Memory Summary` extraction.
- The **`Use personal profile in chat`** switch is **OFF by default**; `Memory Summary` is injected into system prompts only when you explicitly opt in. You may inspect, edit, or delete every item at any time.

### 5. Storage Quotas & `.alpha.zip` Archives
- Configurable local quotas: **Web `1–5 GB` (default `1 GB`)**, **Native `5–50 GB` (default `10 GB`)**.
- Full **`.alpha.zip`** archives use standard ZIP format under your exclusive control, with strict ZIP-bomb, path-traversal, and quota checks during import.
- You may delete individual images, files, chats, or all stored data anytime inside **Storage**.

### 6. Temporary Chats (`24h`), `Module` & `Link`
- Temporary conversations auto-delete locally 24 hours after the first message unless extended or converted to permanent.
- **`Module → Link`** stores local `http://` / `https://` bookmarks only (no fake OAuth). External sites are governed by their own privacy policies.
''';
      case AppPolicyDocument.terms:
        return isVi
            ? '''
# Điều khoản sử dụng & bản quyền — Alpha

### 1. Giấy phép Source-Available nghiêm khắc (`Version 1.1`)
Alpha công khai mã nguồn theo giấy phép **Source-Available (Non-Commercial Research & Security Audit License v1.1)** tại **`https://github.com/ngkyann/Alpha`** nhằm phục vụ mục đích minh bạch hóa, cho phép người dùng tự kiểm chứng tính an toàn bảo mật và học hỏi nghiên cứu cá nhân.

- **Được phép:** xem mã nguồn, kiểm tra bảo mật, học hỏi, nghiên cứu cá nhân, tự biên dịch bản gốc chưa chỉnh sửa để dùng cá nhân và giữ bản fork riêng tư chỉ để kiểm toán/PR.
- **Nghiêm cấm:** sử dụng thương mại, phân phối lại bản sao hoặc bản chỉnh sửa, đăng tải lên kho ứng dụng/trang tải bên thứ ba, tạo fork công khai/rebrand/sản phẩm cạnh tranh, sửa đổi/tắt cơ chế bảo mật rồi phát tán như bản chính thức, thu thập mã nguồn/tài liệu/asset để huấn luyện hoặc fine-tune mô hình AI/ML, hoặc xóa ghi công tác giả (`ngkyann`) khi chưa có sự đồng ý bằng văn bản.

### 2. Kênh tải chính thức & trách nhiệm BYOK
- Chỉ tải các bản dựng chính thức (`.msi`/`.zip` Windows, `.apk` Android, `.tar.gz` Linux, Web) từ **`https://alpha-bet.pages.dev`** và **`https://github.com/ngkyann/Alpha/releases`**.
- Alpha không bán token hay cung cấp sẵn hạn mức AI miễn phí từ máy chủ riêng. Bạn tự chịu trách nhiệm quản lý API key, hạn mức yêu cầu (RPM/RPD), chi phí trả phí và tuân thủ điều khoản của từng nhà cung cấp AI.

### 3. Giới hạn trách nhiệm về kết quả AI
Các phản hồi do AI tạo ra, bảng chấm điểm P/P, đề xuất chọn model tự động, bản tóm tắt ngữ cảnh và `Memory Summary` có thể tồn tại sai sót. Người dùng có trách nhiệm tự kiểm tra lại mã nguồn, số liệu tài chính, thông tin pháp lý, y tế hoặc nội dung quan trọng trước khi áp dụng thực tế.

### 4. `Module` (`Skills` / `Plugins` / `Link`), `.alpha.zip` & `Local API Gateway`
- Khi cài kỹ năng `SKILL.md` từ nguồn bên ngoài, bật công cụ duyệt web realtime hoặc mở bookmark trong `Module → Link`, bạn tự chịu trách nhiệm kiểm duyệt nội dung và độ tin cậy của URL đích (Alpha chỉ chấp nhận `http://` và `https://`).
- Khi sử dụng `Local API Gateway` hoặc cầu nối Web (`https://alpha-bet.pages.dev/app/alpha/`), bạn tự chịu trách nhiệm bảo vệ Bearer token và chỉ cấp quyền origin cụ thể cho các nguồn tin cậy.

### 5. Cập nhật & điều khoản thay đổi
Phần mềm được cung cấp theo hiện trạng thực tế ("AS-IS"). Tác giả có quyền cập nhật tính năng, thay đổi định dạng cấu hình hoặc điều chỉnh chính sách sử dụng cho các phiên bản kế tiếp.
'''
            : '''
# Terms of Use & Source-Available License — Alpha

### 1. Strict Source-Available License (`Version 1.1`)
Alpha's source code is published under the **Source-Available (Non-Commercial Research & Security Audit License v1.1)** at **`https://github.com/ngkyann/Alpha`** solely for transparency, independent security auditing, and personal learning/research.

- **Permitted:** reading code, security auditing, personal study, running unmodified personal builds, and keeping strictly private forks solely for auditing or upstream PRs.
- **Prohibited:** commercial use, redistribution of unmodified or modified copies, uploading to third-party app stores or download mirrors, creating public forks/rebrands/competing products, tampering with security controls to publish unofficial builds, scraping source/docs/assets for AI/ML model training or fine-tuning, or removing attribution (`ngkyann`) without prior written consent.

### 2. Official Channels & BYOK Responsibility
- Official builds (Windows `.msi`/`.zip`, Android `.apk`, Linux `.tar.gz`, Web) are published strictly via **`https://alpha-bet.pages.dev`** and **`https://github.com/ngkyann/Alpha/releases`**.
- Alpha does not sell tokens or proxy credits. You remain solely responsible for securing your API keys, monitoring rate limits and billing on paid provider tiers, and complying with third-party provider terms.

### 3. AI Output Disclaimer
Model responses, automated routing decisions, P/P scores, compressed summaries, and `Memory Summary` items may contain inaccuracies. Always review critical outputs independently.

### 4. `Module` (`Skills` / `Plugins` / `Link`), `.alpha.zip` & `Local API Gateway`
- You are responsible for reviewing external `SKILL.md` modules (always gated behind confirmation) and verifying URLs saved in `Module → Link` (`http://` and `https://` only).
- When running `Local API Gateway` or the opt-in Web Bridge (`https://alpha-bet.pages.dev/app/alpha/`), you are responsible for safeguarding your Bearer token and maintaining a strict origin allowlist.

### 5. Warranty & Updates
Alpha is provided "AS-IS" without express or implied warranties. Feature updates and policy revisions may ship in future releases.
''';
      case AppPolicyDocument.security:
        return isVi
            ? '''
# Chính sách bảo mật & BYOK — Alpha

### 1. Kiến trúc API Key / API Key Paid & đua song song an toàn
- **API Key** là nhóm bắt buộc đầu tiên cho mỗi nhà cung cấp, tiếp nhận key miễn phí hoặc trả phí cho prompt thường (hỗ trợ đua song song tối đa `3` route trong chế độ `Auto` để giảm độ trễ).
- **API Key Paid** chỉ tiếp nhận API key trả phí và **không bao giờ đua song song**. Khi phát hiện thông tin nhạy cảm hoặc khi chọn ưu tiên API Key Paid, yêu cầu được định tuyến trực tiếp qua API Key Paid.

### 2. Lưu trữ bí mật & lọc model 0-token
API key pool và Bearer token của cổng API cục bộ được mã hóa qua kho khóa hệ điều hành (`flutter_secure_storage`, tự di trú & xóa plaintext cũ). Trên Web, dữ liệu dùng Web Crypto + `localStorage` nên cần đề phòng rủi ro XSS. Kiểm tra key và danh sách model chỉ gọi `GET /models`, không phát sinh prompt ẩn tốn token.

### 3. Bảo vệ `Local API Gateway` & Cầu nối Web
- Mặc định lắng nghe tại `127.0.0.1` (bật LAN `0.0.0.0` hiện cảnh báo HTTP không mã hóa).
- Yêu cầu Bearer token **256-bit** so sánh theo thời gian hằng (`constantTimeEquals`) cho mọi endpoint `/v1/*`.
- **Không dùng wildcard CORS `*`:** chỉ phản hồi đúng origin nằm trong allowlist cụ thể (như preset `https://alpha-bet.pages.dev`), kèm `Access-Control-Allow-Private-Network: true` đúng chuẩn preflight cho trình duyệt Chromium; origin lạ bị từ chối `403`.
- Cấu hình giới hạn body (`256 KB – 8 MB`, mặc định `2 MB`, HTTP `413`), timeout (`10–300s`, HTTP `504`), và token cầu nối trên Web chỉ giữ trong phiên làm việc. *(Safari/Firefox có thể chặn Mixed Content `HTTPS → HTTP`.)*

### 4. Bảo vệ tệp nén `.alpha.zip`, `Module → Link` & chống SSRF
- `.alpha.zip` giới hạn tối đa `10.000` mục, `250 MB`/mục, tỷ lệ nén `<= 50:1` (`<= 100:1` cho `.json`/`.xml`/`.rels`/`.txt`/`.md`), chặn path traversal (`..`, `/`, `\\`, `:`, null byte) và kiểm tra dung lượng thực tế trước khi khôi phục.
- `Module → Link` chặn mọi scheme ngoài `http://` / `https://` (`javascript:`, `data:`, `file:`, `intent:`...).
- `SsrfGuard` chặn IP nội bộ/CGNAT/IPv6 mapped, xác minh DNS trên native và đặt `followRedirects = false` (tối đa `3` hop) cho `fetch_url` và tải skill.
'''
            : '''
# Security & BYOK Policy — Alpha

### 1. API Key / API Key Paid Separation & Safe Hedged Racing
- **API Key** is required first per provider and handles general/free prompts (may hedge up to `3` routes concurrently in `Auto` mode to reduce latency).
- **API Key Paid** is strictly reserved for Paid keys and is **never raced in parallel**. Sensitive workloads route cleanly to API Key Paid.

### 2. Secret Storage & Zero-Token Discovery
The API key pool and local gateway Bearer token are encrypted via OS keychains (`flutter_secure_storage`, with legacy plaintext migration/removal). On Web, storage relies on Web Crypto + `localStorage` (inherent XSS exposure applies). Validation and discovery call `GET /models` metadata directly without hidden completion probes.

### 3. `Local API Gateway` & Web Bridge Hardening
- Binds strictly to loopback (`127.0.0.1`) by default (LAN exposure warns of unencrypted HTTP).
- Enforces **256-bit** Bearer tokens with constant-time comparison on all `/v1/*` routes.
- **Strictly NO wildcard CORS `*`:** echoes only explicitly allowlisted origins (such as preset `https://alpha-bet.pages.dev`) with `Access-Control-Allow-Private-Network: true` on Chromium preflights; disallowed origins receive `403`.
- Configurable body limit (`256 KB – 8 MB`, default `2 MB`, HTTP `413`), timeout (`10–300s`, HTTP `504`), and session-only token handling on Web. *(Safari/Firefox may block `HTTPS → HTTP` Mixed Content.)*

### 4. `.alpha.zip`, `Module → Link` & SSRF Hardening
- `.alpha.zip` enforces max `10,000` entries, `250 MB` per entry, `<= 50:1` compression ratio (`<= 100:1` for `.json`/`.xml`/`.rels`/`.txt`/`.md`), path-traversal checks (`..`, `/`, `\\`, `:`, null byte), and quota validation before restore.
- `Module → Link` strictly rejects non-`http(s)` schemes (`javascript:`, `data:`, `file:`, `intent:`, etc.).
- `SsrfGuard` blocks private/CGNAT/IPv6-mapped addresses, verifies DNS on native, and sets `followRedirects = false` (max `3` hops) for `fetch_url` and skill downloads.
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
