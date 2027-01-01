# Chính sách bảo mật / Security Policy — Alpha

## Các lớp bảo vệ tích hợp sẵn (`v2.0.0+7`)

1. **Kho khóa mã hóa (`flutter_secure_storage`):** API key pool và Bearer token của cổng API cục bộ được mã hóa qua Android Keystore (`minSdk = 24`, `AES-GCM`), iOS/macOS Keychain, Windows DPAPI và Linux `libsecret`. Dữ liệu plaintext cũ trong `SharedPreferences` tự động được di trú và xóa. *(Lưu ý: bản Web phụ thuộc Web Crypto + `localStorage` của trình duyệt; token cầu nối Web Bridge chỉ lưu trong phiên làm việc.)*
2. **Lọc model 0-token, đua song song an toàn & che khóa bí mật:** Quét model chỉ gọi endpoint metadata (`GET /models`, 0 prompt ẩn tốn token). Đua song song (tối đa `3` route) chỉ áp dụng cho **API Key** (`isGeneralSlot`) ở chế độ `Auto` — **API Key Paid (`paidOnly`) không bao giờ đua song song**. `AiErrorClassifier.redactSecrets` che khóa API (`AIza...`, `AQ....`, `sk-...`, `nvapi-...`, `gsk_...`, `xai-...`, `pplx-...`, `hf_...`, `gh*_...`, `alpha_...`), `Bearer ...` và tham số URL nhạy cảm trước khi lưu thẻ lỗi hoặc ghi log.
3. **Chặn HTTP cleartext & kiểm soát quyền Android:** `network_security_config.xml` đặt `cleartextTrafficPermitted="false"` mặc định, chỉ mở ngoại lệ cho `localhost`, `127.0.0.1`, `10.0.2.2`. Dịch vụ bong bóng nổi `AlphaOverlayService` đặt `android:exported="false"` (dùng `foregroundServiceType="specialUse"`), chỉ xin `SYSTEM_ALERT_WINDOW` và `RECORD_AUDIO` khi người dùng chủ động bật tính năng tương ứng.
4. **Chống SSRF, redirect độc hại & kiểm tra URL `Module → Link`:** `SsrfGuard` chặn IPv4 không chuẩn (`127.1`, `0x7f000001`, `2130706433`, `0177.0.0.1`), CGNAT (`100.64.0.0/10`), IPv6 riêng/link-local/mapped (`::ffff:127.0.0.1`), hostname nội bộ, kiểm tra DNS trên native và đặt `followRedirects = false` (tối đa `3` hop) cho `fetch_url` và tải skill. `ModuleLinkService` chỉ chấp nhận `http://` và `https://`, chặn `javascript:`, `data:`, `file:`, `intent:`, `ftp:`.
5. **Gia cố `Local API Gateway` & Cầu nối Web (`https://alpha-bet.pages.dev/app/alpha/`):**
   - Mặc định chỉ lắng nghe `127.0.0.1` (bật LAN `0.0.0.0` hiện cảnh báo HTTP không mã hóa).
   - Token ngẫu nhiên **256-bit** (`Random.secure()`), so sánh theo **thời gian hằng** (`constantTimeEquals`).
   - **Tuyệt đối không dùng wildcard CORS `*`:** `normalizeAllowedOrigin` chỉ chấp nhận exact `http(s)://host[:port]` (chặn `*`, path, query, fragment); origin lạ nhận `403` trên preflight `OPTIONS`; origin allowlisted (như preset `https://alpha-bet.pages.dev`) nhận `Access-Control-Allow-Private-Network: true` khi Chromium gửi preflight PNA.
   - Giới hạn request body tùy chỉnh **`256 KB – 8 MB`** (mặc định **`2 MB`**, HTTP `413`), timeout **`10–300s`** (HTTP `504`), trả HTTP `400` cho JSON lỗi và ẩn chi tiết lỗi nội bộ ở HTTP `500`.
6. **Chống ZIP bomb, traversal & quá tải file nhập:**
   - `StorageArchiveService` (`.alpha.zip`): giới hạn `<= 10.000` mục, `<= 250 MB`/mục (hoặc hạn mức khả dụng), tỷ lệ nén `<= 50:1` (`<= 100:1` cho `.json`/`.xml`/`.rels`/`.txt`/`.md`), chặn traversal (`..`, `/`, `\`, `:`, null byte — kiểm chứng bằng bản vá byte `\` thô), kiểm tra dung lượng thực tế trước khi khôi phục và rollback tệp khi lỗi.
   - `ArchiveUtils` (Office/Skill ZIP): giới hạn `<= 500` mục, `<= 10 MB`/file, `<= 25 MB` tổng, tỷ lệ nén `<= 50x` (`<= 100x` cho `.json`/`.xml`/`.rels`/`.txt`/`.md`).
   - `FileBridge.sanitizeAttachmentId` làm sạch ID và xác minh `p.isWithin(root, destinationPath)`.
   - Giới hạn nhập `SKILL.md`/`.json` `<= 2 MB`, backup hội thoại JSON `<= 50 MB`.
7. **Quyền riêng tư `Personal Intelligence`:** Trích xuất `Memory Summary` 100% cục bộ, **loại trừ tuyệt đối Cuộc trò chuyện tạm thời `24h` (`expiresAt != null`)** và chỉ bơm vào prompt khi công tắc opt-in (**mặc định TẮT**) được người dùng bật.
8. **Header Web, `ATL` & CI/CD:**
   - Bản Web kèm `web/_headers` (`nosniff`, `DENY`, `no-referrer`, `Permissions-Policy: camera=(), microphone=(self), geolocation=()`) và meta tag trong `web/index.html`.
   - `AtlService` giới hạn dung lượng, lọc ký tự điều khiển, hỗ trợ xác minh SHA-256 tùy chọn và tắt tự động cập nhật trong `Module → Plugins → ATL`.
   - `.github/workflows/release.yml` đặt `permissions: contents: read` ở cấp workflow, chỉ cấp `contents: write` cho job gắn tag và đăng release, cảnh báo rõ (`::warning::`) khi thiếu `LOCAL_AI_MODEL_URL`, đồng thời xác minh `0` file `.gguf` và có `_headers` trong bản Web.

## Khuyến nghị cho người dùng
- Chỉ tải Alpha từ `https://alpha-bet.pages.dev` hoặc `https://github.com/ngkyann/Alpha/releases`.
- Không chụp ảnh màn hình lộ toàn bộ API key và không commit tệp chứa key lên Git.
- Luôn kiểm tra kỹ nội dung `SKILL.md` tải từ GitHub/URL ngoài trước khi bấm **Xác nhận cài đặt**.
- Chỉ bật chế độ LAN hoặc thêm origin ngoài của `Local API Gateway` khi thực sự tin cậy và xoay token định kỳ.
- Trên Safari/Firefox, cầu nối Web `HTTPS → http://127.0.0.1` có thể bị chặn bởi Mixed Content — hãy dùng bản Desktop hoặc HTTPS reverse proxy nội bộ.

## Báo cáo lỗ hổng bảo mật
Vui lòng báo cáo lỗ hổng một cách riêng tư và có trách nhiệm thông qua [https://github.com/ngkyann/Alpha/security](https://github.com/ngkyann/Alpha/security) trước khi công bố chi tiết khai thác rộng rãi.
