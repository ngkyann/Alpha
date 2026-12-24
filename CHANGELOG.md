# Changelog

## [1.1.0] - 2026-12-23

Phiên bản nâng cấp lớn (**v1.1.0+2**) chuyển sang giấy phép **Source-Available** (`https://github.com/ngkyann/Alpha`), nâng schema SQLite **v9**, tối ưu hiệu năng/UX riêng biệt cho Điện thoại vs Laptop/PC, nâng cấp **Skills & Duyệt web realtime**, **Bong bóng chat AI** và chuẩn bị **`Wake Word` tiếng Anh**.

### Tính năng & cải tiến mới
- **Nền tảng dữ liệu SQLite v9 & `AiGenerationConfig`:** Hỗ trợ phiên bản prompt `1/2`, `2/2` ngay trong cùng cuộc trò chuyện, thời hạn cuộc trò chuyện tạm thời `24h`, đổi tên `Qwen3-0.6B` thành **`Alpha AI`**, lưu cấu hình `WorkMode`, `Bubble`, `WakeWord` và model local tùy chỉnh.
- **Gửi không đơ, gõ chữ mượt, thẻ lỗi thân thiện & timeout động:** Phản hồi UI tức thời kèm spinner xoay, bộ làm mượt ký tự Grapheme (`TypingSmoother`), phân loại lỗi `429`/`401`/`402`/`5xx`/CORS thành thẻ dễ hiểu (chi tiết kỹ thuật chỉ trong `Dev Mode`), và timeout động `15s–120s` theo từng loại model.
- **Composer mới, `Điều chỉnh AI`, Chụp ảnh & Lưu nháp riêng:** Tự ẩn thanh nhập khi cuộn xuống (hiện lại khi cuộn lên), gợi ý theo `/` và `[` (`ATL` trong `Dev Mode`), nút **Điều chỉnh AI** (3 preset + Suy luận + Duyệt web + Nâng cao), chụp ảnh camera qua `image_picker`, lưu draft riêng từng cuộc trò chuyện.
- **Auto-Recall, Auto-Branch (`1/2`, `2/2`), Inline Edit & nút `A/B` duy nhất:** Chỉnh sửa prompt ngay tại chỗ kèm đổi model, hỗ trợ đầy đủ 4 tổ hợp `Auto-Branch × Auto-Recall`, hộp thoại `A/B` với 2 chế độ (**So sánh đồng thời** & **So sánh khác biệt**), tách riêng thao tác Mobile (chạm 1 sao chép / nhấn giữ mở menu) và Laptop/PC (giữ hàng nút + chuột phải).
- **Nhánh cuộc trò chuyện độc lập & Cuộc trò chuyện tạm thời `24h`:** Tạo nhánh nén ngữ cảnh sạch sẽ độc lập với 2 nút Auto; trò chuyện tạm thời có đồng hồ đếm ngược, cảnh báo cam `< 3h`, tự động xóa sau `24h`, gia hạn `+1 ngày` (1 lần/ngày) và chuyển thành vĩnh viễn.
- **Skills (`find-skills` mặc định), Progressive Disclosure, Duyệt web realtime & `Alpha AI` Local:** Sửa tìm kiếm GitHub đa đường dẫn, Import/Export `.md` & `.json`, Native Web Search (`Gemini googleSearch`, `OpenAI web_search_options`, `OpenRouter :online` có fallback), vòng lặp 4 tool (`web_search`, `fetch_url`, `search_skills`, `install_skill` kèm thẻ xác nhận bắt buộc), sửa nhãn `helium` tối đa 2 nhãn (`Free`/`Paid` + `Chat`/`Reasoning`/`Vision`), và **Trích xuất / Nhập / Khôi phục model `.gguf`** dạng stream kiểm tra magic header `GGUF` kèm auto-rollback.
- **UI/UX Điện thoại vs Laptop/PC, `Chat Mode` / `Dev Mode` & Cài đặt dọc:** Tinh gọn TopBar & Sidebar, danh sách Cài đặt dọc 10 mục (có đặt chỗ Tài khoản), bỏ nhập nhiều API key đồng thời, đổi hướng dẫn lấy key sang biểu tượng 🔑 / 💵.
- **Phím tắt `v2`, Command Palette (`Ctrl + K`) & tách `.gguf` khỏi Web:** `Ctrl + K` toàn app kèm mục `Help`, ưu tiên `Esc` đóng trang/hộp thoại trước khi đóng/mở sidebar, và tự bỏ qua `Monitor.gguf` khi build Web (`flutter >=3.41.0`).
- **Bong bóng chat AI nổi & `WakeWordService` (`"Hey Alpha"`):** Máy trạng thái 3 bước `tucked` `5s` → chạm 1 `awake` → chạm 2 `expanded` (kéo thả hít cạnh + vùng đóng `×`), cùng dịch vụ validate tiếng Anh ASCII & định dạng `keywords.txt` cho `sherpa_onnx`. *(Ghi chú: cần bổ sung plugin `sherpa_onnx` và binary KWS trong `assets/models/kws/` để kích hoạt nghe mic offline.)*
- **Chính sách Source-Available:** Đồng bộ `LICENSE`, `README.md`, `TERMS_OF_USE.md` và `app_policies.dart` theo giấy phép **Non-Commercial Research & Security Audit License v1.0** (`https://github.com/ngkyann/Alpha`).
- **Gia cố bảo mật toàn diện & sửa lỗi bong bóng chat / UX trò chuyện tạm thời:** Mã hóa API key & Bearer token bằng `flutter_secure_storage` (Android `minSdk = 24`), chặn HTTP cleartext mặc định trên Android, bổ sung `SsrfGuard` + kiểm soát redirect, chống ZIP bomb, che khóa bí mật trong log/thẻ lỗi, làm sạch `attachmentId`, giới hạn dung lượng nhập file & request body (`2 MB`), bỏ wildcard CORS, thêm `web/_headers`, tùy chọn tắt tự động cập nhật `ATL` (kèm hỗ trợ SHA-256), sửa crash `Overlay` của bong bóng chat trên Windows/Web, chuyển nút đồng hồ cát động của trò chuyện tạm thời lên TopBar (ẩn trong chat trên điện thoại), bỏ mục trùng lặp trong menu `...` và bỏ nút Cài đặt trùng trên TopBar.
- **GitHub Actions (4 nền tảng):** Cấu hình `.github/workflows/release.yml` build **Web, Android (`--split-per-abi`), Windows, Linux** (gỡ macOS/iOS khỏi CI để tránh cancel/skip release; dùng Flutter `3.44.0` / JDK `21` / quyền `permissions` tối thiểu; hỗ trợ chạy tay `workflow_dispatch` cập nhật lại Release hiện có).

---

## [1.0.0] - 2026-12-17

Phiên bản phát hành chính thức đầu tiên (**v1.0.0+1**) của Alpha cho Android, iOS, Web, Windows, Linux và macOS.

### Tính năng nổi bật
- **Hệ thống đa nhà cung cấp & 2 ngăn API key:** Hỗ trợ 19 provider preset chuẩn OpenAI & Gemini native không cần nhập URL (bao gồm Google Gemini `AIza` / `AQ.`, OpenRouter, NVIDIA NIM, Groq, Cerebras, DeepSeek, ChatGPT, Claude, xAI, Perplexity, Ollama...), tự nhận diện tiền tố key, nhập nhiều key cùng lúc, phân tách **Ngăn 1 (Chung)** và **Ngăn 2 (chỉ Paid)**.
- **AI Local Orchestrator (`Qwen3-0.6B`) & chấm điểm P/P:** Tự động phân loại intent, chọn model có điểm Performance/Price tốt nhất trong chế độ **Tự động**, bổ sung chế độ **Local** để chat trực tiếp trên thiết bị và chế độ **Thủ công** hỗ trợ cú pháp riêng của từng provider.
- **Auto-Recall, Auto-Branch & So sánh nhánh A/B:** Cho phép bật/tắt độc lập Auto-Recall và Auto-Branch (3 hướng: Recall trực tiếp, Tạo nhánh phiên bản không xóa lịch sử cũ, và A/B Testing), tích hợp hộp thoại **So sánh nhánh A/B** song song trên Desktop và Mobile.
- **Skills (`SKILL.md`) & AI Memory:** Hỗ trợ chuẩn `SKILL.md` của Claude, tìm & cài skill từ GitHub/URL, lưu ký ức và đồ thị thực thể tích hợp trực tiếp trong Cài đặt.
- **Nén ngữ cảnh (`<= 10%`), JSON Import/Export & Lệnh tắt:** Nén hội thoại dài kèm lựa chọn số prompt giữ lại tối đa 10%, sao lưu/khôi phục JSON giữ nguyên liên kết nhánh, chip lệnh `/...` 1 chạm và phím tắt bàn phím.
- **Cổng API cục bộ chuẩn OpenAI:** Cho phép VSCode, Cursor, Python, Open WebUI, n8n gọi vào Alpha qua model `alpha/auto` với xác thực Bearer token.
- **Hoàn thiện giao diện & phát hành đa nền tảng:** Thêm chủ đề Theo hệ thống, Tùy chỉnh cỡ chữ, chuẩn hóa viết hoa Tiếng Việt & Tiếng Anh 100%, chuẩn hóa bundle/application ID phát hành (`com.ngkyann.alpha`), Android `url_launcher` queries & `allowBackup="false"`, macOS `network.server` release entitlement, và sửa thứ tự tin nhắn + co gọn bong bóng prompt người dùng.
