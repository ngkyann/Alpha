# Alpha

**Alpha** là ứng dụng trợ lý AI đa nền tảng (**Android, iOS, Web, Windows, Linux, macOS**) hỗ trợ đa nhà cung cấp chuẩn **OpenAI & Gemini native**, điều phối thông minh bằng **AI Local**, hệ thống **2 ngăn API key Free/Paid**, **Skills (`SKILL.md`) & AI Memory**, **Auto-Recall**, **Auto-Branch & so sánh A/B**, cùng **cổng API cục bộ** tương thích OpenAI.

Phiên bản phát hành chính thức: **`v1.0.0+1`**

---

## Tính năng chính (v1.0.0)

- **Đa nhà cung cấp không cần nhập URL:** Hỗ trợ sẵn **Google Gemini, OpenAI (ChatGPT), Anthropic (Claude), OpenRouter, NVIDIA NIM, Groq, Cerebras, DeepSeek, xAI (Grok), Perplexity, Alibaba Qwen, Mistral AI, GitHub Models, Hugging Face, Cohere, SambaNova, Together AI, Ollama (Local)** và **OpenAI-Compatible** tùy chỉnh; tự nhận diện prefix API key.
- **Lọc model 0-token & xoay vòng đa key:** Quét danh sách model qua `GET /models` (không phát sinh prompt ẩn tốn token), phân nhóm Text-out / Image / Video / Audio / Embedding, lọc Miễn phí / Nhìn ảnh / Suy luận; nhập hàng loạt nhiều key với **Fallback thông minh**, **Xoay đều** và **Theo thứ tự ưu tiên**.
- **2 ngăn API key (`Ngăn 1` & `Ngăn 2 • chỉ Paid`):** Ngăn 1 bắt buộc có trước (nhận key Free hoặc Paid cho prompt thường); ngăn 2 chỉ nhận key trả phí và được AI Local tự ưu tiên khi prompt chứa thông tin cá nhân/nhạy cảm.
- **AI Local (`Qwen3-0.6B`) & chấm điểm P/P:** Phân loại ngữ cảnh, chọn model đạt P/P (`0–100`, hạng `S/A/B/C`) cao nhất ở chế độ **Tự động**, hỗ trợ chat trực tiếp ngoại tuyến ở chế độ **Local** (trên nền tảng native) hoặc chọn cụ thể ở chế độ **Thủ công** (hỗ trợ cú pháp riêng như `gemini-3.5-flash-lite`).
- **Skills (`SKILL.md`) & AI Memory:** Hỗ trợ chuẩn `SKILL.md` (YAML + Markdown), tìm và tải kỹ năng từ GitHub/URL, quản lý bộ nhớ dài hạn và đồ thị thực thể ngay trong **Cài đặt → AI & bộ nhớ**.
- **Auto-Recall, Auto-Branch & so sánh A/B:**
  - Bật/tắt độc lập **Auto-Recall** và **Auto-Branch** (hỗ trợ 3 chế độ phối hợp: Recall trực tiếp, Tạo nhánh phiên bản, và A/B Testing).
  - Tách nhánh hội thoại không làm mất lịch sử cũ khi sửa/gọi lại prompt hoặc trích xuất thủ công từ bất kỳ tin nhắn nào, kèm hộp thoại **So sánh nhánh A/B** song song.
- **Nén ngữ cảnh (`<= 10%` prompt) & JSON Backup:** Cảnh báo khi ngữ cảnh đầy, giữ tối đa 10% số prompt gần nhất (hoặc cho phép chat tiếp nếu từ chối), xuất/nhập hội thoại `.json` đa nền tảng.
- **Lệnh tắt & phím tắt tùy chỉnh:** Tạo/ghim lệnh `/...` dạng chip 1 chạm cho Mobile/PC và tùy biến phím tắt bàn phím trên Desktop/Web.
- **Cổng API cục bộ chuẩn OpenAI:** Mở HTTP server nội bộ `127.0.0.1:11480` với xác thực Bearer token, endpoint `/health`, `/v1/models`, `/v1/stats`, `/v1/chat/completions` (`model: "alpha/auto"`).
- **Giao diện tối ưu đa nền tảng:** Hỗ trợ 3 chế độ **Theo hệ thống / Sáng / Tối / Xám**, cỡ chữ **Nhỏ / Tiêu chuẩn / Lớn**, song ngữ **Tiếng Việt & English**.

---

## Yêu cầu môi trường build

- Flutter `>=3.38.6`
- Dart SDK `>=3.10.7 <4.0.0`
- Hỗ trợ: Android, iOS, Web, Windows, Linux, macOS

## Chạy & kiểm tra mã nguồn

```powershell
cd app
flutter pub get --offline
flutter gen-l10n
flutter analyze --no-pub
flutter test --no-pub -r expanded
```

## Biên dịch phát hành (Release Build)

### Web

```powershell
flutter build web --release
```

### Windows

```powershell
flutter build windows --release
```

### Android APK (khuyến nghị tách ABI để giảm dung lượng tải)

```powershell
flutter build apk --release --split-per-abi
```

### Android App Bundle (Google Play)

```powershell
flutter build appbundle --release
```

---

## Chính sách bảo mật & bản quyền

- Ứng dụng hoạt động theo mô hình **Local-First & BYOK (Bring Your Own Key)**: toàn bộ API key, lịch sử SQLite, nhánh hội thoại, ký ức AI và thống kê P/P được lưu trực tiếp trên thiết bị của bạn.
- **Trạng thái mã nguồn:** Alpha hiện là **phần mềm mã nguồn đóng (Closed-Source)** và chưa có kế hoạch mở mã nguồn trong tương lai gần. Xem chi tiết tại [LICENSE](LICENSE), [docs/TERMS_OF_USE.md](docs/TERMS_OF_USE.md), [docs/PRIVACY_POLICY.md](docs/PRIVACY_POLICY.md) và [docs/SECURITY.md](docs/SECURITY.md).
