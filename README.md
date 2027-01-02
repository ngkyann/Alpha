<div align="center">

<img src="assets/images/alpha_logo.png" alt="Alpha Logo" width="96" height="96" />

# Alpha

**Trợ lý AI đa nền tảng — Local-First, BYOK & điều phối thông minh**

[![Version](https://img.shields.io/badge/version-2.0.1%2B8-2563eb?style=flat-square)](https://github.com/ngkyann/Alpha)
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
- [Tính năng nổi bật (`v2.0.1+8`)](#tính-năng-nổi-bật-v2018)
- [Ma trận nền tảng](#ma-trận-nền-tảng)
- [Yêu cầu hệ thống & dung lượng trống](#yêu-cầu-hệ-thống--dung-lượng-trống)
- [Phím tắt mặc định (`v2`)](#phím-tắt-mặc-định-v2)
- [Bảo mật & quyền riêng tư](#bảo-mật--quyền-riêng-tư)
- [Cấu trúc thư mục](#cấu-trúc-thư-mục)
- [Cài đặt, kiểm thử & biên dịch](#cài-đặt-kiểm-thử--biên-dịch)
- [Tự động phát hành bằng GitHub Actions](#tự-động-phát-hành-bằng-github-actions)
- [Câu hỏi thường gặp (FAQ)](#câu-hỏi-thường-gặp-faq)
- [Bản quyền & giấy phép (Source-Available v1.1)](#bản-quyền--giấy-phép-source-available-v11)

---

## Tổng quan

**Alpha** là ứng dụng trợ lý AI đa nền tảng (**Android, iOS, Web, Windows, Linux, macOS**) xây dựng theo triết lý **Local-First & BYOK (Bring Your Own Key)**: mọi API key, lịch sử hội thoại, nhánh phiên bản, tệp trong **Lưu trữ (`Storage`)**, **Hồ sơ cá nhân (`Memory Summary`)**, bộ nhớ dài hạn, `Module` (`Skills` / `Plugins` / `Link`) và bảng thống kê **`Model Analytics`** đều nằm trực tiếp trên thiết bị của bạn.

Mã nguồn Alpha được công khai theo giấy phép **Source-Available v1.1 (`Non-Commercial Research & Security Audit License`)** tại [github.com/ngkyann/Alpha](https://github.com/ngkyann/Alpha) nhằm **minh bạch hóa kiến trúc**, giúp cộng đồng tự kiểm chứng tính an toàn/bảo mật, học hỏi và nghiên cứu cá nhân — **không phải giấy phép mã nguồn mở OSI**.

---

## Kiến trúc & luồng dữ liệu

```mermaid
flowchart LR
    User["Thiết bị người dùng"] --> UI["Alpha UI (Flutter + AlphaIcons)"]
    UI --> Store["Kho khóa mã hóa (flutter_secure_storage)"]
    UI --> DB["SQLite cục bộ & Storage (.alpha.zip)"]
    UI --> Profile["Personal Intelligence (chỉ đọc chat thường)"]
    UI --> Local["Alpha AI Local (.gguf — Native only)"]
    UI --> API["Local API Gateway (127.0.0.1:11480/v1)"]
    API <-->|"Allowlist + PNA (không wildcard *)"| WebBridge["Web Bridge (alpha-bet.pages.dev/app/alpha/)"]
    UI -->|"Gửi trực tiếp (KHÔNG qua proxy của Alpha)"| Cloud["Nhà cung cấp AI bạn cấu hình"]
```

- **Không có máy chủ trung gian của Alpha:** prompt và tệp đính kèm đi thẳng từ thiết bị của bạn tới nhà cung cấp AI bạn chọn (hoặc xử lý hoàn toàn offline bằng `Alpha AI` trên bản native).
- **Đồng bộ phiên bản tự động:** `AppVersion` đọc trực tiếp trường `version:` trong [`pubspec.yaml`](pubspec.yaml) lúc khởi động ứng dụng — chỉ cần đổi `version:` một nơi là toàn app, `/health`, JSON backup và GitHub Actions đều nhận cùng phiên bản.

---

## Tính năng nổi bật (`v2.0.1+8`)

| Nhóm tính năng | Mô tả chi tiết |
| :--- | :--- |
| **Cold start sảnh chính, cử chỉ vuốt & gợi ý động** | Mở cold luôn vào sảnh chính; kéo xuống ở sảnh mở chat gần nhất, vuốt lên cuối cuộc trò chuyện tạo chat mới (`EdgePullAction`). `LobbySuggestionsService` chọn ngẫu nhiên 3 gợi ý từ kho `lobby_suggestions.json` (kết hợp có sẵn + thói quen cục bộ không đọc chat tạm `24h` + AI Local chạy ngầm làm mới khi sẵn sàng). |
| **Giao diện sảnh giữa, `AlphaIcons`, `word-less` & Theo mùa** | Trên máy tính, `Composer` đặt chính giữa khi sảnh trống kèm hào quang màu logo (`AmbientLogoGlow`) và `AlphaMotion` mượt; vùng đọc rộng `1080px`; **Sidebar thu gọn dạng dải icon `60px`**, mở nội tuyến `Settings` (dropdown ngôn ngữ nội tuyến) / `Module` / `Lưu trữ`. **4 gói icon khác biệt hình học:** `Alpha`, `Minimal`, `Seasonal`, `Flutter Default`. Áp dụng nguyên tắc **`word-less`** gọn chữ toàn app. |
| **Đa nhà cung cấp (không URL) & API Key / Paid** | Hỗ trợ sẵn **Google Gemini, OpenAI (ChatGPT), Anthropic (Claude), OpenRouter, NVIDIA NIM, Groq, Cerebras, DeepSeek, xAI (Grok), Perplexity, Alibaba Qwen, Mistral AI, GitHub Models, Hugging Face, Cohere, SambaNova, Together AI, Ollama (Local)** và **OpenAI-Compatible** tùy chỉnh; tự nhận diện tiền tố API key; nút **`API Key Manager`** bật/tắt nhanh từng key ngay trên thanh tiêu đề và nút **`Add API Key`** ở sảnh mở thẳng hộp nhập. |
| **Đua song song key miễn phí & lọc 0-token** | Quét danh sách model từ metadata `GET /models` (không phát sinh prompt ẩn tốn token), xoay **Fallback thông minh / Xoay đều / Thứ tự ưu tiên**. Ở chế độ `Auto`, **API Key** (Free/General) tự động đua song song tối đa `3` route để rút ngắn độ trễ phản hồi đầu tiên (**API Key Paid không bao giờ đua song song**). |
| **AI Local (`Alpha AI`) & `Model Analytics`** | Chấm điểm hiệu năng/chi phí (`0–100`, hạng `S/A/B/C`), chat ngoại tuyến trên bản native ở chế độ **Local** và **Trích xuất / Nhập / Khôi phục model `.gguf`** (stream copy, xác thực header `GGUF`, tự rollback khi lỗi — **chỉ hỗ trợ trên Windows, Linux và macOS**). Thẻ **`AI Local điều phối`** ẩn hoàn toàn trên Web, hỗ trợ ghi đè phân loại đồng bộ hai chiều và chuyển phân loại không reset/nhấp nháy. |
| **Trung tâm `Lưu trữ` (`.alpha.zip`)** | Quản lý toàn bộ **Ảnh / Thư mục / Trò chuyện** kèm dung lượng từng tệp, thanh tiến trình + **`%`**, và tổng hạn mức (**Web `1–5 GB`, mặc định `1 GB`**; **Native `5–50 GB`, mặc định `10 GB`**), xóa đồng bộ SQLite + ổ đĩa, xuất/nhập JSON và gói nén chuẩn ZIP **`.alpha.zip`** (chống ZIP bomb & path traversal). |
| **Trung tâm `Module` (`Skills` / `Plugins` / `Link`)** | Gồm **Skills** (`SKILL.md` chuẩn Claude, `find-skills` mặc định, tìm GitHub, Import/Export `.md`/`.json`), **Plugins nội bộ** (`ATL` có hộp thoại tra cứu chi tiết từng `[tag]`, `Tìm kiếm web`, `Nén ngữ cảnh`, `Cổng API cục bộ`, `Gọi trợ lý`) và **Link** (6 preset + bookmark `http://`/`https://` không giả lập OAuth). |
| **`Composer` nâng cao, dán ảnh, giới hạn `1M` & tốc độ nhả chữ** | Menu `+` mở rộng (**Dán từ bộ nhớ tạm**, **Chụp ảnh**, **Thư viện**, **Tải tệp**, **Thêm từ Lưu trữ** không nhân đôi dung lượng, **Tham chiếu đoạn chat khác** chỉ đọc, **Chèn Link nhanh**). Hỗ trợ **`Ctrl+V`/`Cmd+V` dán ảnh** (Windows/Android), chèn ảnh từ bàn phím mobile và **tự nén văn bản dài (`>= 1500` ký tự / `>= 30` dòng) thành tệp `.txt` tạm**. Gợi ý `/` (**`/summarize`, `/plan`, `/memory`, `/explain`**), **`Điều chỉnh AI`** với tốc độ nhả chữ `100–1000` kt/s và **giới hạn ngữ cảnh tùy chỉnh tối đa `1M`**. |
| **`Personal Intelligence` & Lời chào thời gian thực** | Lời chào ngẫu nhiên theo buổi/cuối tuần và lệch khung giờ mở app cục bộ (`usageHourCounts`); tự tổng hợp **`Memory Summary`** (`Cốt lõi`, `Lập trình & Dự án`, `Thói quen & Lịch trình`) **loại trừ tuyệt đối Cuộc trò chuyện tạm thời `24h`**. Công tắc tham chiếu vào prompt **mặc định TẮT**. |
| **Auto-Recall, Auto-Branch (`1/2`, `2/2`), Gom nhánh & Chat tạm `24h`** | Đủ 4 tổ hợp `Auto-Branch × Auto-Recall`, sửa prompt tại chỗ kèm đổi model, hộp thoại **`A/B`**, **gom các nhánh con cùng gốc thành 1 dòng gọn trên thanh bên** (nhấn badge `⑂` để bung/thu + nút chuyển nhánh nhanh `1/2` trong chat). Cuộc trò chuyện tạm thời có đồng hồ cát động trên TopBar, cảnh báo `< 3h`, gia hạn `+1 ngày` hoặc giữ vĩnh viễn. |
| **Bong bóng chat nổi & `WakeWordService`** | Trên **Android**, `AlphaOverlayService` (`SYSTEM_ALERT_WINDOW` + Foreground Service) cho phép **chat AI trực tiếp kiểu Zalo** bên ngoài app (kết nối lại Flutter `MethodChannel`), **tự ẩn khi vào app & tự hiện lại khi thoát app** nếu bật trong `Cài đặt`, và **giữ 5s để tắt**. Các nền tảng khác dùng overlay nội bộ kèm giữ 5s tắt. `WakeWordService` **mặc định TẮT**, bắt buộc xin quyền `RECORD_AUDIO` trước khi bật. |
| **`Local API Gateway` & Cầu nối Web** | Gateway OpenAI-compatible cục bộ (`127.0.0.1:11480/v1`) tùy chỉnh `defaultModel`, `defaultStream`, timeout `10–300s`, giới hạn body `256 KB – 8 MB`, allowlist **`Allowed Origins`** (chặn `*`), PNA preflight cho preset **`https://alpha-bet.pages.dev`**, 4 mẫu code (`curl`, `Python`, `JS/Fetch`, `Continue/Cursor`), `/health` + lọc log lỗi, và panel opt-in cho bản Web (`alpha-bet.pages.dev/app/alpha/`). |
| **Nút tải về trên Web (`Get App`) & Song ngữ** | Bản Web hiển thị nút tải ứng dụng Native ngay trên TopBar (bên trái đồng hồ cát); cỡ chữ **Nhỏ / Tiêu chuẩn / Lớn**, song ngữ **Tiếng Việt & English**. |

---

## Ma trận nền tảng

| Nền tảng | Artifact từ CI (Full / Lite) | AI Local (`.gguf`) | Kho lưu trữ khóa | Hạn mức `Lưu trữ` |
| :--- | :--- | :--- | :--- | :--- |
| **Android** (`minSdk 24`) | `alpha-android-<arch>.apk` / `-lite.apk` (`--split-per-abi`) | Có ở bản Full (không xuất/nhập `.gguf` tùy chỉnh) | Android Keystore (`AES-GCM`) | `5–50 GB` (mặc định `10 GB`) |
| **iOS** (`>= 13.0`) | Tự build *(đã gỡ khỏi CI)* | Có (nhúng tùy chọn; không xuất/nhập `.gguf` tùy chỉnh) | iOS Keychain | `5–50 GB` (mặc định `10 GB`) |
| **Web** | `alpha-web-universal.zip` + `_headers` | **Không** (tự loại khỏi build) | Web Crypto + `localStorage` | `1–5 GB` (mặc định `1 GB`) |
| **Windows** | `alpha-windows-x86_64.{zip,msi}` / `-lite.{zip,msi}` (WiX v5) | Có ở bản Full | Windows DPAPI / Credential Manager | `5–50 GB` (mặc định `10 GB`) |
| **Linux** | `alpha-linux-x86_64.tar.gz` / `-lite.tar.gz` | Có ở bản Full | `libsecret` | `5–50 GB` (mặc định `10 GB`) |
| **macOS** (`>= 10.15`) | Tự build *(đã gỡ khỏi CI)* | Có (nhúng tùy chọn) | macOS Keychain | `5–50 GB` (mặc định `10 GB`) |

---

## Yêu cầu hệ thống & dung lượng trống

Bản **Full** đi kèm sẵn mô hình AI Local `Monitor.gguf` (`~610 MB`), còn bản **Lite** bỏ mô hình này để tải nhẹ hơn (chuyên dùng BYOK / Cloud hoặc tự nạp `.gguf` sau trên Desktop).

### Dung lượng bộ nhớ còn trống

| Nền tảng | Bản **Lite** — Tối thiểu | Bản **Lite** — Khuyến nghị | Bản **Full** — Tối thiểu | Bản **Full** — Khuyến nghị |
| :--- | :---: | :---: | :---: | :---: |
| **Windows** (`x86_64`) | `500 MB` | `2 GB` | `1.8 GB` | `4 GB` |
| **Android** | `300 MB` | `1.5 GB` | `1.5 GB` | `3 GB` |
| **Linux** (`x86_64`) | `400 MB` | `2 GB` | `1.5 GB` | `4 GB` |
| **macOS** *(tự build)* | `500 MB` | `2 GB` | `1.5 GB` | `4 GB` |
| **iOS** *(tự build)* | `300 MB` | `1.5 GB` | `1.5 GB` | `3 GB` |
| **Web** *(cache trình duyệt)* | `150 MB` | `1 GB+` | *(không có bản Full)* | *(không có bản Full)* |

> **Windows MSI:** Trình cài đặt `.msi` ([`windows/installer/Alpha.wxs`](windows/installer/Alpha.wxs)) tích hợp sẵn kiểm tra hệ điều hành 64-bit và tự động cộng thêm dung lượng dự phòng (`ReserveCost`) ngay lúc cài đặt: **`+1 GiB`** cho bản **Full** (tổng cần `~1.8 GB` trống) và **`+512 MiB`** cho bản **Lite** (tổng cần `~650 MB` trống) để chừa chỗ cho cache AI Local, cơ sở dữ liệu SQLite, tệp đính kèm và bản sao lưu `.alpha.zip`.

### Cấu hình thiết bị

| Nền tảng | Tối thiểu (BYOK / Cloud) | Khuyến nghị (kèm AI Local `.gguf`) |
| :--- | :--- | :--- |
| **Windows** | Windows 10 `64-bit`, CPU 2 nhân, RAM `4 GB` | Windows 10/11 `64-bit`, CPU 4+ nhân (`AVX2`), RAM `8–16 GB+`, GPU hỗ trợ **Vulkan** (tùy chọn) |
| **Android** | Android 7.0 (`API 24`), RAM `3 GB` | Android 10+, chip `arm64-v8a` 8 nhân, RAM `6–8 GB+` |
| **Linux** | Bản phân phối `x86_64` (GTK 3, `libsecret`), CPU 2 nhân, RAM `4 GB` | CPU 4+ nhân (`AVX2`), RAM `8–16 GB+`, driver **Vulkan** (tùy chọn) |
| **macOS** | macOS `10.15+`, Intel / Apple Silicon, RAM `4 GB` | macOS `12+`, Apple Silicon (`M1+`), RAM `8–16 GB+` |
| **iOS** | iOS `13.0+`, RAM `3 GB` | iOS `15+`, chip Apple `A14+`, RAM `6 GB+` |
| **Web** | Trình duyệt hiện đại (IndexedDB, WASM), RAM `2 GB` | Chrome / Edge bản mới (hỗ trợ **Web Bridge / PNA**), RAM `4 GB+` |

*(Mức dung lượng khuyến nghị còn tùy thuộc vào hạn mức **Lưu trữ** bạn chọn trong app: `1–5 GB` trên Web, `5–50 GB` trên Native.)*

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
| `Ctrl + I` | Mở `Model Analytics` |
| `Ctrl + G` | Mở trung tâm `Module` |
| `Esc` | Ưu tiên đóng trang/hộp thoại/pane nội tuyến đang mở; nếu đang ở chat thì đóng/mở thanh bên |

---

## Bảo mật & quyền riêng tư

| Hạng mục | Biện pháp đã áp dụng |
| :--- | :--- |
| **Lưu trữ bí mật** | Mã hóa API key pool & Bearer token qua `flutter_secure_storage`, tự di trú và xóa plaintext cũ khỏi `SharedPreferences`. Token Web Bridge chỉ lưu trong phiên. |
| **Chặn HTTP & kiểm tra URL** | Android `cleartextTrafficPermitted="false"` mặc định (`network_security_config.xml`). `Module → Link` chỉ cho phép `http://` và `https://` (chặn `javascript:`, `data:`, `file:`, `intent:`...). |
| **Chống SSRF & redirect độc hại** | `SsrfGuard` kiểm tra IPv4 không chuẩn (`127.1`, `0x7f000001`, `2130706433`, `0177.0.0.1`), CGNAT, IPv6 riêng/link-local/mapped (`::ffff:127.0.0.1`), DNS trên native và `followRedirects = false` (tối đa `3` hop). |
| **Gia cố `Local API Gateway`** | Token `256-bit` (`Random.secure()`), so sánh thời gian hằng, **không wildcard CORS `*`** (allowlist cụ thể + PNA preflight cho Chromium, `403` cho origin lạ), body limit `256 KB – 8 MB` (HTTP `413`), timeout `10–300s` (HTTP `504`), ẩn chi tiết lỗi nội bộ (HTTP `500`). |
| **Chống ZIP bomb & traversal** | `.alpha.zip` giới hạn `<= 10.000` mục, `<= 250 MB`/mục, tỷ lệ nén `<= 50:1` (`<= 100:1` cho `.json`/`.xml`/`.rels`/`.txt`/`.md`), chặn traversal (`..`, `/`, `\`, `:`, null byte), kiểm tra dung lượng thực tế & rollback khi lỗi. `ArchiveUtils` giới hạn `<= 500` mục, `<= 10 MB`/file, `<= 25 MB` tổng. |
| **`Personal Intelligence` opt-in** | Trích xuất `Memory Summary` 100% cục bộ, loại trừ hoàn toàn Cuộc trò chuyện tạm thời `24h`, công tắc bơm vào prompt **mặc định TẮT**. |
| **Che khóa bí mật & Header Web** | `AiErrorClassifier.redactSecrets` che API key, Bearer token và tham số URL nhạy cảm. Bản Web kèm `web/_headers` (`nosniff`, `DENY`, `no-referrer`, `Permissions-Policy: camera=(), microphone=(self), geolocation=()`), `ATL` có công tắc tắt tự cập nhật + SHA-256 tùy chọn. |

---

## Cấu trúc thư mục

```text
app/
├── .github/workflows/release.yml   # CI/CD tự gắn tag, build 4 nền tảng & tạo Release
├── android/  ios/  web/  windows/  linux/  macos/   # Android gồm AlphaOverlayService.kt (overlay hệ thống)
├── assets/
│   ├── images/alpha_logo.png
│   └── models/Monitor.gguf         # Gitignored — chỉ đóng gói ở bản native
├── docs/                           # GUIDE_VI, TERMS_OF_USE, PRIVACY_POLICY, SECURITY, ACHIEVEMENT_REPORT_VI
├── lib/
│   ├── core/                       # AppVersion, constants, theme, app_season, responsive, policies
│   ├── l10n/                       # Song ngữ vi / en (ARB)
│   ├── models/                     # Conversation, ChatMessage, PersonalProfile, InternalPlugin, ModuleLink, ...
│   ├── platform/                   # FileBridge & SsrfGuard (conditional IO vs Web)
│   ├── screens/                    # ChatScreen, SettingsScreen, StorageScreen, Module/SkillsHub, ModelStats, ApiBridge
│   ├── services/                   # Hedged Racing, StorageArchive (.alpha.zip), PersonalProfile, Local AI, ...
│   └── widgets/                    # AlphaIcons, SeasonalAmbientOverlay, Composer, PersonalProfileCard, ...
├── test/                           # Unit, service, l10n, security, smoke & widget tests
├── web/_headers                    # Security headers cho Cloudflare Pages
└── pubspec.yaml                    # Nguồn phiên bản duy nhất (single source of truth)
```

---

## Cài đặt, kiểm thử & biên dịch

### Yêu cầu môi trường
- **Flutter:** `>=3.44.0` • **Dart SDK:** `>=3.12.0 <4.0.0`
- **Android:** JDK `21`, Android `minSdk = 24`
- **Linux:** `clang`, `cmake`, `ninja-build`, `pkg-config`, `libgtk-3-dev`, `liblzma-dev`, `libsecret-1-dev`
- **macOS / iOS:** Xcode trên macOS (`iOS >= 13.0`, `macOS >= 10.15`)

### Cài đặt & chạy kiểm thử

```powershell
flutter pub get --offline
flutter gen-l10n
flutter analyze --no-pub
flutter test --no-pub -r compact
```

### Biên dịch bản phát hành (Release Build)

```powershell
flutter build web --release                       # Tự bỏ qua Monitor.gguf
flutter build windows --release
flutter build linux --release
flutter build macos --release
flutter build ios --release --no-codesign
flutter build apk --release --split-per-abi
flutter build appbundle --release
```

---

## Tự động phát hành bằng GitHub Actions

Workflow [`.github/workflows/release.yml`](.github/workflows/release.yml) chạy tự động mỗi khi đẩy thay đổi [`pubspec.yaml`](pubspec.yaml) lên nhánh **`main`** (hoặc chạy thủ công qua `workflow_dispatch`):

1. Đọc `version:` từ `pubspec.yaml` (ví dụ `2.0.1+8` → tag `v2.0.1`). Nếu tag chưa tồn tại trên GitHub, tự tạo & đẩy tag.
2. Build song song **4 nền tảng CI** (**Web**, **Android split-per-abi**, **Windows `.zip` + `.msi`**, **Linux `.tar.gz`**).
3. Kiểm tra bản Web không chứa `.gguf` và có đủ file `_headers`.
4. Các bản native tự tải và nhúng `assets/models/Monitor.gguf` từ URL fallback Release `model` (hoặc ghi đè bằng secret/variable **`LOCAL_AI_MODEL_URL`**).
5. Gom toàn bộ artifact và đăng lên **GitHub Release** tương ứng.

---

## Câu hỏi thường gặp (FAQ)

- **API key của tôi có bị gửi về máy chủ Alpha không?** Không. Alpha không có backend trung gian; khóa được mã hóa cục bộ trên thiết bị và chỉ gửi trực tiếp tới provider bạn cấu hình.
- **`Memory Summary` có đọc Cuộc trò chuyện tạm thời `24h` không?** Không. Trích xuất hồ sơ cá nhân loại trừ tuyệt đối mọi hội thoại có `expiresAt != null`, và công tắc cho phép ảnh hưởng tới câu trả lời của AI mặc định luôn **TẮT**.
- **Đua song song key miễn phí có vô tình đốt tiền ở API Key Paid không?** Không. Hedged parallel racing chỉ chạy trên **API Key** (`isGeneralSlot`) trong chế độ `Auto`.
- **Tại sao bản Web không dùng được `Local` mode hoặc host API Server?** Vì trình duyệt không hỗ trợ host TCP server và mô hình `.gguf` (~610 MB) quá nặng cho Web; thay vào đó bản Web có thể opt-in nối về Alpha Desktop qua **Web Bridge**.
- **Tại sao Safari/Firefox có thể báo lỗi khi Web Bridge gọi `http://127.0.0.1`?** Hai trình duyệt này có thể chặn Mixed Content (`HTTPS → HTTP`), trong khi Chrome/Edge hỗ trợ Private Network Access khi bạn bật preset `https://alpha-bet.pages.dev` trên Alpha Desktop.

---

## Tài liệu liên quan

- **Website chính thức:** [https://alpha-bet.pages.dev](https://alpha-bet.pages.dev)
- **Kho mã nguồn:** [https://github.com/ngkyann/Alpha](https://github.com/ngkyann/Alpha)
- **Giấy phép (Source-Available v1.1):** [LICENSE](LICENSE)
- **Hướng dẫn sử dụng:** [docs/GUIDE_VI.md](docs/GUIDE_VI.md)
- **Điều khoản sử dụng:** [docs/TERMS_OF_USE.md](docs/TERMS_OF_USE.md)
- **Chính sách quyền riêng tư:** [docs/PRIVACY_POLICY.md](docs/PRIVACY_POLICY.md)
- **Báo cáo bảo mật:** [docs/SECURITY.md](docs/SECURITY.md)
- **Báo cáo thành quả:** [docs/ACHIEVEMENT_REPORT_VI.md](docs/ACHIEVEMENT_REPORT_VI.md)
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
<sub>Copyright © 2026-2027 <strong>ngkyann</strong>. All rights reserved. • <a href="https://alpha-bet.pages.dev">alpha-bet.pages.dev</a> • <a href="https://github.com/ngkyann/Alpha">GitHub</a></sub>
</div>
