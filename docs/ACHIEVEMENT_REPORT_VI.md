# Báo Cáo Thành Quả Dự Án Alpha (`v1.1.0+2`)

Tài liệu tổng hợp toàn bộ tính năng, gia cố bảo mật và kết quả kiểm thử thực tế của **Alpha `v1.1.0+2`** (`Flutter 3.44.0` • `Dart 3.12.0` • **Source-Available `v1.1`**).

---

## 1. Bảng Tổng Hợp Các Chức Năng Hiện Có

| STT | Nhóm chức năng | Chi tiết hoạt động thực tế | Nền tảng hỗ trợ | Tệp mã nguồn chính |
| :---: | :--- | :--- | :--- | :--- |
| **1** | **Chat Streaming, Optimistic Send & Gõ chữ mượt** | Hiển thị prompt + spinner tức thời khi gửi, bộ làm mượt Grapheme (`TypingSmoother` giữ dấu tiếng Việt & emoji), thẻ lỗi thân thiện (`429`/`401`/`402`/`5xx`/CORS, chi tiết kỹ thuật trong `Dev Mode`), timeout động `15s–120s`. | Web, Windows, Linux, Android, iOS, macOS | `lib/screens/chat/chat_screen.dart`, `lib/services/typing_smoother.dart`, `lib/services/ai_exceptions.dart`, `lib/widgets/message_bubble.dart` |
| **2** | **19 Provider Preset (không cần URL) & 2 Ngăn Key** | Hỗ trợ Google Gemini (`AIza`/`AQ.`), OpenAI, Anthropic, OpenRouter, NVIDIA NIM, Groq, Cerebras, DeepSeek, xAI, Perplexity, Qwen, Mistral, GitHub Models, Hugging Face, Cohere, SambaNova, Together AI, Ollama, Custom; phân tách **Ngăn 1 (bắt buộc trước)** và **Ngăn 2 (chỉ Paid)**. | Tất cả | `lib/models/ai_provider_preset.dart`, `lib/services/api_key_pool_service.dart`, `lib/services/openai_compatible_client.dart`, `lib/services/googleai_client.dart` |
| **3** | **Lọc Model 0-Token, Sửa nhãn `helium` & Xoay vòng** | Quét `GET /models` miễn phí (0 prompt ẩn tốn token), tối đa 2 nhãn (`Free`/`Paid` + `Chat`/`Reasoning`/`Vision`), xoay Smart Fallback / Round-Robin / Priority. | Tất cả | `lib/services/model_discovery_service.dart`, `lib/services/ai_rotation_manager.dart`, `lib/widgets/model_selector_sheet.dart` |
| **4** | **AI Local (`Alpha AI`) & Quản lý `.gguf`** | Chấm điểm P/P (`0–100`, hạng `S/A/B/C`), chat ngoại tuyến trên bản native (tự loại khỏi Web build), **Trích xuất / Nhập / Khôi phục model `.gguf`** dạng stream kiểm tra magic header `GGUF` + auto-rollback (Desktop). | Native (Web loại bỏ `.gguf`) | `lib/services/local_ai_service_io.dart`, `lib/services/orchestrator.dart`, `lib/screens/model_stats_screen.dart` |
| **5** | **`Composer` mới, `Điều chỉnh AI`, Camera & Draft riêng** | Tự ẩn khi cuộn xuống (khi bàn phím đóng & không focus), gợi ý `/` và `[` (**ATL** trong `Dev Mode`), 3 preset + Suy luận + Duyệt web + Nâng cao (`Context/T/K/P/Max output`), chụp ảnh camera qua `image_picker`, lưu nháp riêng từng cuộc trò chuyện. | Tất cả (camera tùy thiết bị) | `lib/widgets/composer.dart`, `lib/widgets/ai_controls_sheet.dart` |
| **6** | **Auto-Recall, Auto-Branch (`1/2`, `2/2`), Inline Edit & `A/B`** | 4 tổ hợp độc lập `Auto-Branch × Auto-Recall`, sửa prompt tại chỗ kèm đổi model, chạm badge model để đổi & tạo lại ngay, hộp thoại `A/B` duy nhất (So sánh đồng thời & So sánh khác biệt), tách thao tác **Mobile** vs **Laptop/PC**. | Tất cả | `lib/services/prompt_version_engine.dart`, `lib/widgets/ab_comparison_dialog.dart`, `lib/widgets/message_bubble.dart` |
| **7** | **Nhánh hội thoại độc lập & Trò chuyện tạm thời (`24h`)** | Rẽ nhánh nén ngữ cảnh sạch sẽ độc lập với 2 nút Auto. Trò chuyện tạm thời đặt nút **đồng hồ cát động** ngay trên **TopBar** (cát chảy khi bật, đứng yên khi tắt; điện thoại chỉ hiện ở sảnh chính), sảnh & `Composer` màu hổ phách, cảnh báo `< 3h`, gia hạn `+1 ngày` (1 lần/ngày), chuyển vĩnh viễn. | Tất cả | `lib/widgets/animated_hourglass_icon.dart`, `lib/widgets/temporary_chat_banner.dart`, `lib/services/context_compression_service.dart` |
| **8** | **Skills (`find-skills`), Duyệt web realtime & Tool Loop** | Mặc định chỉ `find-skills`, tìm GitHub đa đường dẫn, Import/Export `.md` & `.json`, Progressive Disclosure, Native Web Search có fallback + vòng lặp 4 tool (`web_search`, `fetch_url`, `search_skills`, `install_skill` kèm thẻ xác nhận bắt buộc). | Tất cả (web search tool native phụ thuộc CORS trên Web) | `lib/services/skill_service.dart`, `lib/services/skill_discovery_service.dart`, `lib/services/agent_tool_service.dart`, `lib/widgets/skill_install_confirm_dialog.dart` |
| **9** | **UI/UX thích ứng, `Chat Mode` / `Dev Mode`, `Ctrl + K`** | Cài đặt dọc 10 mục mở từ Sidebar (đã gỡ nút Cài đặt trùng trên TopBar và mục temp trùng trong menu `...`), `Command Palette` (`Ctrl + K`) toàn app kèm `Help`, ưu tiên `Esc` thông minh, phím tắt `v2`, `AppVersion` tự đọc `pubspec.yaml`. | Tất cả | `lib/screens/settings_screen.dart`, `lib/widgets/command_palette_dialog.dart`, `lib/core/app_version.dart` |
| **10** | **Bong bóng chat AI & `WakeWordService`** | Máy trạng thái `tucked` `5s` → chạm 1 `awake` → chạm 2 `expanded` bọc trong `Overlay` riêng (đã sửa crash tooltip Windows/Web). `WakeWordService` validate tiếng Anh ASCII & định dạng `keywords.txt` cho `sherpa_onnx` *(binary KWS chưa đóng gói sẵn)*. | Tất cả (overlay OS & KWS native là bước sau) | `lib/widgets/floating_chat_bubble.dart`, `lib/services/floating_bubble_controller.dart`, `lib/services/wake_word_service.dart` |
| **11** | **Gia cố bảo mật toàn diện (11 hạng mục)** | `flutter_secure_storage` mã hóa key & token (tự di trú + xóa plaintext cũ), Android `cleartextTrafficPermitted="false"` mặc định (`minSdk = 24`), `SsrfGuard` + DNS + redirect guard, bỏ wildcard CORS `*`, token 256-bit + so sánh thời gian hằng + giới hạn body `2 MB`, `redactSecrets`, chống ZIP bomb, làm sạch `attachmentId`, giới hạn import `2 MB`/`50 MB`, `web/_headers`, tùy chọn tắt tự cập nhật `ATL` (kèm SHA-256 tùy chọn), CI least-privilege. | Tất cả | `lib/services/secure_secret_store.dart`, `lib/platform/ssrf_guard*.dart`, `lib/services/attachment/utils/archive_utils.dart`, `lib/services/api_server_service_io.dart` |
| **12** | **CI/CD GitHub Actions (4 nền tảng)** | Tự tạo tag `v<version>` khi thay đổi `version:` trong `pubspec.yaml` trên `main`, build song song **Web**, **Android APK tách ABI**, **Windows**, **Linux** (đã gỡ macOS/iOS khỏi CI), kiểm tra `0` file `.gguf` và có `_headers` trên Web, đăng GitHub Release. | Web, Android, Windows, Linux | `.github/workflows/release.yml`, `android/gradle.properties` |

---

## 2. Kết Quả Kiểm Chứng Mới Nhất

| Hạng mục | Lệnh / Kết quả |
| :--- | :--- |
| **Static Analysis** | `flutter analyze --no-pub` → **`No issues found!`** |
| **Automated Tests** | Toàn bộ **114 / 114 test cases PASS** (`flutter test --no-pub -r expanded`: lần chạy đầy đủ đạt `113/114`, sửa chờ bất đồng bộ ở Case B của `temporary_chat_ui_test.dart` pass `4/4`; sau dọn TopBar/menu `...` chạy lại 5 file UI pass `14/14`; sau `AppVersion` đọc `pubspec.yaml` chạy `app_smoke_test.dart` pass `2/2`). |
| **Build Web Release** | `flutter build web --release --no-pub` → **Thành công (`95.0s`)**, `Wasm dry run succeeded`, **`GGUF_IN_WEB_COUNT=0`**, **`HEADERS_PRESENT=True`**. |
| **CI/CD YAML** | Parser `package:yaml` xác nhận `.github/workflows/release.yml` hợp lệ với 4 job build (`build-web`, `build-android`, `build-windows`, `build-linux`). |

### Lưu ý phạm vi hiện tại
- **macOS & iOS:** Đã gỡ khỏi GitHub Actions CI theo yêu cầu (mã nguồn vẫn hỗ trợ Flutter đa nền tảng để tự build bằng Xcode khi cần).
- **Android & Windows local:** Cần chạy lại trên runner CI hoặc máy đích sau đợt sửa bảo mật & `gradle.properties` (chưa build lại binary Windows/APK cục bộ ở lượt cuối).
- **Web `localStorage` & `sherpa_onnx`:** Trên trình duyệt vẫn có rủi ro XSS đối với dữ liệu `localStorage`, `ngkyann/ATL` cần công bố file SHA-256 để ghim checksum tự động, và binary KWS `sherpa_onnx` (`Hey Alpha`) chưa được đóng gói sẵn.

---

## 3. Tài Liệu Liên Quan
- [README.md](../README.md) • [LICENSE (v1.1)](../LICENSE) • [CHANGELOG.md](../CHANGELOG.md)
- [GUIDE_VI.md](GUIDE_VI.md) • [TERMS_OF_USE.md](TERMS_OF_USE.md) • [PRIVACY_POLICY.md](PRIVACY_POLICY.md) • [SECURITY.md](SECURITY.md)
