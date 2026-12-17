# Báo Cáo Thành Quả Dự Án Alpha (Milestones 1 – 3)

Tài liệu tổng hợp toàn bộ tính năng hiện có của ứng dụng **Alpha** sau quá trình phát triển và kiểm toán hoàn chỉnh trên kiến trúc đa nền tảng (**Flutter BYOK Multi-Platform AI Client**).

---

## 1. Bảng Báo Cáo Chi Tiết Các Chức Năng Hiện Có

| STT | Chức năng | Chi tiết hoạt động thực tế | Nền tảng hỗ trợ | Mã nguồn chính | Kiểm chứng thực tế |
| :---: | :--- | :--- | :--- | :--- | :--- |
| **1** | **Chat Streaming & Quản lý hội thoại** | Stream phản hồi mượt, khối suy luận `<think>` thu gọn, Copy / Edit / Regenerate, tìm kiếm tin nhắn, nút cuộn xuống đáy, Sidebar phân nhóm Đã ghim / Hôm nay / 7 ngày / Cũ hơn & Lưu trữ. | Web, Windows, Android, iOS, Linux, macOS | `lib/screens/chat/chat_screen.dart`, `lib/screens/chat/widgets/chat_message_list.dart`, `lib/screens/chat/widgets/conversation_sidebar.dart`, `lib/widgets/message_bubble.dart` | `test/widgets/chat_ui_test.dart`, `test/widgets/chat_screen_integration_test.dart`, `test/services/database_service_test.dart` |
| **2** | **Đính kèm & Trích xuất tệp đa định dạng** | Đính kèm Ảnh, PDF, DOCX, XLSX, PPTX, TXT/MD/JSON/CSV; trích xuất trực tiếp từ `Uint8List` (không cần `dart:io` trên Web) và lưu trữ an toàn trên Native. | Web, Windows, Android, iOS, Linux, macOS | `lib/services/attachment/file_extractor.dart`, `lib/platform/file_bridge.dart`, `lib/platform/web_attachment_store.dart`, `lib/widgets/attachment_preview.dart` | `test/services/file_extractor_bytes_test.dart` |
| **3** | **19 Provider Preset (kèm NVIDIA) không cần URL** | Chuẩn OpenAI + Gemini native cho **NVIDIA NIM, Google Gemini, OpenRouter, Groq, Cerebras, GitHub Models, Hugging Face, Cohere, SambaNova, Alibaba Qwen, Mistral AI, ChatGPT (OpenAI), Anthropic (Claude), DeepSeek, xAI (Grok), Perplexity, Together AI, Ollama (Local), Custom**; tự nhận diện prefix Key (`AIza`, `nvapi-`, `sk-or-v1-`, `gsk_`, `csk-`, `hf_`, `sk-ant-`, `xai-`, `pplx-...`). | Web, Windows, Android, iOS, Linux, macOS | `lib/models/ai_provider_preset.dart`, `lib/services/openai_compatible_client.dart`, `lib/services/googleai_client.dart` | `test/models/provider_preset_test.dart`, `test/models/provider_and_slots_test.dart`, `test/services/openai_compatible_client_test.dart` |
| **4** | **Lọc Model 0-Token & Xoay vòng Multi-Key** | Chỉ gọi `GET /models` miễn phí (0 request sinh văn bản tốn token/tiền), lọc Chat / Free / Vision / Reasoning; nhập hàng loạt nhiều key, migrate key cũ tự động, xoay Smart Fallback / Round-Robin / Priority với cooldown 2 cấp. | Web, Windows, Android, iOS, Linux, macOS | `lib/services/model_discovery_service.dart`, `lib/services/ai_rotation_manager.dart`, `lib/widgets/model_selector_sheet.dart` | `test/services/model_discovery_zero_token_test.dart`, `test/services/ai_rotation_manager_test.dart`, `test/services/api_key_pool_service_test.dart`, `test/widgets/model_selector_sheet_test.dart` |
| **5** | **Hệ thống 2 Ngăn API Key (Free/Chung & Paid)** | Mỗi provider có **Ngăn 1 (`general`, bắt buộc có trước — nhận Free hoặc Paid)** và **Ngăn 2 (`paidOnly` — chỉ PAID)**; AI Local phát hiện prompt cá nhân/nhạy cảm (email, SĐT, CCCD, mật khẩu...) chuyển sang Ngăn 2, prompt thường ưu tiên Ngăn 1; có chip chọn tay trên Composer. | Web, Windows, Android, iOS, Linux, macOS | `lib/models/api_key_account.dart`, `lib/services/api_key_pool_service.dart`, `lib/widgets/api_key_dialogs.dart` | `test/models/provider_and_slots_test.dart`, `test/widgets/mobile_and_desktop_ux_test.dart` |
| **6** | **Kiểm tra API Key theo chế độ Auto / Provider** | Không bắt buộc Key khi mở app hoặc dùng AI Local; chọn **Auto** yêu cầu `>= 1` API Key; chọn riêng một Provider (VD: Grok, NVIDIA) bắt buộc phải có Key của chính Provider đó và mở form nhập nhanh nếu thiếu. | Web, Windows, Android, iOS, Linux, macOS | `lib/services/api_key_pool_service.dart`, `lib/services/ai_rotation_manager.dart`, `lib/widgets/model_selector_sheet.dart` | `test/models/provider_and_slots_test.dart` |
| **7** | **AI Local Orchestrator & Bảng Thống Kê P/P** | `Qwen3-0.6B` (hoặc heuristic fallback trên Web/khi chưa tải xong) phân loại intent, chọn model có điểm **P/P (0–100, hạng S/A/B/C)** tối ưu nhất; màn hình xếp hạng & thử chấm điểm prompt trực tiếp. | Tất cả (GGUF trên Native; Orchestrator fallback trên Web) | `lib/services/orchestrator.dart`, `lib/models/model_stats.dart`, `lib/services/model_stats_service.dart`, `lib/screens/model_stats_screen.dart` | `test/services/orchestrator_and_stats_test.dart`, `test/widgets/milestone2_ui_test.dart` |
| **8** | **Claude `SKILL.md`, GitHub Finder & AI Memory** | Đọc/lưu skill chuẩn YAML + Markdown (`spec-kit`, `ai-memory`, `graphiti-context`, `find-skills`), tìm & cài từ GitHub/URL, lưu ký ức & quan hệ thực thể trong SQLite v8. | Web, Windows, Android, iOS, Linux, macOS | `lib/services/skill_service.dart`, `lib/services/skill_discovery_service.dart`, `lib/services/memory_service.dart`, `lib/screens/skills_hub_screen.dart` | `test/services/skills_and_memory_test.dart`, `test/widgets/milestone2_ui_test.dart` |
| **9** | **Quy tắc ATL (`RULES.md` + Tag `[...]`)** | Nhận diện tag `[...]` chính xác bằng regex chống trùng, tự kiểm tra & tải cập nhật ATL từ GitHub, chèn tag nhanh ngay trong Composer. | Web, Windows, Android, iOS, Linux, macOS | `lib/services/atl_service.dart`, `lib/screens/chat/prompt_service.dart` | `test/services/prompt_service_test.dart` |
| **10** | **Auto-Recall & Nút Recall Prompt** | Nút **Recall** trên user prompt để gọi lại nhanh; tự động kéo ký ức `ai-memory` + `graphiti` khi **Auto-Recall** bật (tắt/bật trực tiếp trong Settings). | Web, Windows, Android, iOS, Linux, macOS | `lib/services/settings_service.dart`, `lib/services/orchestrator.dart`, `lib/widgets/message_bubble.dart` | `test/services/recall_and_shortcuts_test.dart`, `test/widgets/mobile_and_desktop_ux_test.dart` |
| **11** | **Tạo nhánh kiểu DeepSeek (Conversation Branching)** | Tách nhánh mới tại bất kỳ tin nhắn nào (sao chép lịch sử `0..điểm cắt`), lưu liên kết cha–nhánh trong SQLite v8 và chuyển đổi nhanh qua thanh **Gốc / Nhánh** trên đầu chat. | Web, Windows, Android, iOS, Linux, macOS | `lib/services/database_service.dart`, `lib/models/conversation.dart`, `lib/screens/chat/chat_screen.dart` | `test/services/branching_and_json_test.dart` |
| **12** | **Xuất & Nhập JSON hội thoại** | Schema `alpha_conversation_export_v1` xuất đơn lẻ hoặc trọn bộ (kèm nhánh & tóm tắt ngữ cảnh) và nhập lại không đụng ID qua `FilePicker` đa nền tảng. | Web, Windows, Android, iOS, Linux, macOS | `lib/services/conversation_json_service.dart`, `lib/screens/chat/widgets/conversation_sidebar.dart`, `lib/screens/settings_screen.dart` | `test/services/branching_and_json_test.dart` |
| **13** | **Nén ngữ cảnh thông minh (`<= 10%` prompt)** | Theo dõi tải ngữ cảnh; khi nặng hỏi xác nhận nén & chọn số prompt giữ nguyên (tối đa `max(1, floor(10% * số_prompt))`); cho phép từ chối để tiếp tục chat bình thường; nạp bản nén cho cả System Prompt đầy đủ & rút gọn. | Web, Windows, Android, iOS, Linux, macOS | `lib/services/context_compression_service.dart`, `lib/widgets/context_compression_dialog.dart`, `lib/screens/chat/prompt_service.dart` | `test/services/context_compression_test.dart`, `test/widgets/mobile_and_desktop_ux_test.dart`, `test/services/prompt_service_test.dart` |
| **14** | **Shortcut Tùy Biến (Mobile & PC)** | Tạo/sửa/xóa/ghim lệnh `/tomtat`, `/fix`, `/spec`, `/dich`, `/...` dạng chip 1 chạm trên Composer (Android/iOS + PC) và gán phím tắt bàn phím cho 12 thao tác trên PC/Web (`branch`, `compress`, `export`, `stats`, `skills`...). | Web, Windows, Android, iOS, Linux, macOS | `lib/services/custom_shortcuts_service.dart`, `lib/services/keyboard_shortcuts_service.dart`, `lib/widgets/composer.dart` | `test/services/recall_and_shortcuts_test.dart`, `test/widgets/mobile_and_desktop_ux_test.dart` |
| **15** | **Settings 5 Nhóm + Hướng dẫn Key tự ẩn + Chính sách** | Bố cục Navigation Rail (Desktop) & Tab nhảy nhanh 1 chạm + Accordion 2 ngăn (Phone `360x780`), ẩn hướng dẫn với provider đã có key, 3 theme Light/Dark/Gray, song ngữ EN/VI, trình xem Chính sách Quyền riêng tư / Điều khoản / Bảo mật. | Web, Windows, Android, iOS, Linux, macOS | `lib/screens/settings_screen.dart`, `lib/widgets/api_key_guide_sheet.dart`, `lib/core/app_policies.dart`, `docs/PRIVACY_POLICY.md` | `test/widgets/settings_multi_key_test.dart`, `test/widgets/milestone2_ui_test.dart`, `test/widgets/mobile_and_desktop_ux_test.dart`, `test/widgets/responsive_layout_test.dart`, `test/l10n/localization_parity_test.dart`, `test/smoke/app_smoke_test.dart` |
| **16** | **External Local OpenAI API Server & Hướng dẫn A–Z** | Mở cổng HTTP `127.0.0.1:11480` (hoặc LAN tùy chọn), xác thực Bearer token, phục vụ `/health`, `/v1/models`, `/v1/stats`, `/v1/chat/completions` (SSE + JSON, model `alpha/auto` đồng bộ Auto-Recall & 2 ngăn Free/Paid), kèm Self-Test & hướng dẫn Python/`curl`. | Android, iOS, Windows, Linux, macOS *(trên Web dùng stub thông báo không hỗ trợ TCP Server)* | `lib/services/api_server_service_io.dart`, `lib/services/api_server_service_stub.dart`, `lib/screens/api_bridge_screen.dart`, `docs/GUIDE_VI.md` | `test/services/api_server_service_test.dart`, `test/widgets/milestone2_ui_test.dart` |

---

## 2. Kết Quả Kiểm Toán Sửa Lỗi Đồng Bộ Giai Đoạn Cuối

Trong đợt kiểm tra toàn diện toàn bộ chức năng trước khi chốt báo cáo, đã phát hiện và khắc phục 2 điểm hở:

1. **System Prompt đầy đủ chưa nhận phần tóm tắt ngữ cảnh đã nén (`lib/screens/chat/prompt_service.dart`):** Trước đó chỉ nhánh `concise: true` mới chèn `$compressedSection`; nhánh mặc định (`concise: false`) bị thiếu biến này. Đã bổ sung `$compressedSection` vào cả hai chế độ và khóa hồi quy bằng unit test.
2. **External API Server chưa đồng bộ cài đặt Milestone 3 (`lib/services/api_server_service_io.dart`):** Endpoint `/v1/chat/completions` chưa đọc `autoRecallEnabled` và `KeyTierPreference` / `isSensitivePrompt`. Đã nối đồng bộ với `SettingsService` và `ApiKeyPoolService` để client bên ngoài được bảo vệ cùng cơ chế phân ngăn & Auto-Recall như trong ứng dụng.

---

## 3. Bảng Số Liệu Kiểm Chứng & Build Chính Thức

Mọi kết quả dưới đây đều được chạy và ghi nhận trực tiếp **sau lần chỉnh sửa mã nguồn cuối cùng**:

| Hạng mục | Lệnh / Phương thức kiểm tra | Kết quả quan sát được |
| :--- | :--- | :--- |
| **Kiểm kê mã nguồn** | Quét cây thư mục `lib/`, `test/`, `docs/` | **93** tệp trong `lib/` (`91 .dart + 2 .arb`), **25** tệp trong `test/` (`24` bộ test), **4** tài liệu hướng dẫn/chính sách gốc |
| **Static Analysis** | `flutter analyze --no-pub` | **No issues found!** (`34.9s`) |
| **Automated Test Suite** | `flutter test --no-pub -r expanded` | **55 / 55 test cases PASS**, 0 failed, 0 skipped (gồm SQLite FFI v8, HTTP server cục bộ, mock SSE/discovery, P/P scoring, 2-slot routing, JSON export/import, nén ngữ cảnh `<= 10%`, viewport `360x780` & `1440x900`) |
| **Build Web Release** | `flutter build web --release --no-pub` | **Thành công** — `build\web` (`Wasm dry run succeeded`, `126.7s`) |
| **Build Windows Release** | `flutter build windows --release --no-pub` | **Thành công** — `build\windows\x64\runner\Release\Alpha.exe` (`89.0s`) |
| **Build Android Release** | `flutter build apk --release --no-pub` | **Thành công** — `build\app\outputs\flutter-apk\app-release.apk` (`869.9MB`, `190.5s`) |

### Lưu Ý Phạm Vi Nền Tảng & Môi Trường
- **Linux, iOS & macOS:** Đã cấu hình đầy đủ mã nguồn đa nền tảng (`linux/`, `ios/Runner/Info.plist`, `macos/Runner/*.entitlements`, không phụ thuộc `dart:io` trực tiếp trong UI), nhưng **chưa biên dịch ra binary trực tiếp** do máy chạy kiểm thử đang dùng hệ điều hành Windows (cần runner Linux / macOS + Xcode để build thực tế).
- **Môi trường kiểm thử mạng:** Toàn bộ automated tests chạy cô lập qua `http.MockClient` và `127.0.0.1`; tốc độ và khả năng phản hồi thực tế khi chat phụ thuộc vào API Key và kết nối mạng tới từng nhà cung cấp.

---

## 4. Tài Liệu Liên Quan Trong Dự Án
- Hướng dẫn sử dụng từ A–Z cho người mới: [GUIDE_VI.md](GUIDE_VI.md)
- Chính sách quyền riêng tư: [PRIVACY_POLICY.md](PRIVACY_POLICY.md)
- Điều khoản sử dụng: [TERMS_OF_USE.md](TERMS_OF_USE.md)
- Chính sách bảo mật: [SECURITY.md](SECURITY.md)
