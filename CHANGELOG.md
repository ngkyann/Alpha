# Changelog

## [1.0.0] - 2026-12-17

Phiên bản phát hành chính thức đầu tiên (**v1.0.0+1**) của Alpha cho Android, iOS, Web, Windows, Linux và macOS.

### Tính năng nổi bật
- **Hệ thống đa nhà cung cấp & 2 ngăn API key:** Hỗ trợ 19 provider preset chuẩn OpenAI & Gemini native không cần nhập URL (bao gồm Google Gemini `AIza` / `AQ.`, OpenRouter, NVIDIA NIM, Groq, Cerebras, DeepSeek, ChatGPT, Claude, xAI, Perplexity, Ollama...), tự nhận diện tiền tố key, nhập nhiều key cùng lúc, phân tách **Ngăn 1 (Chung)** và **Ngăn 2 (chỉ Paid)**.
- **AI Local Orchestrator (`Qwen3-0.6B`) & chấm điểm P/P:** Tự động phân loại intent, chọn model có điểm Performance/Price tốt nhất trong chế độ **Tự động**, bổ sung chế độ **Local** để chat trực tiếp trên thiết bị và chế độ **Thủ công** hỗ trợ cú pháp riêng của từng provider.
- **Auto-Recall, Auto-Branch & So sánh nhánh A/B:** Cho phép bật/tắt độc lập Auto-Recall và Auto-Branch (3 hướng: Recall trực tiếp, Tạo nhánh phiên bản không xóa lịch sử cũ, và A/B Testing), tích hợp hộp thoại **So sánh nhánh A/B** song song trên Desktop và Mobile.
- **Skills (`SKILL.md`) & AI Memory:** Hỗ trợ chuẩn `SKILL.md` của Claude, tìm & cài skill từ GitHub/URL, lưu ký ức và đồ thị thực thể tích hợp trực tiếp trong Cài đặt.
- **Nén ngữ cảnh (`<= 10%`), JSON Import/Export & Lệnh tắt:** Nén hội thoại dài kèm lựa chọn số prompt giữ lại tối đa 10%, sao lưu/khôi phục JSON giữ nguyên liên kết nhánh, chip lệnh `/...` 1 chạm và phím tắt bàn phím.
- **Cổng API cục bộ chuẩn OpenAI:** Cho phép VSCode, Cursor, Python, Open WebUI, n8n gọi vào Alpha qua model `alpha/auto` với xác thực Bearer token.
- **Hoàn thiện giao diện & phát hành đa nền tảng:** Thêm chủ đề Theo hệ thống, Tùy chỉnh cỡ chữ, chuẩn hóa viết hoa Tiếng Việt & Tiếng Anh 100%, chuẩn hóa bundle/application ID phát hành (`com.ngkyann.alpha`), Android `url_launcher` queries & `allowBackup="false"`, macOS `network.server` release entitlement, và sửa thứ tự tin nhắn + co gọn bong bóng prompt người dùng.
