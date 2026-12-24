# Hướng Dẫn Sử Dụng & Tích Hợp Chi Tiết Alpha (Cho Người Mới Bắt Đầu)

Tài liệu này hướng dẫn từng bước từ con số 0 cách dùng toàn bộ hệ thống mới của **Alpha**: lấy API Key, dùng **AI Local Orchestrator & Bảng Thống Kê P/P**, cài đặt **Claude Skills (`SKILL.md`) & Memory**, và **gọi Alpha qua API từ ứng dụng bên ngoài**.

---

## Phần 1: Lấy API Key Đầu Tiên (Không Cần Nhập URL)

Nếu bạn chưa từng có API Key, nên bắt đầu với **Google Gemini** hoặc **OpenRouter** (đều có gói miễn phí):

1. Mở **Alpha** → bấm biểu tượng **Bánh răng (Settings)** ở góc trên bên phải.
2. Ngay trong phần **Nhà cung cấp & API Keys**, bạn sẽ thấy mục **"Chưa có API Key? Điều hướng & hướng dẫn nhanh"** (các nhà cung cấp bạn đã có key sẽ tự động ẩn cho gọn).
3. Bấm vào chip **Google Gemini (Free)** hoặc **OpenRouter (Free)**:
   - Bấm **"Mở trang lấy Key"** → đăng nhập bằng tài khoản Google/GitHub.
   - Bấm **Create API Key** và sao chép chuỗi key.
   - Quay lại Alpha, bấm **"Dán Key ngay"** → dán chuỗi key vào → bấm **Lưu**. Alpha tự nhận diện nhà cung cấp và tự điền sẵn endpoint chuẩn, **không cần nhập URL**.
4. Nếu bạn có nhiều key (VD: 2–3 key Gemini hoặc vừa có Gemini + OpenRouter + Groq), bấm **"Thêm API key"** để thêm từng key vào **Ngăn 1** hoặc **Ngăn 2 (chỉ Paid)** nhằm xoay vòng tự động khi hết lượt miễn phí.

---

## Phần 2: AI Local Điều Phối & Bảng Thống Kê P/P

- **Vai trò của AI Local (`Alpha AI`):** Không chỉ dùng để chat offline (trên Android, iOS, Windows, Linux, macOS; bản Web không dùng model `.gguf`), khi bạn để chế độ **Auto**, AI Local (kết hợp phân tích nhanh) sẽ tự động đọc câu hỏi của bạn để xác định:
  - Đây là câu hỏi **Coding**, **Reasoning (suy luận sâu)**, **Summarization (tóm tắt)**, **Vision (có ảnh)** hay **Quick Chat**?
  - Skill `SKILL.md` nào và ký ức (`ai-memory`) nào cần kích hoạt?
  - Model nào trong toàn bộ các API Key bạn đang có đạt điểm **P/P (Performance / Price)** cao nhất cho đúng yêu cầu đó?
- **Xem Bảng Thống Kê P/P:**
  - Bật **Dev Mode** trong **Cài đặt → Chế độ làm việc**, sau đó chọn **Thống kê model & P/P** ngay trong Cài đặt.
  - Bạn có thể gõ thử một câu prompt mẫu vào ô **"Thử đánh giá P/P"** để xem AI Local chấm điểm `0–100` (hạng `S / A / B / C`) và lý do chọn model cho từng provider.

---

## Phần 3: Tích Hợp Skills (`SKILL.md`), Duyệt Web Realtime & AI Memory

Alpha sử dụng chung chuẩn **`SKILL.md` của Claude** (phần đầu là YAML `---`, phần dưới là hướng dẫn Markdown).

1. Mở **Sidebar** → chọn **Skills**.
2. **Skill mặc định tích hợp sẵn:** chỉ **`find-skills`** (hỗ trợ tìm & cài skill thật qua công cụ agent). Các kỹ năng gợi ý khác (`spec-kit`, `ai-memory`, `graphiti-context`, `graphify`) nằm sẵn trong tab **Khám phá skills** để bạn cài khi cần.
3. **Cách tự động tìm & tải skill từ GitHub:**
   - Chuyển sang tab **Khám phá skills**.
   - Gõ từ khóa (VD: `graphify`, `flutter`, `code-review`, `memory`, `spec`) rồi bấm **Tìm**, hoặc dán trực tiếp link repo GitHub / link raw `SKILL.md` rồi bấm **Tải từ URL**.
   - Có thể xuất/nhập kỹ năng bằng tệp `.md` hoặc `.json` ngay trên thanh tiêu đề **Skills**.
   - Bấm **Tải & Cài** → Skill sẽ tự hoạt động khi gặp từ khóa hoặc khi bạn gõ `/tên-skill` trong ô chat!

---

## Phần 4: Biến Alpha Thành API Server Để Gọi Từ Ứng Dụng Khác

*(Tính năng này chạy trên ứng dụng **Windows, Linux, macOS, Android, iOS**; trình duyệt Web không cho phép mở cổng TCP Server).*

### Bước 1: Bật API Server trong Alpha
1. Mở **Sidebar** → chọn **Cổng API cục bộ**.
2. Kiểm tra cổng mặc định `11480` (chỉ lắng nghe `127.0.0.1` trên máy của bạn để an toàn).
3. Bấm **"Bật Server"**.
4. Sao chép **Bearer Token** (dạng `alpha_...`) hiển thị trên màn hình.
5. Bấm **"Tự kiểm tra API (Self-Test)"** — nếu hiện `HTTP 200 OK`, server đã sẵn sàng!

### Bước 2: Gọi thử từ Terminal (Windows PowerShell / Linux / macOS)

```powershell
curl.exe -X POST "http://127.0.0.1:11480/v1/chat/completions" `
  -H "Content-Type: application/json" `
  -H "Authorization: Bearer THAY_TOKEN_CUA_BAN_VAO_DAY" `
  -d '{"model": "alpha/auto", "messages": [{"role": "user", "content": "Xin chào Alpha!"}]}'
```

> **Mẹo:** Đặt `"model": "alpha/auto"` để mọi ứng dụng bên ngoài tự động được hưởng **AI Local Orchestrator + chấm điểm P/P + xoay nhiều API Key** của Alpha!

### Bước 3: Gọi từ Python (dùng thư viện `openai` chính thức)

1. Cài đặt SDK OpenAI (chỉ làm 1 lần):
   ```bash
   pip install openai
   ```
2. Chạy đoạn code sau:
   ```python
   from openai import OpenAI

   client = OpenAI(
       base_url="http://127.0.0.1:11480/v1",
       api_key="THAY_TOKEN_CUA_BAN_VAO_DAY",
   )

   response = client.chat.completions.create(
       model="alpha/auto",
       messages=[
           {"role": "user", "content": "Viết giúp tôi hàm đọc file JSON bằng Python"}
       ],
   )

   print(response.choices[0].message.content)
   ```

### Bước 4: Dùng trong VSCode (Continue / Cursor / Open WebUI / n8n)
Bất kỳ công cụ nào hỗ trợ **"OpenAI Compatible API"** đều kết nối được với Alpha bằng 3 thông số:
- **API Base URL:** `http://127.0.0.1:11480/v1`
- **API Key:** `<Bearer Token trong màn hình API Server>`
- **Model Name:** `alpha/auto` (hoặc bất kỳ tên model nào có trong `GET /v1/models`)

---

## Phần 5: Tính Năng Độc Quyền & Hệ Thống 2 Ngăn Free/Paid (Milestone 3)

### 1. Hệ thống 2 Ngăn API Key cho mỗi Provider (kèm NVIDIA NIM & ưu tiên Free)
Alpha hỗ trợ sẵn **NVIDIA NIM**, **Google Gemini**, **OpenRouter**, **Groq**, **Cerebras**, **GitHub Models**, **Hugging Face**, **Cohere**, **SambaNova**, **Alibaba Qwen**, **Mistral**, **OpenAI**, **Anthropic**, **DeepSeek**, **xAI (Grok)**, **Perplexity**, **Together AI**, **Ollama** (không cần nhập URL):
- **Ngăn 1 (Bắt buộc có đầu tiên — Tổng quát / Free-ưu tiên):** Nhận mọi API Key (Free hoặc Paid). Nếu bạn chỉ có Key Paid của ChatGPT/Grok, hãy nhập vào Ngăn 1.
- **Ngăn 2 (Chỉ nhận API Key PAID):** Chỉ thêm được khi Ngăn 1 đã có key. AI Local Orchestrator sẽ gửi prompt bình thường qua **Ngăn 1 (Free)** và tự động điều hướng prompt chứa dữ liệu cá nhân/nhạy cảm (email, CCCD, mật khẩu...) sang **Ngăn 2 (PAID)**.
- Mở app & chat **AI Local** không bắt buộc API Key; chế độ **Auto** cần tối thiểu 1 API Key bất kỳ; chỉ định **Provider riêng** (như Grok/NVIDIA) yêu cầu đúng API Key của Provider đó.

### 2. Tạo nhánh, Auto-Branch, Auto-Recall, so sánh A/B & nén ngữ cảnh
- **Auto-Recall & Auto-Branch độc lập:** Trong **Cài đặt → AI & bộ nhớ**, bạn có thể bật/tắt riêng từng công tắc hoặc chọn nhanh 3 chế độ phối hợp (**Recall trực tiếp**, **Tạo nhánh phiên bản**, **A/B Testing**). Khi bật **Auto-Branch**, sửa hoặc gọi lại prompt cũ sẽ tạo nhánh mới thay vì xóa câu trả lời cũ.
- **Tạo nhánh thủ công & So sánh A/B:** Nút **Tạo nhánh hội thoại** trên từng tin nhắn vẫn hoạt động độc lập để trích nhánh tại điểm bất kỳ; khi có từ 2 nhánh trở lên, nhấn chip **So sánh A/B** ở đầu khung chat để đối chiếu trực tiếp hai phiên bản cạnh nhau.
- **Xuất / nhập JSON:** Trong **Thanh bên (Sidebar)** hoặc **Cài đặt → Giao diện & JSON**, chọn **Xuất JSON** để sao lưu hoặc **Nhập JSON** để khôi phục trên điện thoại & máy tính.
- **Nén ngữ cảnh (giữ tối đa 10% prompt):** Khi cuộc trò chuyện dài khiến ngữ cảnh nặng, Alpha hỏi bạn chọn số prompt gần nhất giữ nguyên vẹn (tối đa 10% số prompt đã nhắn) rồi nén phần cũ — nếu bạn chọn **Không nén, chat tiếp**, bạn vẫn trò chuyện bình thường.

### 3. Lệnh tắt tùy chỉnh (dùng tốt trên cả Android/iOS lẫn PC)
- Vào **Cài đặt → Lệnh tắt**, thêm lệnh dạng `/review`, `/tomtat`, `/fix` kèm mẫu `{{input}}` và ghim lên thanh nhập chat để chạm 1 tay trên điện thoại, hoặc chỉnh phím tắt bàn phím trên PC.
