# Chính sách quyền riêng tư / Privacy Policy — Alpha (`v1.2.0+3`)

## Tiếng Việt

1. **Lưu trữ cục bộ (Local-First):** Toàn bộ API key, Bearer token cổng API cục bộ, lịch sử trò chuyện SQLite (v9), ảnh/tệp trong **Lưu trữ (`Storage`)**, thống kê model, kỹ năng `SKILL.md`, plugin nội bộ, bookmark `Module → Link`, bộ nhớ `ai-memory` và **Hồ sơ cá nhân (`Memory Summary`)** được lưu trực tiếp trên thiết bị của bạn.
2. **Mã hóa thông tin xác thực:** Trên Android, iOS, macOS, Windows và Linux, API key và Bearer token được mã hóa bằng kho khóa của hệ điều hành thông qua `flutter_secure_storage` (tự di trú và xóa bản cũ khỏi `SharedPreferences`). Trên **Web**, `flutter_secure_storage` dựa vào Web Crypto + `localStorage` của trình duyệt (vẫn có rủi ro nếu trình duyệt bị XSS).
3. **Không có máy chủ thu thập dữ liệu:** Alpha không vận hành backend trung gian để theo dõi, phân tích hay lưu giữ API key hoặc nội dung hội thoại của bạn.
4. **Kết nối trực tiếp tới nhà cung cấp API & quy tắc `ATL`:** Prompt và tệp đính kèm đi thẳng từ thiết bị tới nhà cung cấp AI bạn cấu hình (hoặc chạy offline bằng `Alpha AI` trên bản native). Ở chế độ `Auto`, key Ngăn 1 có thể đua song song tối đa `3` route để giảm độ trễ; **key Ngăn 2 (Paid-Only) không bao giờ đua song song**. Tùy chọn cập nhật `ATL` từ GitHub có thể tắt trực tiếp trong `Module → Plugins → ATL`.
5. **Hồ sơ cá nhân (`Memory Summary`) & lời chào thời gian thực:** Thống kê khung giờ mở app và trích xuất `Memory Summary` (`Cốt lõi`, `Lập trình & Dự án`, `Thói quen & Lịch trình`) thực hiện **100% cục bộ**, **loại trừ hoàn toàn Cuộc trò chuyện tạm thời `24h`**. Công tắc `Tham chiếu dữ liệu cá nhân trong hội thoại` **mặc định TẮT** — chỉ khi bật thì AI mới nhận `Memory Summary` trong system prompt.
6. **Hạn mức `Lưu trữ`, `.alpha.zip` & `Module → Link`:** Hạn mức lưu trữ mặc định là `1 GB` trên Web (`1–5 GB`) và `10 GB` trên Native (`5–50 GB`). Sao lưu `.alpha.zip` được xử lý cục bộ và kiểm tra chống ZIP bomb/path traversal khi khôi phục. Mục `Module → Link` chỉ lưu bookmark `http://` / `https://` cục bộ (không giả lập OAuth).
7. **Cuộc trò chuyện tạm thời (`24h`):** Hội thoại tạm thời được tự động xóa khỏi SQLite cục bộ sau `24` giờ kể từ tin nhắn đầu tiên (trừ khi bạn chủ động gia hạn hoặc chuyển thành vĩnh viễn).
8. **Quyền kiểm soát của người dùng:** Bạn có thể xem, xuất, chỉnh sửa hoặc xóa API key, từng ảnh/tệp, hội thoại, `Memory Summary`, bộ nhớ AI, thống kê model và kỹ năng bất cứ lúc nào ngay trong ứng dụng.

---

## English

1. **Local-First Storage:** API keys, the local API Bearer token, SQLite (v9) chat history, images/files inside **Storage**, model analytics, `SKILL.md` entries, internal plugins, `Module → Link` bookmarks, `ai-memory` facts, and **Personal Profile (`Memory Summary`)** stay directly on your device.
2. **Encrypted Credentials:** On Android, iOS, macOS, Windows, and Linux, API keys and Bearer tokens are encrypted via OS keychains using `flutter_secure_storage` (with automatic legacy migration and deletion from plaintext `SharedPreferences`). On **Web**, `flutter_secure_storage` relies on browser Web Crypto + `localStorage`, which carries inherent browser XSS risk.
3. **Zero Alpha Telemetry Servers:** Alpha operates no central tracking or proxy servers for your prompts, keys, or attachments.
4. **Direct Provider Connections & `ATL` Rules:** Requests travel directly to the AI providers you configure (or stay offline via `Alpha AI` on native builds). In `Auto` mode, Slot 1 keys may race up to `3` routes concurrently for lower latency; **Slot 2 (Paid-Only) keys are never raced in parallel**. Automatic `ATL` rule updates from GitHub can be toggled off inside `Module → Plugins → ATL`.
5. **Personal Profile (`Memory Summary`) & Real-Time Greetings:** Open-hour statistics and `Memory Summary` extraction (`Core`, `Coding & Projects`, `Habits & Schedule`) execute **100% locally** and **strictly exclude 24h Temporary Chats**. The `Use personal profile in chat` toggle is **OFF by default** — AI receives `Memory Summary` only when you explicitly opt in.
6. **Storage Quotas, `.alpha.zip` & `Module → Link`:** Default quotas are `1 GB` on Web (`1–5 GB`) and `10 GB` on Native (`5–50 GB`). `.alpha.zip` backups stay local with ZIP-bomb and path-traversal guards on restore. `Module → Link` stores local `http://` / `https://` bookmarks only (no fake OAuth).
7. **Temporary Chats (`24h`):** Temporary conversations auto-delete locally 24 hours after the first message unless extended or converted to permanent.
8. **User Control:** You can inspect, export, edit, or delete keys, images/files, chats, `Memory Summary` entries, memories, stats, and skills at any time inside the app.
