# Hướng Dẫn Sử Dụng & Tích Hợp Chi Tiết Alpha (`v1.1.0+2`)

Tài liệu này hướng dẫn từng bước cách dùng toàn bộ tính năng hiện có của **Alpha**: lấy API key (không cần nhập URL), dùng **AI Local (`Alpha AI`) & Bảng thống kê P/P**, cài **Skills (`SKILL.md`) & duyệt web realtime**, dùng **Trò chuyện tạm thời (`24h`)**, **Auto-Recall / Auto-Branch (`1/2`, `2/2`)**, **Bong bóng chat AI** và gọi Alpha qua **Cổng API cục bộ chuẩn OpenAI**.

---

## Phần 1: Lấy API key đầu tiên (không cần nhập URL)

Nếu bạn chưa từng có API key, nên bắt đầu với **Google Gemini** hoặc **OpenRouter** (đều có gói miễn phí):

1. Mở **Alpha** → mở **Thanh bên (Sidebar)** → chọn **Cài đặt** *(hoặc nhấn `Ctrl + K` trên Desktop/Web và gõ `Settings` / `Cài đặt`)*.
2. Chọn mục **API key & nhà cung cấp** → phần **Hướng dẫn lấy key nhanh** (các nhà cung cấp đã có key sẽ tự động ẩn cho gọn; biểu tượng 🔑 là gói miễn phí/chung, 💵 là trả phí).
3. Bấm trực tiếp vào dòng **Google Gemini** hoặc **OpenRouter**:
   - Bấm **Mở trang lấy Key** → đăng nhập bằng tài khoản Google/GitHub.
   - Bấm **Create API Key** và sao chép chuỗi key.
   - Quay lại Alpha, bấm **Dán Key ngay** → dán key → bấm **Lưu**. Alpha tự nhận diện tiền tố key và dùng endpoint chính thức, **không cần nhập URL**.
4. Nếu có thêm key khác, bấm **Thêm API key** để nhập từng key vào **Ngăn 1** hoặc **Ngăn 2 (chỉ Paid)** nhằm xoay vòng khi hết lượt miễn phí. *(Từ `v1.1.0`, tính năng nhập nhiều key đồng thời đã được gỡ để giao diện gọn và rõ ràng hơn.)*

---

## Phần 2: Chế độ làm việc (`Chat Mode` / `Dev Mode`), AI Local & Bảng thống kê P/P

- **Chuyển nhanh chế độ làm việc** tại **Cài đặt → Chế độ làm việc**:
  - **`Chat Mode` (mặc định):** giao diện gọn nhẹ để dùng ngay, ẩn các tùy chọn nâng cao.
  - **`Dev Mode`:** mở khóa toàn bộ công cụ nâng cao (chi tiết kỹ thuật lỗi, `Context/T/K/P`, thẻ `[` **ATL**, **2 Ngăn key**, **Thống kê model & P/P**, **Cổng API cục bộ**, Import/Export JSON/Skills, `Concise System Prompt`, đồ thị thực thể). Chuyển đổi không làm mất dữ liệu.
- **Vai trò của AI Local (`Alpha AI`):** Chạy chat ngoại tuyến trên **Android, iOS, Windows, Linux, macOS** (bản Web tự loại bỏ `.gguf`), đồng thời ở chế độ **Auto** đóng vai trò điều phối chọn model có điểm **P/P (`0–100`, hạng `S/A/B/C`)** cao nhất.
- **Trích xuất / Nhập model `.gguf` (Desktop):** Trên Windows/Linux/macOS, vào **Cài đặt → AI & bộ nhớ → `Alpha AI` (Local)** để trích xuất hoặc nhập model `.gguf` tùy chỉnh (copy dạng stream, xác thực 4 byte header `GGUF`, tự rollback nếu file lỗi).
- **Xem Bảng thống kê P/P:** Bật **Dev Mode** → **Cài đặt → Thống kê model & P/P**.

---

## Phần 3: Trò chuyện tạm thời (`24h`), Auto-Recall, Auto-Branch (`1/2`, `2/2`) & So sánh `A/B`

- **Trò chuyện tạm thời (`24h`):**
  - Bấm biểu tượng **đồng hồ cát** ngay trên **TopBar** để bật (cát chảy liên tục, sảnh chờ & ô nhập chuyển tông vàng hổ phách); bấm lại lần nữa để tắt (đồng hồ cát đứng yên).
  - Trên **điện thoại (`< 600px`)**, nút đồng hồ cát chỉ hiện ở **sảnh chính** và tự ẩn khi vào bên trong một cuộc trò chuyện.
  - Cuộc trò chuyện tạm thời tự xóa sau `24h` kể từ tin nhắn đầu tiên, cảnh báo màu cam khi còn `< 3h`. Khi đang mở chat tạm thời đã lưu, banner trên đầu cho phép **Gia hạn +1 ngày** (1 lần/ngày) hoặc **Giữ vĩnh viễn**.
- **Auto-Recall & Auto-Branch (`1/2`, `2/2`):**
  - Trong **Cài đặt → AI & bộ nhớ**, bạn có thể bật/tắt độc lập 2 công tắc để tạo 3 cách hoạt động (`Recall trực tiếp`, `Tạo nhánh phiên bản`, `A/B Testing`).
  - **Chỉnh sửa prompt trực tiếp tại chỗ (Inline Edit)** kèm đổi model ngay trong khung sửa.
  - **Thao tác tách theo thiết bị:** trên **điện thoại**, chạm 1 lần vào bong bóng để sao chép nhanh và nhấn giữ để mở menu; trên **Laptop/PC**, giữ hàng nút bên dưới và hỗ trợ chuột phải.
  - Bấm thẳng vào **badge tên model** trên phản hồi AI để đổi model khác và tạo lại ngay.
  - Bấm nút **`A/B`** duy nhất ở đầu khung chat (khi có nhiều phiên bản/nhánh) để đối chiếu **So sánh đồng thời** hoặc **So sánh khác biệt**.
- **Nhánh hội thoại độc lập & nén ngữ cảnh (`<= 10%`):** Chọn **Tạo nhánh hội thoại** từ menu tin nhắn để nén ngữ cảnh trước đó sang cuộc trò chuyện mới sạch sẽ (độc lập với 2 công tắc Auto). Khi ngữ cảnh nặng, Alpha cho phép giữ lại tối đa `10%` số prompt gần nhất rồi nén phần cũ — hoặc bỏ qua để chat tiếp.

---

## Phần 4: `Composer` mới, Skills (`SKILL.md`) & Duyệt web realtime

- **Ô nhập (`Composer`):** Tự ẩn khi cuộn xuống (khi bàn phím đóng & ô nhập không focus) và hiện lại khi cuộn lên. Gõ `/` để mở gợi ý lệnh tắt, gõ `[` (trong `Dev Mode`) để gợi ý thẻ **ATL**. Bấm nút **Điều chỉnh AI** (3 preset + Suy luận + Duyệt web + mục Nâng cao trong `Dev Mode`). Nút **`+`** hỗ trợ **Chụp ảnh**, **Chọn ảnh từ thư viện** và **Tải tệp lên (`Ctrl + U`)**. Mỗi cuộc trò chuyện tự lưu bản nháp riêng.
- **Skills (`SKILL.md`):** Mở **Thanh bên → Skills**. Mặc định chỉ cài sẵn **`find-skills`**; các gợi ý khác (`spec-kit`, `ai-memory`, `graphiti-context`, `graphify`) nằm ở tab **Khám phá skills** (tìm ưu tiên GitHub đa đường dẫn, hỗ trợ Import/Export `.md` và `.json`).
- **Duyệt web realtime & Agent Tool Loop:** Khi bật **Chế độ duyệt web** hoặc gọi `find-skills`, Alpha dùng Native Web Search của provider (có fallback an toàn) kết hợp 4 tool (`web_search`, `fetch_url`, `search_skills`, `install_skill` — luôn hiện **thẻ xác nhận bắt buộc** trước khi lưu skill mới vào SQLite).

---

## Phần 5: Bong bóng chat AI & Gọi trợ lý (`"Hey Alpha"`)

- **Bong bóng chat nổi:** Bật/tắt tại **Cài đặt → Bong bóng chat & gọi trợ lý** hoặc menu **`...`**. Sau `5s` không tương tác bong bóng tự nép cạnh (`45%` opacity); **chạm 1** đánh thức sáng rõ, **chạm 2** mở khung chat mini; kéo xuống nút `×` ở đáy để tắt. *(Trên Windows/Web, bong bóng chạy trong `Overlay` riêng.)*
- **Khẩu lệnh tiếng Anh (`WakeWordService`):** Mặc định `"Hey Alpha"` (tùy chỉnh ASCII tối thiểu 2 từ tiếng Anh). *Lưu ý:* dịch vụ validate & định dạng `keywords.txt` đã hoàn thiện, nhưng binary KWS `sherpa_onnx` offline chưa được đóng gói sẵn trong repo.

---

## Phần 6: Gọi Alpha qua Cổng API cục bộ chuẩn OpenAI

*(Khả dụng trên **Android, iOS, Windows, Linux, macOS**; bản Web không hỗ trợ mở TCP server.)*

1. Bật **Dev Mode** → **Cài đặt → Cổng API cục bộ**.
2. Kiểm tra cổng mặc định `11480` (chỉ lắng nghe `127.0.0.1` để an toàn; chế độ LAN hiển thị cảnh báo HTTP không mã hóa).
3. Bấm **Bật server**, sao chép **Bearer Token** (256-bit dạng `alpha_...`) và bấm **Tự kiểm tra API**.
4. Lưu ý bảo mật: gateway không bật wildcard CORS `*`, so sánh token theo thời gian hằng, giới hạn body `2 MB` (HTTP `413`), trả HTTP `400` cho JSON lỗi và ẩn chi tiết lỗi nội bộ ở HTTP `500`.

### Ví dụ gọi bằng PowerShell
```powershell
curl.exe -X POST "http://127.0.0.1:11480/v1/chat/completions" `
  -H "Content-Type: application/json" `
  -H "Authorization: Bearer THAY_TOKEN_CUA_BAN_VAO_DAY" `
  -d '{"model": "alpha/auto", "messages": [{"role": "user", "content": "Xin chào Alpha!"}]}'
```

### Ví dụ gọi bằng Python (`openai` SDK)
```python
from openai import OpenAI

client = OpenAI(
    base_url="http://127.0.0.1:11480/v1",
    api_key="THAY_TOKEN_CUA_BAN_VAO_DAY",
)

response = client.chat.completions.create(
    model="alpha/auto",
    messages=[{"role": "user", "content": "Viết hàm đọc file JSON bằng Python"}],
)

print(response.choices[0].message.content)
```

---

## Phần 7: Phím tắt mặc định (`v2`)

- **`Ctrl + K`:** Command Palette toàn app (tìm kiếm, bật/tắt cài đặt trực tiếp & xem `Help`).
- **`Ctrl + U`:** Tải tệp • **`Ctrl + F`:** Tìm tin nhắn • **`Ctrl + J`:** Chat mới • **`Ctrl + D`:** Xóa chat.
- **`Ctrl + B`:** Nhánh từ prompt cuối • **`Ctrl + M`:** Nén ngữ cảnh • **`Ctrl + E`:** Xuất JSON • **`Ctrl + I`:** Thống kê P/P • **`Ctrl + G`:** Skills.
- **`Esc`:** Ưu tiên đóng trang/hộp thoại đang mở trước khi đóng/mở thanh bên.
