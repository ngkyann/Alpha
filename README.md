<div align="center">

<img src="assets/images/alpha_logo.png" alt="Alpha Logo" width="96" height="96" />

# Alpha

**Trợ lý AI đa nền tảng — Local-First, BYOK & điều phối thông minh**

[![Version](https://img.shields.io/badge/version-1.1.0%2B2-2563eb?style=flat-square)](https://github.com/ngkyann/Alpha)
[![Flutter](https://img.shields.io/badge/Flutter-%3E%3D3.41.0-02569B?style=flat-square&logo=flutter&logoColor=white)](https://flutter.dev)
[![Platforms](https://img.shields.io/badge/platforms-Android%20%7C%20iOS%20%7C%20Web%20%7C%20Windows%20%7C%20Linux%20%7C%20macOS-475569?style=flat-square)](#yêu-cầu-môi-trường-build)
[![License](https://img.shields.io/badge/license-Source--Available-dc2626?style=flat-square)](LICENSE)

[**Trang web chính thức (alpha-bet.pages.dev)**](https://alpha-bet.pages.dev) •
[**Kho mã nguồn (GitHub)**](https://github.com/ngkyann/Alpha) •
[**Giấy phép (LICENSE)**](LICENSE) •
[**Hướng dẫn sử dụng**](docs/GUIDE_VI.md)

</div>

---

## Tổng quan

**Alpha** là ứng dụng trợ lý AI đa nền tảng (**Android, iOS, Web, Windows, Linux, macOS**) được thiết kế theo triết lý **Local-First & BYOK (Bring Your Own Key)**: mọi API key, lịch sử hội thoại, nhánh phiên bản, bộ nhớ dài hạn và thống kê đều nằm trên chính thiết bị của bạn.

Mã nguồn Alpha được công khai theo giấy phép **Source-Available (Non-Commercial Research & Security Audit License)** tại [github.com/ngkyann/Alpha](https://github.com/ngkyann/Alpha) nhằm **minh bạch hóa cách hoạt động**, cho phép cộng đồng tự kiểm chứng tính an toàn bảo mật, học hỏi và nghiên cứu cá nhân — **không phải giấy phép mã nguồn mở OSI cho phép sao chép thương mại hay phân phối lại**.

- **Website chính thức:** [https://alpha-bet.pages.dev](https://alpha-bet.pages.dev)
- **Repository:** [https://github.com/ngkyann/Alpha](https://github.com/ngkyann/Alpha)
- **Phiên bản phát hành hiện tại:** `v1.1.0+2`

---

## Tính năng chính (`v1.1.0`)

| Nhóm tính năng | Chi tiết |
| :--- | :--- |
| **Đa nhà cung cấp (không cần URL)** | Hỗ trợ sẵn **Google Gemini, OpenAI (ChatGPT), Anthropic (Claude), OpenRouter, NVIDIA NIM, Groq, Cerebras, DeepSeek, xAI (Grok), Perplexity, Alibaba Qwen, Mistral AI, GitHub Models, Hugging Face, Cohere, SambaNova, Together AI, Ollama (Local)** và **OpenAI-Compatible** tùy chỉnh; tự nhận diện prefix API key. |
| **Lọc model 0-token & xoay vòng key** | Quét danh sách model qua metadata `GET /models` (không phát sinh prompt ẩn tốn token), phân loại Text-out / Image / Video / Audio / Embedding, lọc Miễn phí / Nhìn ảnh / Suy luận; hỗ trợ **Fallback thông minh**, **Xoay đều** và **Theo thứ tự ưu tiên**. |
| **2 ngăn API key (`Ngăn 1` & `Ngăn 2 • Paid`)** | **Ngăn 1** bắt buộc có trước (nhận key Free hoặc Paid cho prompt thường). **Ngăn 2** chỉ nhận key trả phí và được AI Local ưu tiên điều phối khi prompt chứa thông tin cá nhân/nhạy cảm. |
| **AI Local (`Alpha AI`) & chấm điểm P/P** | Mô hình cục bộ **`Alpha AI`** (hỗ trợ **Trích xuất / Nhập / Khôi phục model `.gguf`** kiểm tra header `GGUF` + auto-rollback) phân loại ngữ cảnh, chấm điểm P/P (`0–100`, hạng `S/A/B/C`) để tự chọn model phù hợp nhất ở chế độ **Tự động**, hỗ trợ chat ngoại tuyến ở chế độ **Local** (native) hoặc chọn cụ thể ở chế độ **Thủ công**. |
| **Skills (`find-skills`), Progressive Disclosure & Duyệt web realtime** | Tương thích chuẩn `SKILL.md`, tìm repo GitHub đa đường dẫn, Import/Export `.md` & `.json`, Native Web Search có fallback + vòng lặp 4 tool (`web_search`, `fetch_url`, `search_skills`, `install_skill` kèm thẻ xác nhận bắt buộc). |
| **Auto-Recall, Auto-Branch (`1/2`, `2/2`) & So sánh `A/B`** | Sửa prompt trực tiếp tại chỗ kèm đổi model, đủ 4 tổ hợp `Auto-Branch × Auto-Recall`, nút `A/B` duy nhất (So sánh đồng thời & So sánh khác biệt), nhánh hội thoại nén ngữ cảnh độc lập, tách thao tác Mobile vs Laptop/PC. |
| **Cuộc trò chuyện tạm thời (`24h`) & Bong bóng chat AI** | Nút đồng hồ cát động ngay trên thanh TopBar (cát chảy khi bật, đứng yên khi tắt; trên điện thoại chỉ hiện ở sảnh chính), sảnh & khung nhập riêng màu hổ phách, tự xóa sau `24h`, cảnh báo cam `< 3h`, gia hạn `+1 ngày` (1 lần/ngày) hoặc chuyển vĩnh viễn; Bong bóng chat AI nổi tự ẩn `5s` (2 chạm, có `Overlay` riêng) và `WakeWordService` tiếng Anh (`"Hey Alpha"` — cần nhúng thêm binary `sherpa_onnx` KWS để kích hoạt nghe mic offline). |
| **Chế độ `Chat Mode` / `Dev Mode` & Phím tắt `v2`** | Cài đặt danh sách dọc 10 mục (mở từ thanh bên hoặc `Ctrl + K`), thanh TopBar tinh gọn, tách rõ `Chat Mode` (gọn, dùng ngay) và `Dev Mode` (đầy đủ công cụ nâng cao), `Ctrl + K` Command Palette toàn app kèm mục `Help`, ưu tiên `Esc` thông minh. |
| **Nén ngữ cảnh & JSON Backup** | Cảnh báo khi ngữ cảnh đầy, giữ tối đa `10%` số prompt gần nhất (hoặc cho phép chat tiếp nếu từ chối); xuất/nhập hội thoại `.json` đa nền tảng. |
| **Lệnh tắt & phím tắt tùy biến** | Tạo/ghim lệnh `/...` dạng chip 1 chạm trên Mobile/PC và tùy chỉnh phím tắt bàn phím trên Desktop/Web. |
| **Cổng API cục bộ chuẩn OpenAI** | Chạy HTTP server nội bộ tại `127.0.0.1:11480` với xác thực Bearer token và các endpoint `/health`, `/v1/models`, `/v1/stats`, `/v1/chat/completions` (`model: "alpha/auto"`). |
| **Giao diện đa nền tảng** | Hỗ trợ chế độ giao diện **Theo hệ thống / Sáng / Tối / Xám**, cỡ chữ **Nhỏ / Tiêu chuẩn / Lớn**, song ngữ **Tiếng Việt & English**. |

---

## Kiến trúc Local-First, Bảo mật & Quyền riêng tư

| Dữ liệu / Cơ chế | Nơi lưu trữ / Bảo vệ |
| :--- | :--- |
| API key & Bearer token API cục bộ | Mã hóa qua `flutter_secure_storage` (Android Keystore, iOS/macOS Keychain, Windows DPAPI, Linux `libsecret`; tự động di trú và xóa bản cũ khỏi `SharedPreferences`). *(Trên Web phụ thuộc Web Crypto + `localStorage` của trình duyệt.)* |
| Lịch sử SQLite, nhánh hội thoại, tệp đính kèm, bộ nhớ AI, `SKILL.md`, thống kê P/P | Lưu **cục bộ** trên thiết bị người dùng; kiểm soát đường dẫn `attachmentId`, giới hạn kích thước file nhập (`SKILL.md` `<= 2 MB`, JSON `<= 50 MB`) và chống ZIP bomb. |
| Kết nối mạng & duyệt web tool | Gửi **trực tiếp** từ thiết bị tới provider bạn cấu hình. Android tắt HTTP cleartext mặc định (chỉ mở `localhost`/`127.0.0.1`/`10.0.2.2`), kiểm tra SSRF + DNS + chuyển hướng tối đa 3 hop, che khóa bí mật khỏi log/thẻ lỗi, tùy chọn tắt tự động cập nhật `ATL` (kèm hỗ trợ xác minh SHA-256). |
| Cổng API cục bộ & Web headers | Token 256-bit (`Random.secure()`), so sánh thời gian hằng, bỏ wildcard CORS `*`, giới hạn body `2 MB` (HTTP `413`), cảnh báo HTTP không mã hóa khi bật LAN, kèm `web/_headers` cho Cloudflare Pages. |
| Máy chủ theo dõi / proxy trung gian của Alpha | **Không có** — ứng dụng không thu thập hay lưu giữ key/nội dung chat. |

---

## Yêu cầu môi trường build

- **Flutter:** `>=3.41.0`
- **Dart SDK:** `>=3.10.7 <4.0.0`
- **Android:** `minSdk = 24` (yêu cầu bởi `flutter_secure_storage` v11)
- **Linux:** cần thêm gói `libsecret-1-dev` (cùng `clang`, `cmake`, `ninja-build`, `pkg-config`, `libgtk-3-dev`, `liblzma-dev`)
- **Nền tảng hỗ trợ:** Android, iOS, Web, Windows, Linux, macOS
- **File model cục bộ (`.gguf`):** Bản native (Android, iOS, Windows, Linux, macOS) hỗ trợ đóng gói sẵn `assets/models/Monitor.gguf`; file `*.gguf` được tự động bỏ qua trong `.gitignore` khi đẩy lên Git. Bản **Web** không dùng AI Local (`Local` mode chỉ khả dụng trên nền tảng native).
- **Tự động phát hành qua GitHub Actions:** Workflow [`.github/workflows/release.yml`](.github/workflows/release.yml) tự gắn tag `v<version>` mỗi khi thay đổi `version:` trong `pubspec.yaml` trên `main`, build đủ **6 nền tảng** (**Web, Android APK tách ABI, Windows, Linux, macOS, iOS `.ipa` unsigned**) và tạo GitHub Release (có thể cấu hình secret `LOCAL_AI_MODEL_URL` nếu muốn đóng gói kèm `Monitor.gguf` trong bản CI native).

### Cài đặt & kiểm thử mã nguồn

```powershell
cd app
flutter pub get --offline
flutter gen-l10n
flutter analyze --no-pub
flutter test --no-pub -r expanded
```

### Biên dịch bản phát hành (Release Build)

```powershell
# Web
flutter build web --release

# Windows
flutter build windows --release

# Linux
flutter build linux --release

# macOS
flutter build macos --release

# iOS (không ký chứng chỉ)
flutter build ios --release --no-codesign

# Android APK (khuyến nghị tách ABI để giảm dung lượng tải)
flutter build apk --release --split-per-abi

# Android App Bundle (Google Play)
flutter build appbundle --release
```

---

## Tài liệu & liên kết chính thức

- **Website:** [https://alpha-bet.pages.dev](https://alpha-bet.pages.dev)
- **Kho mã nguồn:** [https://github.com/ngkyann/Alpha](https://github.com/ngkyann/Alpha)
- **Giấy phép (Source-Available):** [LICENSE](LICENSE)
- **Hướng dẫn sử dụng:** [docs/GUIDE_VI.md](docs/GUIDE_VI.md)
- **Điều khoản sử dụng:** [docs/TERMS_OF_USE.md](docs/TERMS_OF_USE.md)
- **Chính sách quyền riêng tư:** [docs/PRIVACY_POLICY.md](docs/PRIVACY_POLICY.md)
- **Hướng dẫn bảo mật:** [docs/SECURITY.md](docs/SECURITY.md)

---

## Bản quyền & giấy phép (Source-Available)

> **Lưu ý quan trọng:** Alpha sử dụng giấy phép **Source-Available (Non-Commercial Research & Security Audit License v1.0)** — **không phải** giấy phép mã nguồn mở OSI.

| Được phép | Nghiêm cấm (nếu chưa có văn bản đồng ý từ `ngkyann`) |
| :--- | :--- |
| Đọc, xem và tự kiểm chứng an toàn/bảo mật mã nguồn | Sử dụng cho mục đích thương mại, SaaS, dịch vụ thu phí hoặc chèn quảng cáo |
| Clone về học hỏi, nghiên cứu cá nhân và đánh giá phi thương mại | Phân phối lại, mirror, bán, cho thuê hoặc đăng lại bản build/mã nguồn |
| Tự biên dịch bản gốc chưa chỉnh sửa cho thiết bị cá nhân | Fork công khai, clone, đổi tên thương hiệu (rebrand) hoặc tạo sản phẩm cạnh tranh |
| Báo cáo lỗi/lỗ hổng bảo mật có trách nhiệm về repository chính thức | Xóa ghi công tác giả `ngkyann`, logo/nhận diện thương hiệu hoặc thông báo bản quyền |

Các thư viện bên thứ ba (`pubspec.yaml`) và trọng số mô hình đi kèm tiếp tục tuân theo giấy phép gốc của từng dự án tương ứng. Toàn văn điều khoản pháp lý nằm tại [LICENSE](LICENSE).

---

<div align="center">
<sub>Copyright © 2026 <strong>ngkyann</strong>. All rights reserved. • <a href="https://alpha-bet.pages.dev">alpha-bet.pages.dev</a> • <a href="https://github.com/ngkyann/Alpha">GitHub</a></sub>
</div>
