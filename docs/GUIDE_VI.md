# Hướng Dẫn Sử Dụng & Tích Hợp Chi Tiết Alpha (`v1.2.0+3`)

Tài liệu này hướng dẫn nhanh toàn bộ tính năng của **Alpha `v1.2.0+3`**: quản lý API key & `Select Mode`, **đua song song key miễn phí**, **`Lưu trữ` (`.alpha.zip`)**, **`Module` (`Skills` / `Plugins` / `Link`)**, **`Personal Intelligence` (`Memory Summary`)**, **`Theme` 4 mùa & 4 gói icon**, và **`Local API Gateway` + Cầu nối Web (`https://alpha-bet.pages.dev/app/alpha/`)**.

---

## Phần 1: Thêm API key, `API Key Manager` & `Select Mode`

1. Ở sảnh trống, nhấn nút **`Add API Key`** để mở thẳng hộp nhập key *(hoặc vào `Thanh bên → Cài đặt → API key & nhà cung cấp`)*. Alpha tự nhận diện tiền tố key (Gemini, OpenAI, OpenRouter, NVIDIA NIM, Groq, DeepSeek...) và **không cần nhập URL**.
2. Khi đã có key, nút góc trên bên trái hiển thị **`API Key Manager (bật/tổng)`** — bấm để bật/tắt nhanh từng key đang dùng mà không cần rời màn hình chat.
3. Mở menu **`...` → `Select Mode`** để chuyển nhanh giữa **`Auto`** (AI điều phối chọn model tối ưu và **đua song song tối đa `3` route Ngăn 1** để tăng tốc; không đua key Ngăn 2 Paid-Only), **`Manual`** (cho phép lọc `Auto` / `Free` / `Paid Only`) và **`Local`** (`Alpha AI` offline trên bản Native).

---

## Phần 2: Trung tâm `Lưu trữ` (`Storage`) & sao lưu `.alpha.zip`

Mở **`Thanh bên → Lưu trữ`** để quản lý toàn bộ dữ liệu trên thiết bị:
- **3 tab rõ ràng:** **`Ảnh`**, **`Thư mục`** và **`Trò chuyện`** (xem dung lượng từng ảnh/tệp, tổng dung lượng, xóa đồng bộ khỏi SQLite và ổ đĩa, hoặc xuất/nhập JSON hội thoại).
- **Hạn mức dung lượng theo nền tảng:** **Web `1–5 GB` (mặc định `1 GB`)**; **Native `5–50 GB` (mặc định `10 GB`)**.
- **Sao lưu / khôi phục toàn bộ `.alpha.zip`:** Định dạng ZIP chuẩn gồm `manifest.json`, `metadata.json`, `conversations.json`, `images/` và `files/` (có kiểm tra chống ZIP bomb, path traversal và hạn mức thực tế).

---

## Phần 3: Trung tâm `Module` (`Skills` / `Plugins` / `Link`)

Mở **`Thanh bên → Module`**:
- **`Skills`:** Chuẩn `SKILL.md`, mặc định cài `find-skills`, hỗ trợ tìm kiếm GitHub đa đường dẫn, Import/Export `.md`/`.json`.
- **`Plugins` (nội bộ):** Quản lý **`ATL`** (nhấn từng chip `[tag]` để mở hộp thoại tra cứu chi tiết công dụng), **`Tìm kiếm web`**, **`Nén ngữ cảnh`**, **`Cổng API cục bộ`** và **`Gọi trợ lý`**.
- **`Link`:** 6 gợi ý nhanh (`Facebook`, `Gmail`, `YouTube`, `Shopee`, `GitHub`, `Google Drive`) và CRUD bookmark riêng (chỉ nhận `http://`/`https://`, không giả lập OAuth).

---

## Phần 4: `Composer` nâng cao, `Điều chỉnh AI` & đặt lại tiêu đề hội thoại

- **Menu `+` mở rộng:** **Chụp ảnh**, **Chọn ảnh từ thư viện**, **Tải tệp lên (`Ctrl + U`)**, **Thêm từ `Lưu trữ`** (tái sử dụng tệp gốc, không nhân đôi dung lượng), **Tham chiếu đoạn chat khác** (chỉ đọc, không sửa chat gốc) và **Chèn `Link` nhanh**.
- **Tốc độ nhả chữ:** Trong **`Điều chỉnh AI`**, chọn `Slow (300)` / `Normal (600)` / `Fast (900)` kt/s; bật `Dev Mode` để kéo thanh trượt từ `100` đến `1000` kt/s.
- **Tự ẩn/hiện khi cuộn:** Vuốt lên hoặc xuống đều thu gọn ô nhập để đọc thoải mái; cuộn xuống đáy, nhấn nút **`Hiện ô nhập`** hoặc phím **`Space`** để mở lại.
- **Cập nhật tiêu đề hội thoại:** Bấm trực tiếp vào **tiêu đề (topic)** trên thanh trên cùng để AI (ưu tiên key Free) nén ngữ cảnh rồi đặt lại tên ngắn gọn *(giới hạn `1` lần mỗi `10` prompt để tiết kiệm token)*.

---

## Phần 5: `Theme`, 4 mùa, 4 gói icon & hiệu ứng tuyết tương tác

Vào **`Cài đặt → Giao diện`**:
- **5 chế độ theme:** `Theo hệ thống`, `Sáng`, `Tối`, `Xám` và **`4 mùa`** (tự khóa đúng mùa hiện tại).
- **4 gói icon khác hình học:** `Flutter Default`, `Alpha` (duotone bo tròn), `Minimal` (nét kỹ thuật góc vuông mảnh) và `Seasonal` (hào quang dịu + họa tiết góc theo mùa).
- **Hiệu ứng nâng cao (mùa đông):** Tuyết dày `125` bông rơi chậm ngẫu nhiên, tuyết đọng toàn đáy app (trên máy tính **giữ chuột trái kéo** để dạt tuyết, trên điện thoại vuốt trực tiếp; tuyết đang rơi không bị đẩy), và tuyết trên đỉnh `Composer` sẽ tan một phần mỗi lần bấm gửi.

---

## Phần 6: `Personal Intelligence` (`Memory Summary` & Lời chào thời gian thực)

Vào **`Cài đặt → AI & Bộ nhớ`**:
- **Lời chào cá nhân hóa theo thời gian thực:** Tự đổi lời chào ở sảnh trống theo buổi, cuối tuần và thói quen giờ mở app cục bộ (có công tắc tắt về câu chào tĩnh).
- **`Memory Summary`:** Tự trích xuất `Cốt lõi`, `Lập trình & Dự án`, `Thói quen & Lịch trình` 100% cục bộ — **loại trừ hoàn toàn Cuộc trò chuyện tạm thời `24h`**. Hỗ trợ `Cập nhật`, thêm, sửa và xóa từng mục.
- **Công tắc riêng (`Tham chiếu dữ liệu cá nhân trong hội thoại`):** **Mặc định TẮT** — chỉ khi bật, AI mới được đọc `Memory Summary` khi trả lời.

---

## Phần 7: `Local API Gateway` & Cầu nối Web (`https://alpha-bet.pages.dev/app/alpha/`)

1. Mở **`Module → Plugins → Cổng API cục bộ → Mở`** *(hoặc `Cài đặt` / `Ctrl + K`)*.
2. Trên bản Native: chọn Port (`11480`), `Allow LAN` (có cảnh báo HTTP nếu bật), nhấn **Bật server**, sao chép **Bearer Token** 256-bit.
3. Trong mục **Cấu hình nâng cao & Allowlist**: chỉnh `Model mặc định` (`alpha/auto`), `Stream SSE mặc định`, `Timeout (10–300s)`, giới hạn body (`256 KB – 8 MB`) và bật preset **`https://alpha-bet.pages.dev`** (tuyệt đối không hỗ trợ wildcard `*`).
4. Chọn nhanh 1 trong 4 mẫu tích hợp: **`curl`**, **`Python SDK`**, **`JavaScript / Fetch`**, **`VSCode Continue / Cursor`**; theo dõi kết quả **`Kiểm tra /health`** và lọc log **`Chỉ lỗi`**.
5. Trên bản **Web** (`https://alpha-bet.pages.dev/app/alpha/`): nhập URL Gateway Desktop + Bearer Token (chỉ lưu trong phiên) rồi nhấn **`Kiểm tra /health`**. *(Lưu ý: Chrome/Edge hỗ trợ Private Network Access tới `127.0.0.1`; Safari/Firefox có thể chặn Mixed Content `HTTPS → HTTP`.)*

---

## Phần 8: Phím tắt mặc định (`v2`)

- **`Ctrl + K`:** Command Palette toàn app (`Help`, tìm trang & gạt công tắc nhanh).
- **`Ctrl + U`:** Tải tệp • **`Ctrl + F`:** Tìm tin nhắn • **`Ctrl + J`:** Chat mới • **`Ctrl + D`:** Xóa chat.
- **`Ctrl + B`:** Nhánh từ prompt cuối • **`Ctrl + M`:** Nén ngữ cảnh • **`Ctrl + E`:** Xuất JSON • **`Ctrl + I`:** `Model Analytics` • **`Ctrl + G`:** `Module`.
- **`Esc`:** Ưu tiên đóng trang / hộp thoại / pane nội tuyến đang mở trước khi đóng/mở thanh bên.
