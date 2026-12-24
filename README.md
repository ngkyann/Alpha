<div align="center">

<img src="assets/images/alpha_logo.png" alt="Alpha Logo" width="96" height="96" />

# Alpha

**Trợ lý AI đa nền tảng — Local-First, BYOK & điều phối thông minh**

[![Version](https://img.shields.io/badge/version-1.1.0%2B2-2563eb?style=flat-square)](https://github.com/ngkyann/Alpha)
[![Flutter](https://img.shields.io/badge/Flutter-%3E%3D3.44.0-02569B?style=flat-square&logo=flutter&logoColor=white)](https://flutter.dev)
[![Dart](https://img.shields.io/badge/Dart-%3E%3D3.12.0-0175C2?style=flat-square&logo=dart&logoColor=white)](https://dart.dev)
[![Platforms](https://img.shields.io/badge/platforms-Android%20%7C%20iOS%20%7C%20Web%20%7C%20Windows%20%7C%20Linux%20%7C%20macOS-475569?style=flat-square)](#ma-trận-nền-tảng)
[![License](https://img.shields.io/badge/license-Source--Available%20v1.1-dc2626?style=flat-square)](LICENSE)

[**Trang web chính thức (alpha-bet.pages.dev)**](https://alpha-bet.pages.dev) •
[**Kho mã nguồn (GitHub)**](https://github.com/ngkyann/Alpha) •
[**Giấy phép (LICENSE v1.1)**](LICENSE) •
[**Hướng dẫn sử dụng**](docs/GUIDE_VI.md) •
[**Nhật ký thay đổi**](CHANGELOG.md)

</div>

---

## Mục lục

- [Tổng quan](#tổng-quan)
- [Kiến trúc & luồng dữ liệu](#kiến-trúc--luồng-dữ-liệu)
- [Tính năng nổi bật (`v1.1.0+2`)](#tính-năng-nổi-bật-v1102)
- [Ma trận nền tảng](#ma-trận-nền-tảng)
- [Phím tắt mặc định (`v2`)](#phím-tắt-mặc-định-v2)
- [Bảo mật & quyền riêng tư](#bảo-mật--quyền-riêng-tư)
- [Cấu trúc thư mục](#cấu-trúc-thư-mục)
- [Cài đặt, kiểm thử & biên dịch](#cài-đặt-kiểm-thử--biên-dịch)
- [Tự động phát hành bằng GitHub Actions](#tự-động-phát-hành-bằng-github-actions)
- [Câu hỏi thường gặp (FAQ)](#câu-hỏi-thường-gặp-faq)
- [Lộ trình `v1.2.0` (đang lên kế hoạch)](#lộ-trình-v120-đang-lên-kế-hoạch)
- [Bản quyền & giấy phép (Source-Available v1.1)](#bản-quyền--giấy-phép-source-available-v11)

---

## Tổng quan

**Alpha** là ứng dụng trợ lý AI đa nền tảng (**Android, iOS, Web, Windows, Linux, macOS**) xây dựng theo triết lý **Local-First & BYOK (Bring Your Own Key)**: mọi API key, lịch sử hội thoại, nhánh phiên bản, bộ nhớ dài hạn, kỹ năng (`SKILL.md`) và bảng thống kê P/P đều nằm trực tiếp trên thiết bị của bạn.

Mã nguồn Alpha được công khai theo giấy phép **Source-Available v1.1 (`Non-Commercial Research & Security Audit License`)** tại [github.com/ngkyann/Alpha](https://github.com/ngkyann/Alpha) nhằm **minh bạch hóa kiến trúc**, giúp cộng đồng tự kiểm chứng tính an toàn/bảo mật, học hỏi và nghiên cứu cá nhân — **không phải giấy phép mã nguồn mở OSI**.

---

## Kiến trúc & luồng dữ liệu

```mermaid
flowchart LR
    User["Thiết bị người dùng"] --> UI["Alpha UI (Flutter)"]
    UI --> Store["Kho khóa mã hóa (flutter_secure_storage)"]
    UI --> DB["SQLite cục bộ (hội thoại, nhánh 1/2, skills, memory, stats)"]
    UI --> Local["Alpha AI Local (.gguf — Native only)"]
    UI --> API["Cổng API cục bộ (127.0.0.1:11480/v1)"]
    UI -->|"Gửi trực tiếp (KHÔNG qua proxy của Alpha)"| Cloud["Nhà cung cấp AI bạn cấu hình (Gemini, OpenAI, OpenRouter, NVIDIA NIM, ...)"]
```

- **Không có máy chủ trung gian của Alpha:** prompt và tệp đính kèm đi thẳng từ thiết bị của bạn tới nhà cung cấp AI bạn chọn (hoặc xử lý hoàn toàn offline bằng `Alpha AI` trên bản native).
- **Đồng bộ phiên bản tự động:** `AppVersion` đọc trực tiếp trường `version:` trong [`pubspec.yaml`](pubspec.yaml) lúc khởi động ứng dụng — chỉ cần đổi `version:` một nơi là toàn app, JSON backup và GitHub Actions đều nhận cùng phiên bản.

---

## Tính năng nổi bật (`v1.1.0+2`)

| Nhóm tính năng | Mô tả chi tiết |
| :--- | :--- |
| **Đa nhà cung cấp (không cần nhập URL)** | Hỗ trợ sẵn **Google Gemini, OpenAI (ChatGPT), Anthropic (Claude), OpenRouter, NVIDIA NIM, Groq, Cerebras, DeepSeek, xAI (Grok), Perplexity, Alibaba Qwen, Mistral AI, GitHub Models, Hugging Face, Cohere, SambaNova, Together AI, Ollama (Local)** và **OpenAI-Compatible** tùy chỉnh; tự nhận diện tiền tố API key. |
| **Lọc model 0-token & xoay vòng key** | Quét danh sách model từ metadata `GET /models` (không phát sinh prompt ẩn tốn token), sửa nhãn `helium` tối đa 2 nhãn (`Free`/`Paid` + `Chat`/`Reasoning`/`Vision`); hỗ trợ **Fallback thông minh**, **Xoay đều** và **Theo thứ tự ưu tiên**. |
| **2 ngăn API key (`Ngăn 1` & `Ngăn 2 • Paid`)** | **Ngăn 1** bắt buộc có trước (nhận key Free hoặc Paid cho prompt thường). **Ngăn 2** chỉ nhận key trả phí, được AI điều phối ưu tiên khi phát hiện prompt chứa thông tin cá nhân/nhạy cảm. |
| **AI Local (`Alpha AI`) & chấm điểm P/P** | Chấm điểm P/P (`0–100`, hạng `S/A/B/C`) để tự chọn model tốt nhất ở chế độ **Tự động**, chạy chat ngoại tuyến trên bản native ở chế độ **Local** và cho phép **Trích xuất / Nhập / Khôi phục model `.gguf`** (stream copy, kiểm tra magic header `GGUF`, tự rollback nếu file lỗi). |
| **Skills (`find-skills`), Progressive Disclosure & Duyệt web realtime** | Chuẩn `SKILL.md` tương thích Claude, tìm repo GitHub đa đường dẫn, Import/Export `.md` & `.json`, Native Web Search (`Gemini googleSearch`, `OpenAI web_search_options`, `OpenRouter :online` có fallback) và vòng lặp 4 tool (`web_search`, `fetch_url`, `search_skills`, `install_skill` kèm thẻ xác nhận bắt buộc). |
| **Auto-Recall, Auto-Branch (`1/2`, `2/2`) & So sánh `A/B`** | Chỉnh sửa prompt ngay tại chỗ (Inline Edit) kèm chọn đổi model, đủ 4 tổ hợp `Auto-Branch × Auto-Recall`, nút **`A/B`** duy nhất (So sánh đồng thời & So sánh khác biệt), nhánh hội thoại nén ngữ cảnh độc lập, tách thao tác **Mobile** (chạm sao chép / nhấn giữ) và **Laptop/PC** (giữ hàng nút + chuột phải). |
| **Cuộc trò chuyện tạm thời (`24h`)** | Nút đồng hồ cát động ngay trên **TopBar** (cát chảy khi bật, đứng yên khi tắt; trên điện thoại chỉ hiện ở sảnh chính), sảnh & khung nhập màu hổ phách riêng biệt, tự xóa sau `24h`, cảnh báo cam `< 3h`, gia hạn `+1 ngày` (1 lần/ngày) hoặc chuyển vĩnh viễn. |
| **Bong bóng chat AI & `WakeWordService`** | Bong bóng nổi tự ẩn cạnh sau `5s` (`tucked` → chạm 1 `awake` → chạm 2 `expanded`, bọc `Overlay` riêng tránh crash tooltip trên Windows/Web). Dịch vụ khẩu lệnh tiếng Anh (`"Hey Alpha"`) đã sẵn sàng validate & sinh `keywords.txt` cho `sherpa_onnx`. |
| **Chế độ `Chat Mode` / `Dev Mode` & Cài đặt dọc** | Danh sách Cài đặt dọc 10 mục mở từ thanh bên hoặc `Ctrl + K`; `Chat Mode` gọn nhẹ dùng ngay, `Dev Mode` mở đủ công cụ chuyên sâu mà không mất dữ liệu khi chuyển qua lại; dọn gọn thanh TopBar và menu `...`. |
| **Nén ngữ cảnh, Draft riêng & JSON Backup** | Cảnh báo khi ngữ cảnh đầy, giữ tối đa `10%` prompt gần nhất (hoặc bỏ qua để chat tiếp); lưu nháp riêng từng cuộc trò chuyện; xuất/nhập hội thoại `.json` đa nền tảng. |
| **Cổng API cục bộ chuẩn OpenAI** | Máy chủ HTTP nội bộ tại `127.0.0.1:11480` hỗ trợ `/health`, `/v1/models`, `/v1/stats`, `/v1/chat/completions` (`model: "alpha/auto"`) cho `curl`, Python, VSCode Continue, Cursor, n8n. |
| **Giao diện & ngôn ngữ** | Theme **Theo hệ thống / Sáng / Tối / Xám**, cỡ chữ **Nhỏ / Tiêu chuẩn / Lớn**, song ngữ **Tiếng Việt & English**. |

---

## Ma trận nền tảng

| Nền tảng | Artifact từ CI | AI Local (`.gguf`) | Kho lưu trữ khóa | Trạng thái Bong bóng / Wake Word |
| :--- | :--- | :--- | :--- | :--- |
| **Android** (`minSdk 24`) | `*.apk` (`--split-per-abi`) | Có (tùy chọn nhúng) | Android Keystore (`AES-GCM`) | Bong bóng trong app *(overlay OS & KWS native cần bổ sung)* |
| **iOS** (`>= 13.0`) | Tự build *(đã gỡ khỏi CI)* | Có (tùy chọn nhúng) | iOS Keychain | Bong bóng trong app *(iOS cấm overlay OS & nghe ngầm)* |
| **Web** | `alpha-web-<tag>.zip` + `_headers` | **Không** (tự loại khỏi build) | Web Crypto + `localStorage` | Bong bóng góc trình duyệt *(không có server API cục bộ)* |
| **Windows** | `alpha-windows-<tag>.zip` | Có (tùy chọn nhúng) | Windows DPAPI / Credential Manager | Bong bóng trong app *(KWS native chưa nhúng)* |
| **Linux** | `alpha-linux-<tag>.tar.gz` | Có (tùy chọn nhúng) | `libsecret` | Bong bóng trong app *(KWS native chưa nhúng)* |
| **macOS** (`>= 10.15`) | Tự build *(đã gỡ khỏi CI)* | Có (tùy chọn nhúng) | macOS Keychain | Bong bóng trong app *(KWS native chưa nhúng)* |

---

## Phím tắt mặc định (`v2`)

| Phím tắt | Chức năng |
| :--- | :--- |
| `Ctrl + K` | Mở **Command Palette** toàn app (tìm kiếm nhanh, bật/tắt cài đặt trực tiếp & xem `Help`) |
| `Ctrl + U` | Tải tệp đính kèm |
| `Ctrl + F` | Tìm kiếm tin nhắn trong hội thoại hiện tại |
| `Ctrl + J` | Tạo cuộc trò chuyện mới |
| `Ctrl + D` | Xóa cuộc trò chuyện hiện tại |
| `Ctrl + B` | Tạo nhánh hội thoại từ prompt cuối cùng |
| `Ctrl + M` | Nén ngữ cảnh |
| `Ctrl + E` | Xuất hội thoại hiện tại ra JSON |
| `Ctrl + I` | Mở Thống kê model & P/P |
| `Ctrl + G` | Mở Skills Hub |
| `Esc` | Ưu tiên đóng trang/hộp thoại đang mở; nếu đang ở màn hình chat thì đóng/mở thanh bên |

---

## Bảo mật & quyền riêng tư

| Hạng mục | Biện pháp đã áp dụng |
| :--- | :--- |
| **Lưu trữ bí mật** | Mã hóa API key pool & Bearer token qua `flutter_secure_storage`, tự di trú và xóa plaintext cũ khỏi `SharedPreferences`. |
| **Chặn HTTP không an toàn** | Android cấu hình `cleartextTrafficPermitted="false"` mặc định (`network_security_config.xml`), chỉ mở ngoại lệ cho `localhost`, `127.0.0.1`, `10.0.2.2`. |
| **Chống SSRF & redirect độc hại** | `SsrfGuard` kiểm tra IPv4 không chuẩn (`127.1`, `0x7f000001`, `2130706433`, `0177.0.0.1`), CGNAT, IPv6 riêng/link-local/mapped (`::ffff:127.0.0.1`), kiểm tra DNS trên native và `followRedirects = false` (tối đa 3 hop) cho `fetch_url` & tải skill. |
| **Gia cố Local API Gateway** | Token 256-bit (`Random.secure()`), so sánh thời gian hằng (`constantTimeEquals`), gỡ wildcard CORS `*`, giới hạn body `2 MB` (HTTP `413`), trả HTTP `400` cho JSON lỗi, ẩn lỗi nội bộ ở HTTP `500`, cảnh báo khi bật LAN. |
| **Che khóa bí mật trong log/lỗi** | `AiErrorClassifier.redactSecrets` che khóa API (`AIza...`, `AQ....`, `sk-...`, `nvapi-...`, `gsk_...`, `xai-...`, `pplx-...`, `hf_...`, `gh*_...`, `alpha_...`), `Bearer ...` và tham số URL nhạy cảm trước khi lưu hoặc ghi log. |
| **Chống ZIP bomb & quá tải file** | `ArchiveUtils` giới hạn `<= 500` mục, `<= 10 MB`/file, `<= 25 MB` tổng, tỷ lệ nén `<= 50x`. Giới hạn nhập `SKILL.md`/`.json` `<= 2 MB`, backup hội thoại JSON `<= 50 MB`. |
| **Hardening khác** | Làm sạch `attachmentId` + kiểm tra `p.isWithin`, header bảo mật Web (`web/_headers`, `no-referrer`, `nosniff`), công tắc tắt tự cập nhật `ATL` (kèm xác minh SHA-256 tùy chọn), quyền tối thiểu trên GitHub Actions (`permissions: contents: read`). |

---

## Cấu trúc thư mục

```text
app/
├── .github/workflows/release.yml   # CI/CD tự gắn tag, build 6 nền tảng & tạo Release
├── android/  ios/  web/  windows/  linux/  macos/
├── assets/
│   ├── images/alpha_logo.png
│   └── models/Monitor.gguf         # Gitignored — chỉ đóng gói ở bản native
├── docs/                           # GUIDE_VI, TERMS_OF_USE, PRIVACY_POLICY, SECURITY, ACHIEVEMENT_REPORT_VI
├── lib/
│   ├── core/                       # AppVersion (đọc pubspec.yaml), constants, theme, locale, policies
│   ├── l10n/                       # Song ngữ vi / en (ARB)
│   ├── models/                     # Conversation, ChatMessage, ApiKeyAccount, AiGenerationConfig, ...
│   ├── platform/                   # FileBridge & SsrfGuard (conditional IO vs Web)
│   ├── screens/                    # ChatScreen, SettingsScreen, SkillsHubScreen, ModelStatsScreen, ApiBridgeScreen
│   ├── services/                   # Rotation, Discovery, Orchestrator, SecureSecretStore, Tools, Local AI, ...
│   └── widgets/                    # Composer, MessageBubble, AnimatedHourglassIcon, FloatingChatBubble, ...
├── test/                           # Unit, service, l10n, smoke & widget tests
├── web/_headers                    # Security headers cho Cloudflare Pages
└── pubspec.yaml                    # Nguồn phiên bản duy nhất (single source of truth)
```

---

## Cài đặt, kiểm thử & biên dịch

### Yêu cầu môi trường
- **Flutter:** `>=3.44.0` • **Dart SDK:** `>=3.12.0 <4.0.0`
- **Android:** JDK `21`, Android `minSdk = 24` *(đã gỡ đường dẫn `org.gradle.java.home` cứng khỏi `android/gradle.properties`; trên máy cá nhân có thể đặt qua `flutter config --jdk-dir`)*
- **Linux:** `clang`, `cmake`, `ninja-build`, `pkg-config`, `libgtk-3-dev`, `liblzma-dev`, `libsecret-1-dev`
- **macOS / iOS:** Xcode trên macOS (`iOS >= 13.0`, `macOS >= 10.15`)

### Cài đặt & chạy kiểm thử

```powershell
flutter pub get --offline
flutter gen-l10n
flutter analyze --no-pub
flutter test --no-pub -r expanded
```

### Biên dịch bản phát hành (Release Build)

```powershell
flutter build web --release                       # Tự bỏ qua Monitor.gguf
flutter build windows --release
flutter build linux --release
flutter build macos --release
flutter build ios --release --no-codesign         # Bản không ký chứng chỉ
flutter build apk --release --split-per-abi       # Khuyến nghị giảm dung lượng
flutter build appbundle --release                 # Google Play
```

---

## Tự động phát hành bằng GitHub Actions

Workflow [`.github/workflows/release.yml`](.github/workflows/release.yml) chạy tự động mỗi khi đẩy thay đổi [`pubspec.yaml`](pubspec.yaml) lên nhánh **`main`** (hoặc chạy thủ công qua `workflow_dispatch`):

1. Đọc `version:` từ `pubspec.yaml` (ví dụ `1.1.0+2` → tag `v1.1.0`). Nếu tag chưa tồn tại trên GitHub, tự tạo & đẩy tag.
2. Build song song đủ **4 nền tảng CI** (**Web**, **Android split-per-abi**, **Windows**, **Linux**). *(macOS và iOS đã gỡ khỏi CI để tránh cancel/skip release; vẫn có thể tự build cục bộ bằng Xcode.)*
3. Kiểm tra bản Web không chứa `.gguf` và có đủ file `_headers`.
4. Nếu bạn đặt repository secret **`LOCAL_AI_MODEL_URL`**, các bản native sẽ tự tải và nhúng `assets/models/Monitor.gguf`; nếu để trống, CI tự bỏ qua asset model này để build không lỗi.
5. Gom toàn bộ artifact và đăng lên **GitHub Release** tương ứng *(khi chạy tay `workflow_dispatch`, nếu tag đã tồn tại thì CI vẫn build lại và cập nhật file lên Release hiện có)*.

> **Lưu ý về trigger tự động:** Workflow có bộ lọc `paths: - pubspec.yaml`, nên **chỉ tự kích hoạt khi push thay đổi `pubspec.yaml` lên `main`** (push chỉ sửa `README.md`, `LICENSE`, `docs/*` hay code khác sẽ không tự chạy release — muốn chạy thủ công hãy dùng tab **Actions → Run workflow**).

---

## Câu hỏi thường gặp (FAQ)

- **API key của tôi có bị gửi về máy chủ Alpha không?** Không. Alpha không có backend trung gian; khóa được mã hóa cục bộ trên thiết bị và chỉ gửi trực tiếp tới provider bạn cấu hình.
- **Tại sao bản Web không dùng được `Local` mode?** Vì mô hình `.gguf` (~610 MB) rất nặng trên trình duyệt; file này được tách khỏi Web build ngay trong `pubspec.yaml`.
- **Tại sao bản Web có cảnh báo về lưu trữ khóa?** Trên trình duyệt, `flutter_secure_storage` dựa trên Web Crypto + `localStorage`, nên vẫn có rủi ro nếu trình duyệt bị XSS. Nếu ưu tiên bảo mật cao nhất cho API key, hãy dùng bản Native (Android/iOS/Windows/Linux/macOS).
- **Bản macOS và iOS có tải sẵn trên GitHub Release không?** Hiện CI chỉ phát hành tự động **Web, Android, Windows và Linux**. Mã nguồn vẫn giữ đầy đủ thư mục `macos/` và `ios/` để bạn tự biên dịch bằng Xcode khi cần.
- **Tính năng gọi `"Hey Alpha"` đã nghe micro offline sẵn chưa?** Dịch vụ validate và sinh `keywords.txt` (`WakeWordService`) đã hoàn thiện, nhưng plugin `sherpa_onnx` và binary mô hình KWS tiếng Anh chưa được đóng gói sẵn trong repo.

---

## Lộ trình `v1.2.0` (đang lên kế hoạch)

- Sảnh trống Desktop đưa `Composer` ra giữa màn hình kiểu ChatGPT/Gemini kèm hào quang màu logo lan tỏa cho cả Desktop & Mobile.
- Hệ thống **`AlphaIcons`** phương án lai (icon bo tròn `Lucide`/`Phosphor` + icon thương hiệu tự vẽ `CustomPainter`) và hệ thống animation trượt/mở mượt.
- Sidebar thu gọn dạng dải icon (giữ logo Alpha + icon tiện ích), nút tìm kiếm `Ctrl + K` cạnh logo, dọn gọn menu `...`, chọn key `Auto / Free / Paid Only` trong `Select AI Model`.
- Trung tâm **`Lưu trữ`** (hạn mức `1–64 GB`, tab `Ảnh / Thư mục / Trò chuyện`, nén toàn bộ dạng `.azip`/`.alpha.zip`) và **`Module`** (`Skills / Plugins nội bộ gồm ATL / Link`).
- Nâng cấp **`Local API Gateway`** (allowlist origin trỏ cầu nối về `https://alpha-bet.pages.dev/app/alpha/`), menu `+` của `Composer` mở rộng, và **lời chào real-time + `Memory Summary` cục bộ** có công tắc tách biệt quyền ảnh hưởng hội thoại.

---

## Tài liệu liên quan

- **Website chính thức:** [https://alpha-bet.pages.dev](https://alpha-bet.pages.dev)
- **Kho mã nguồn:** [https://github.com/ngkyann/Alpha](https://github.com/ngkyann/Alpha)
- **Giấy phép (Source-Available v1.1):** [LICENSE](LICENSE)
- **Hướng dẫn sử dụng:** [docs/GUIDE_VI.md](docs/GUIDE_VI.md)
- **Điều khoản sử dụng:** [docs/TERMS_OF_USE.md](docs/TERMS_OF_USE.md)
- **Chính sách quyền riêng tư:** [docs/PRIVACY_POLICY.md](docs/PRIVACY_POLICY.md)
- **Báo cáo bảo mật:** [docs/SECURITY.md](docs/SECURITY.md)
- **Nhật ký thay đổi:** [CHANGELOG.md](CHANGELOG.md)

---

## Bản quyền & giấy phép (Source-Available v1.1)

> **Lưu ý quan trọng:** Alpha sử dụng giấy phép **Source-Available v1.1 (`Non-Commercial Research & Security Audit License`)** — **không phải** giấy phép mã nguồn mở OSI.

| Được phép | Nghiêm cấm (nếu chưa có văn bản đồng ý từ `ngkyann`) |
| :--- | :--- |
| Đọc, xem và tự kiểm chứng an toàn/bảo mật mã nguồn | Sử dụng thương mại, SaaS, dịch vụ thu phí hoặc chèn quảng cáo |
| Clone về học hỏi, nghiên cứu cá nhân phi thương mại | Phân phối lại, mirror, bán, cho thuê hoặc đăng lại lên kho ứng dụng / web tải bên thứ ba |
| Tự biên dịch bản gốc chưa chỉnh sửa cho thiết bị cá nhân | Fork công khai, clone, rebrand, bọc app, hoặc tạo sản phẩm cạnh tranh |
| Duy trì bản riêng tư để kiểm toán hoặc gửi PR về repo gốc | Sửa đổi/tắt cơ chế bảo mật rồi phát tán như bản Alpha chính thức |
| Báo cáo lỗi/lỗ hổng bảo mật có trách nhiệm | Thu thập mã nguồn, tài liệu hoặc asset để huấn luyện/fine-tune mô hình AI/ML |
| | Xóa ghi công tác giả `ngkyann`, logo/nhận diện thương hiệu hoặc thông báo bản quyền |

Các thư viện bên thứ ba ([`pubspec.yaml`](pubspec.yaml)) và trọng số mô hình đi kèm tiếp tục tuân theo giấy phép gốc của từng dự án tương ứng. Toàn văn điều khoản pháp lý nằm tại [LICENSE](LICENSE).

---

<div align="center">
<sub>Copyright © 2026 <strong>ngkyann</strong>. All rights reserved. • <a href="https://alpha-bet.pages.dev">alpha-bet.pages.dev</a> • <a href="https://github.com/ngkyann/Alpha">GitHub</a></sub>
</div>
