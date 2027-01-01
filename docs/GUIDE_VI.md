# Hướng Dẫn Sử Dụng & Tích Hợp Chi Tiết Alpha (`v2.0.0+7`)

Tài liệu này hướng dẫn nhanh toàn bộ tính năng của **Alpha `v2.0.0+7`**: mở cold vào sảnh chính + cử chỉ vuốt 2 chiều, **gom nhóm nhánh hội thoại**, **dán ảnh nhanh & tự nén văn bản dài thành tệp tạm**, gợi ý sảnh ngẫu nhiên, API key & `Select Mode`, **`Lưu trữ` (`.alpha.zip` + `%`)**, **`Module` (`Skills` / `Plugins` / `Link`)**, **Bong bóng chat AI Zalo-style**, **giới hạn ngữ cảnh `1M`**, **`Personal Intelligence`**, **`Theme` Theo mùa** và **`Local API Gateway`**.

---

## Phần 1: Thêm API key, `API Key Manager` & `Select Mode`

1. Ở sảnh trống, nhấn nút **`Add API Key`** để mở thẳng hộp nhập key *(hoặc vào `Thanh bên → Cài đặt → API Keys`)*. Alpha tự nhận diện tiền tố key (Gemini, OpenAI, OpenRouter, NVIDIA NIM, Groq, DeepSeek...) và **không cần nhập URL**.
2. Khi đã có key, nút góc trên bên trái hiển thị **`API Key Manager (bật/tổng)`** — bấm để bật/tắt nhanh từng key đang dùng mà không cần rời màn hình chat.
3. Mở menu **`...` → `Select Mode`** để chuyển nhanh giữa **`Auto`** (AI điều phối chọn model tối ưu và **đua song song tối đa `3` route API Key** để tăng tốc; không đua **API Key Paid**), **`Manual`** (cho phép lọc `Auto` / `Free` / `Paid Only`) và **`Local`** (`Alpha AI` offline trên bản Native).

---

## Phần 2: Trung tâm `Lưu trữ` (`Storage`) & sao lưu `.alpha.zip`

Mở **`Thanh bên → Lưu trữ`** để quản lý toàn bộ dữ liệu trên thiết bị:
- **3 tab rõ ràng:** **`Ảnh`**, **`Thư mục`** và **`Trò chuyện`** (xem dung lượng từng ảnh/tệp, tổng dung lượng, thanh tiến trình kèm **`%`**, xóa đồng bộ khỏi SQLite và ổ đĩa, hoặc xuất/nhập JSON hội thoại).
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

- **Menu `+` mở rộng:** **Dán từ bộ nhớ tạm**, **Chụp ảnh**, **Chọn ảnh từ thư viện**, **Tải tệp lên (`Ctrl + U`)**, **Thêm từ `Lưu trữ`** (tái sử dụng tệp gốc, không nhân đôi dung lượng), **Tham chiếu đoạn chat khác** (chỉ đọc, không sửa chat gốc) và **Chèn `Link` nhanh**.
- **Dán ảnh & nén văn bản dài:** `Ctrl+V`/`Cmd+V` dán ảnh trực tiếp trên Windows/Android; chèn ảnh/GIF trực tiếp từ bàn phím mobile. Văn bản dán `>= 1500` ký tự hoặc `>= 30` dòng tự gom thành tệp `.txt` tạm.
- **Gom nhóm nhánh hội thoại:** Trên thanh bên, các nhánh con cùng gốc hiển thị thành **1 dòng** kèm badge đếm `⑂` (bấm badge để bung/thu); trong chat có nút chuyển nhánh nhanh `1/2`.
- **Xuất / nhập `.gguf` tùy chỉnh:** Chỉ hỗ trợ trên **Windows, Linux và macOS** (bị chặn trên mobile và Web). Trên Web, thẻ **`AI Local điều phối`** trong `Model Analytics` được ẩn hoàn toàn.
- **Mở cold & cử chỉ vuốt:** Khi mở app mới luôn vào **sảnh chính**; kéo xuống ở sảnh để mở chat gần nhất, vuốt lên ở cuối cuộc trò chuyện để tạo chat mới về sảnh. Gợi ý sảnh được chọn ngẫu nhiên 3 mục mỗi lần từ kho cục bộ (`lobby_suggestions.json`).
- **Tốc độ nhả chữ & giới hạn ngữ cảnh `1M`:** Trong **`Điều chỉnh AI`**, chọn `Slow (300)` / `Normal (600)` / `Fast (900)` kt/s; bật `Advance Mode` để kéo tốc độ `100–1000` kt/s và tùy chỉnh **Giới hạn ngữ cảnh tối đa `1M`** (`256K`, `512K`, `1M` hoặc nhập `k`/`m`).
- **Bộ lệnh tắt `/` mặc định:** **`/summarize`** (tóm tắt), **`/plan`** (lập kế hoạch), **`/memory`** (chủ động lưu vào trí nhớ cá nhân) và **`/explain`** (giải thích ngắn gọn kèm ví dụ). Cấu hình cũ (`/fix`, `/spec`, `/translate`) được tự động chuyển đổi.
- **Thao tác tự nhiên & Mobile:** Vuốt lên hoặc xuống đều thu gọn ô nhập để đọc thoải mái; cuộn xuống đáy, nhấn nút **`Hiện thanh nhập`** hoặc phím **`Space`** để mở lại (**không tự bật con trỏ** khi mở ô nhập hoặc chọn gợi ý). Chạm ngoài ô nhập để ẩn bàn phím; vuốt/nút Back trên điện thoại hoạt động tương đương `Esc` (giữ nguyên vị trí cuộn của `Cài đặt` khi mở mục con rồi quay lại); nút cuộn xuống đáy chạy đa khung hình.
- **Cập nhật tiêu đề hội thoại:** Bấm trực tiếp vào **tiêu đề (topic)** trên thanh trên cùng để AI (ưu tiên key Free) nén ngữ cảnh rồi đặt lại tên ngắn gọn *(giới hạn `1` lần mỗi `10` prompt để tiết kiệm token)*.
- **Bong bóng chat nổi & `Wake Word`:** Trên **Android**, bật bong bóng trong `Cài đặt` (sau khi cấp quyền `SYSTEM_ALERT_WINDOW`) — bong bóng **tự ẩn khi vào app** và **tự hiện lại khi thoát app**, hỗ trợ **chat AI trực tiếp kiểu Zalo** bên ngoài app. **Giữ bong bóng 5 giây** sẽ tự tắt trong `Cài đặt` và gỡ bong bóng. **`Wake Word`** mặc định **TẮT** và yêu cầu quyền micro (`RECORD_AUDIO`).

---

## Phần 5: `Theme`, Theo mùa, 4 gói icon & hiệu ứng tuyết tương tác

Vào **`Cài đặt → Giao diện`**:
- **5 chế độ theme:** `Theo hệ thống`, `Sáng`, `Tối`, `Xám` và **`Theo mùa`** (tự khóa đúng mùa hiện tại).
- **4 gói icon khác hình học:** `Flutter Default`, `Alpha` (duotone bo tròn), `Minimal` (nét kỹ thuật góc vuông mảnh) và `Seasonal` (hào quang dịu + họa tiết góc theo mùa).
- **Hiệu ứng nâng cao (mùa đông):** Tuyết dày `125` bông rơi chậm ngẫu nhiên, tuyết đọng toàn đáy app (trên máy tính **giữ chuột trái kéo** để dạt tuyết, trên điện thoại vuốt trực tiếp; tuyết đang rơi không bị đẩy), và tuyết trên đỉnh `Composer` sẽ tan một phần mỗi lần bấm gửi.

---

## Phần 6: `Personal Intelligence` (`Memory Summary` & Lời chào thời gian thực)

Vào **`Lưu trữ → Trò chuyện`** *(có lối tắt từ **`Cài đặt → AI → Hồ sơ & trí nhớ`**)*:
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
