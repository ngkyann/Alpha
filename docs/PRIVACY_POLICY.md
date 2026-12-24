# Chính sách quyền riêng tư / Privacy Policy — Alpha

## Tiếng Việt

1. **Lưu trữ cục bộ (Local-First):** Toàn bộ API key, Bearer token cổng API cục bộ, lịch sử trò chuyện SQLite (v9), tệp đính kèm, thống kê P/P, kỹ năng `SKILL.md` và bộ nhớ `ai-memory` được lưu trực tiếp trên thiết bị của bạn.
2. **Mã hóa thông tin xác thực:** Trên Android, iOS, macOS, Windows và Linux, API key và Bearer token được mã hóa bằng kho khóa của hệ điều hành thông qua `flutter_secure_storage` (tự di trú và xóa bản cũ khỏi `SharedPreferences`). Trên **Web**, `flutter_secure_storage` dựa vào Web Crypto + `localStorage` của trình duyệt (vẫn có rủi ro nếu trình duyệt bị XSS).
3. **Không có máy chủ thu thập dữ liệu:** Alpha không vận hành backend trung gian để theo dõi, phân tích hay lưu giữ API key hoặc nội dung hội thoại của bạn.
4. **Kết nối trực tiếp tới nhà cung cấp API & quy tắc `ATL`:** Prompt và tệp đính kèm đi thẳng từ thiết bị tới nhà cung cấp AI bạn cấu hình (hoặc chạy offline bằng `Alpha AI` trên bản native). Tùy chọn cập nhật `ATL` từ GitHub có thể tắt trực tiếp trong Cài đặt.
5. **Cuộc trò chuyện tạm thời (`24h`):** Hội thoại tạm thời được tự động xóa khỏi SQLite cục bộ sau `24` giờ kể từ tin nhắn đầu tiên (trừ khi bạn chủ động gia hạn hoặc chuyển thành vĩnh viễn).
6. **Quyền kiểm soát của người dùng:** Bạn có thể xem, xuất, chỉnh sửa hoặc xóa API key, lịch sử hội thoại, bộ nhớ AI, thống kê model và kỹ năng bất cứ lúc nào ngay trong ứng dụng.

---

## English

1. **Local-First Storage:** API keys, the local API Bearer token, SQLite (v9) chat history, attachments, P/P model telemetry, `SKILL.md` entries, and `ai-memory` facts stay directly on your device.
2. **Encrypted Credentials:** On Android, iOS, macOS, Windows, and Linux, API keys and Bearer tokens are encrypted via OS keychains using `flutter_secure_storage` (with automatic legacy migration and deletion from plaintext `SharedPreferences`). On **Web**, `flutter_secure_storage` relies on browser Web Crypto + `localStorage`, which carries inherent browser XSS risk.
3. **Zero Alpha Telemetry Servers:** Alpha operates no central tracking or proxy servers for your prompts, keys, or attachments.
4. **Direct Provider Connections & `ATL` Rules:** Requests travel directly to the AI providers you configure (or stay offline via `Alpha AI` on native builds). Automatic `ATL` rule updates from GitHub can be toggled off in Settings.
5. **Temporary Chats (`24h`):** Temporary conversations auto-delete locally 24 hours after the first message unless you explicitly extend them or convert them to permanent.
6. **User Control:** You can inspect, export, edit, or delete keys, chats, memories, stats, and skills at any time inside the app.
