# Chính sách bảo mật / Security Policy — Alpha

## Các lớp bảo vệ tích hợp sẵn (`v1.1.0+2`)

1. **Kho khóa mã hóa (`flutter_secure_storage`):** API key pool và Bearer token của cổng API cục bộ được mã hóa qua Android Keystore (`minSdk = 24`, `AES-GCM`), iOS/macOS Keychain, Windows DPAPI và Linux `libsecret`. Dữ liệu plaintext cũ trong `SharedPreferences` tự động được di trú và xóa. *(Lưu ý: bản Web phụ thuộc Web Crypto + `localStorage` của trình duyệt.)*
2. **Lọc model 0-token & che khóa bí mật:** Quét model chỉ gọi endpoint metadata (`GET /models`, 0 prompt ẩn tốn token). `AiErrorClassifier.redactSecrets` che khóa API (`AIza...`, `AQ....`, `sk-...`, `nvapi-...`, `gsk_...`, `xai-...`, `pplx-...`, `hf_...`, `gh*_...`, `alpha_...`), `Bearer ...` và tham số URL nhạy cảm trước khi lưu thẻ lỗi hoặc ghi log.
3. **Chặn HTTP cleartext trên Android:** `network_security_config.xml` đặt `cleartextTrafficPermitted="false"` mặc định, chỉ mở ngoại lệ cho `localhost`, `127.0.0.1`, `10.0.2.2`.
4. **Chống SSRF & redirect độc hại:** `SsrfGuard` chặn IPv4 không chuẩn (`127.1`, `0x7f000001`, `2130706433`, `0177.0.0.1`), CGNAT (`100.64.0.0/10`), IPv6 riêng/link-local/mapped (`::ffff:127.0.0.1`), hostname nội bộ, kiểm tra DNS trên native và đặt `followRedirects = false` (tối đa 3 hop) cho công cụ `fetch_url` và tải skill.
5. **Gia cố Local OpenAI API Gateway:**
   - Mặc định chỉ lắng nghe `127.0.0.1` (bật LAN `0.0.0.0` hiện cảnh báo HTTP không mã hóa).
   - Token ngẫu nhiên **256-bit** (`Random.secure()`), so sánh theo **thời gian hằng** (`constantTimeEquals`), gỡ wildcard CORS `*`, giới hạn body **`2 MB`** (HTTP `413`), trả HTTP `400` cho JSON lỗi và ẩn thông báo lỗi nội bộ ở HTTP `500`.
6. **Chống ZIP bomb, traversal & quá tải file nhập:**
   - `ArchiveUtils` giới hạn `<= 500` mục, `<= 10 MB`/file, `<= 25 MB` tổng, tỷ lệ nén `<= 50x` và kiểm tra lại dung lượng thực tế sau giải nén.
   - `FileBridge.sanitizeAttachmentId` làm sạch ID và xác minh `p.isWithin(root, destinationPath)`.
   - Giới hạn nhập `SKILL.md`/`.json` `<= 2 MB`, backup hội thoại JSON `<= 50 MB`.
7. **Header Web, `ATL` & CI/CD:**
   - Bản Web kèm `web/_headers` (`nosniff`, `DENY`, `no-referrer`, `Permissions-Policy`) và meta tag trong `web/index.html`.
   - `AtlService` giới hạn dung lượng, lọc ký tự điều khiển, hỗ trợ xác minh SHA-256 tùy chọn và có công tắc tắt tự động cập nhật trong Cài đặt.
   - `.github/workflows/release.yml` đặt `permissions: contents: read` ở cấp workflow và chỉ cấp `contents: write` cho job gắn tag và đăng release.

## Khuyến nghị cho người dùng
- Không chụp ảnh màn hình lộ toàn bộ API key và không commit tệp chứa key lên Git.
- Luôn kiểm tra kỹ nội dung `SKILL.md` tải từ GitHub/URL ngoài trước khi bấm **Xác nhận cài đặt**.
- Chỉ bật chế độ LAN của Local API Gateway trên mạng nội bộ tin cậy và xoay token định kỳ.

## Báo cáo lỗ hổng bảo mật
Vui lòng báo cáo lỗ hổng một cách riêng tư và có trách nhiệm thông qua [https://github.com/ngkyann/Alpha](https://github.com/ngkyann/Alpha) trước khi công bố chi tiết khai thác rộng rãi.
