# Changelog

## [2.0.1] - 2027-01-02

Cập nhật tối ưu dung lượng (**v2.0.1+8**), tách bản phát hành **Full / Lite**, bổ sung kiểm tra dung lượng trống trong Windows MSI, tài liệu yêu cầu hệ thống và mở rộng bộ kiểm thử.

### Thay đổi chính
- **Tối ưu dung lượng ứng dụng (giữ nguyên AI Local `Monitor.gguf`):**
  - Giới hạn runtime native của `llamadart` về `llama_cpp` (bỏ LiteRT-LM / WebGPU / DXC `~90.4 MB` trên Windows).
  - Bật Android R8 minify/shrinkResources, `localeFilters` (`en`, `vi`), `debugSymbolLevel = "NONE"` và loại `pdfium.wasm` / `pdfium_worker.js` khỏi bản native (giữ trên Web).
  - Dùng `--split-debug-info=build/symbols --obfuscate`, Linux `strip --strip-unneeded`, WiX `CompressionLevel="high"` và Web `--no-source-maps`.
  - Gỡ `googleai_dart` (thay bằng client REST/SSE thuần `http`), thay `flutter_highlight` bằng `CodeHighlightView` (`highlight_core`, 25 ngôn ngữ) và thay `uuid` bằng `AppUuid.v4()`.
  - Bỏ bundle `pubspec.yaml` (dùng `--dart-define=APP_VERSION` / `APP_BUILD_NUMBER`), gộp icon Web trùng SHA-256 (`-165.3 KB`), xóa 62 key ARB không dùng (`-27.5 KB` trong `lib/l10n/`), chuẩn hóa `web/sqflite_sw.js` (`-9.7 KB`, bỏ comment `sourceMappingURL` treo).
- **Tách 2 bản Full / Lite trên CI & kiểm tra dung lượng MSI:**
  - `.github/workflows/release.yml` xuất song song bản **Full** (kèm `Monitor.gguf`) và **Lite** (bỏ `.gguf`) cho Android, Windows, Linux.
  - `windows/installer/Alpha.wxs` thêm `<Launch Condition="Installed OR VersionNT64 &gt;= 603" ... />` và `<ReserveCost>` (`+1 GiB` Full / `+512 MiB` Lite).
- **Tài liệu & kiểm thử:**
  - Bổ sung bảng **Yêu cầu hệ thống & dung lượng trống** (Tối thiểu / Khuyến nghị & cấu hình thiết bị) trong `README.md`.
  - Thêm unit/widget test cho `AppUuid`, `GoogleAiClient`, `CodeHighlightView`; mở rộng `release_v1_2_0_audit_test.dart` và `localization_parity_test.dart`.

---

## [2.0.0] - 2027-01-01

Phiên bản đột phá UI/UX (**v2.0.0+7**): hiệu ứng chuyển trang trượt mượt toàn app, bảng so sánh `Standard Mode` vs `Advance Mode` tối giản, đồng bộ `API Keys` kèm dropdown nhà cung cấp, rút gọn triệt để mục **`AI`**, và tách **`Hồ sơ cá nhân` + `Trí nhớ AI`** sang **`Lưu trữ → Trò chuyện`**.

### Tính năng & cải tiến mới
- **Hiệu ứng trượt trang toàn app (`AlphaSlidePageTransitionsBuilder`):** Áp dụng chuyển trang trượt ngang có parallax (`300ms`, `Curves.easeOutCubic`) cho mọi `PageRoute` trên tất cả nền tảng, trượt có hướng Hub ↔ Detail trong `Cài đặt` (`buildAlphaDirectionalSlide`) và chuyển khu vực nội tuyến `Chat` / `Lưu trữ` / `Module` / `Cài đặt` trên Desktop/Web.
- **Đổi tên & bảng so sánh `Standard Mode` vs `Advance Mode`:** Thay `Chat Mode` → **`Standard Mode`**, `Dev Mode` → **`Advance Mode`** (`SegmentedButton` hiển thị gọn `Standard` / `Advance`); thay 2 đoạn văn dài bằng bảng so sánh `✓` / `-`.
- **Đồng bộ & tối giản `API Keys`:** Thống nhất tên **`API Keys`** ngoài Hub và trong trang; bỏ giải thích ngăn dài, ghi thẳng **`API Key`** / **`API Key Paid`** ngay trên nhãn ô nhập & nhóm; chuyển chọn nhà cung cấp sang dropdown với tên đại diện mặc định theo nhà cung cấp.
- **Rút gọn `Settings → AI` & chuyển bộ nhớ sang `Lưu trữ → Trò chuyện`:** Đổi `AI & Memory` → **`AI`**, gỡ hộp giải thích 3 đoạn dài, tách **`PersonalProfileCard`** và **`AiMemoryCard`** mới sang **`Lưu trữ → Trò chuyện`** kèm 1 dòng lối tắt **`Hồ sơ & trí nhớ`** từ `Cài đặt → AI`.

---

## [1.3.1] - 2027-01-01

Cập nhật nhỏ (**v1.3.1+6**): gom nhóm nhánh hội thoại thành 1 dòng gọn gàng, dán ảnh nhanh từ clipboard/bàn phím mobile, tự nén văn bản dán dài thành tệp tạm `.txt`, cấu hình URL mặc định tải `Monitor.gguf` cho CI native và rà soát `LICENSE`.

### Tính năng & cải tiến mới
- **Gom nhóm nhánh hội thoại:** Ở thanh bên, các nhánh con cùng gốc được gom thành **1 dòng duy nhất** kèm badge đếm (nhấn badge để bung/thu danh sách nhánh con; tự bung khi tìm kiếm khớp nhánh con) và thêm nút chuyển nhánh nhanh (`1/2`) ngay trong khung chat.
- **Dán ảnh nhanh & tự nén văn bản dài thành tệp tạm:** Hỗ trợ `Ctrl+V` / `Cmd+V` dán ảnh trực tiếp trên Windows/Android (`alpha/clipboard` — ưu tiên PNG, fallback `CF_DIB → BMP` ≤ 10 MB), chèn ảnh/GIF trực tiếp từ bàn phím mobile (`ContentInsertionConfiguration`), nút `Dán từ bộ nhớ tạm` trong menu `+`, và tự động gom văn bản dán dài (`>= 1500` ký tự hoặc `>= 30` dòng) thành tệp `.txt` tạm gọn gàng.
- **CI native tự động kèm AI Local (`Monitor.gguf`):** Đặt fallback mặc định `LOCAL_AI_MODEL_URL` về bản Release `model` trên GitHub cho `build-android`, `build-windows`, `build-linux` (Web vẫn chặn cứng `0` file `.gguf`).
- **Rà soát `LICENSE`:** Bỏ tham chiếu `Section 13` không tồn tại, cập nhật năm bản quyền `2026-2027`, dẫn kênh bảo mật `/security` & `/releases`, và thêm ngoại lệ hẹp cho quyền kỹ thuật Fork của GitHub ToS.

---

## [1.3.0] - 2027-01-01

Nâng cấp trải nghiệm mở ứng dụng, cử chỉ vuốt 2 chiều, gợi ý sảnh động, bong bóng chat AI Zalo-style trên OS overlay, UI `Cổng API cục bộ` gọn gàng, nguyên tắc **`word-less`**, `%` ở Lưu trữ và giới hạn ngữ cảnh **`1M`**.

### Tính năng & cải tiến mới
- **Cold start vào sảnh chính & cử chỉ vuốt 2 chiều:** Mở app từ trạng thái cold luôn vào sảnh chính (không tự mở chat cũ); kéo xuống ở sảnh chính mở cuộc trò chuyện gần nhất, vuốt lên ở cuối cuộc trò chuyện tạo chat mới về sảnh chính (`EdgePullAction`, có vòng tiến trình + haptic).
- **Gợi ý sảnh ngẫu nhiên (`LobbySuggestionsService`):** Lưu kho gợi ý JSON cục bộ (`lobby_suggestions.json`, fallback `SharedPreferences` trên Web) kết hợp bộ có sẵn + thói quen từ `PersonalProfileSnapshot` (loại trừ Trò chuyện tạm `24h`), hỗ trợ AI Local chạy ngầm làm mới khi sẵn sàng và chọn ngẫu nhiên 3 mục mỗi lần mở sảnh.
- **Dropdown ngôn ngữ:** Thay popup chọn ngôn ngữ trong `Cài đặt` bằng `DropdownButton` nội tuyến.
- **Bong bóng chat AI Zalo-style, giữ 5s & ẩn/hiện theo vòng đời:** Tự ẩn/xóa bong bóng khi vào app (`resumed`) và tự hiện lại khi thoát app (`paused`) nếu còn bật trong `Cài đặt`; **giữ 5s** để tắt trong `Cài đặt` và gỡ bong bóng; Android `AlphaOverlayService` nâng cấp khung chat trực tiếp (`EditText` + tin nhắn cuộn + stream qua Flutter `MethodChannel`).
- **Sửa UI `Cổng API cục bộ` (Mobile & Desktop):** Bố cục đầu thẻ gọn gàng toàn chiều rộng, không còn bó cột chữ dọc; hàng `Port`/`LAN`, `Model mặc định`/`Timeout`, `Stream SSE` và thanh trượt `Max body` cân đối.
- **Nguyên tắc `word-less` toàn bộ tệp:** Rút gọn tiêu đề, phụ đề, mô tả và hint trên `l10n/*.arb`, `Cài đặt`, `Module`, `Command Palette`, `Model Selector`...; gỡ bỏ các từ thừa như `"ví dụ"`, `"VD:"`, `"e.g."`.
- **Phần trăm `%` ở Lưu trữ:** Hiển thị `%` ngay cạnh thanh tiến trình dung lượng trong `StorageScreen`.
- **Giới hạn ngữ cảnh tối đa `1M`:** Trong `Điều chỉnh AI`, thêm preset `256K`, `512K`, `1M` và ô nhập tùy chỉnh (`1K–1M`, hỗ trợ `k`/`m`).

---

## [1.2.1] - 2026-12-25

Phiên bản cập nhật trải nghiệm & sửa lỗi thực tế (**v1.2.1+4**): bong bóng chat nổi cấp hệ điều hành ngoài ứng dụng (Android `SYSTEM_ALERT_WINDOW`), xin quyền micro/overlay kèm chuyển hướng Cài đặt, làm gọn Hồ sơ cá nhân, nâng cấp `Thống kê model` không reset khi chuyển phân loại, cập nhật bộ lệnh `/`, sửa điều hướng back trên điện thoại và độ chính xác nút cuộn xuống cuối.

### Tính năng & sửa lỗi
- **Bong bóng chat nổi cấp hệ điều hành (Android Overlay):** Bổ sung `AlphaOverlayService` (`SYSTEM_ALERT_WINDOW` + Foreground Service) để bong bóng thực sự hiển thị bên ngoài ứng dụng, tự ẩn ứng dụng khi bật (`moveTaskToBack`), xin quyền hiển thị nổi lần đầu (mở thẳng màn cấp quyền hệ thống nếu chưa có). Hỗ trợ 2 ngữ cảnh: bật ở sảnh chính hoặc qua giọng nói → mở **Trò chuyện tạm thời (`24h`)**; bật khi đang trong cuộc hội thoại → tiếp tục đúng cuộc hội thoại đó.
- **Trợ lý giọng nói (`Wake Word`) mặc định tắt & xin quyền micro:** Bắt buộc xin quyền `RECORD_AUDIO` trước khi bật (trong cả `Cài đặt` và `Module → Plugins`); tự chuyển hướng đến cài đặt quyền của hệ điều hành khi bị từ chối hoặc bấm nút cài đặt quyền.
- **AI Local `.gguf` & giới hạn nền tảng:** Giữ đóng gói `Monitor.gguf` cho tất cả nền tảng trừ Web (`android`, `ios`, `windows`, `macos`, `linux`); bổ sung cảnh báo CI rõ ràng trong `.github/workflows/release.yml` nếu thiếu `LOCAL_AI_MODEL_URL`; chặn xuất/nhập tệp `.gguf` tùy chỉnh chỉ dành cho **Windows, Linux và macOS** (không hỗ trợ trên mobile/Web).
- **Hồ sơ cá nhân gọn gàng cho Mobile:** Gỡ các dòng giải thích dài, rút gọn tiêu đề còn **`Hồ sơ cá nhân`**, chuyển thanh thao tác sang nút icon gọn trên 1 hàng và Việt hóa nội dung tự trích xuất (`Hoạt động nhiều nhất khoảng ...`).
- **Thống kê model (`Model Analytics`):** Sửa lỗi reset/nhấp nháy màn hình khi chuyển đổi giữa `Chat nhanh`, `Lập trình`, `Suy luận`...; bổ sung menu chọn/ghi đè phân loại đồng bộ hai chiều ngay trong thẻ **`AI Local điều phối`**; **ẩn hoàn toàn thẻ AI Local điều phối trên bản Web**.
- **Bộ lệnh tắt `/` mới:** Giữ `/summarize`, bỏ `/fix`, `/spec`, `/translate`, thay bằng **`/plan`** (lập kế hoạch), **`/memory`** (chủ động lưu vào trí nhớ cá nhân), và **`/explain`** (giải thích ngắn gọn kèm ví dụ); tự động chuyển đổi cấu hình mặc định cũ và bỏ dòng chữ `"chạm chip"`.
- **Cài đặt Mobile & thao tác chat tự nhiên hơn:** Giữ nguyên vị trí cuộn của danh sách Cài đặt khi mở mục con (ví dụ `Theme`) rồi quay lại; thao tác vuốt/nút Back trên điện thoại hoạt động tương đương phím `Esc` thay vì thoát app; chạm bất cứ đâu bên ngoài ô nhập để bỏ chọn & ẩn bàn phím; **không tự động bật con trỏ nhập** khi bấm hiện thanh nhập hoặc chọn gợi ý; cải thiện nút cuộn xuống đáy chạy đa khung hình để cuộn kịch đáy cả khi Markdown/ảnh vừa dựng xong.

---

## [1.2.0] - 2026-12-25

Phiên bản nâng cấp lớn (**v1.2.0+3**) hoàn thiện toàn bộ trải nghiệm sảnh chờ kiểu hiện đại, hệ thống **Icon vẽ thuần Dart đa phong cách**, **Theme & Icon 4 mùa kèm hiệu ứng tuyết tương tác**, trung tâm **Lưu trữ (`.alpha.zip`)**, trung tâm **Module (`Skills` / `Plugins` / `Link`)**, **`Local API Gateway` + Cầu nối Web (`https://alpha-bet.pages.dev/app/alpha/`)**, **`Personal Intelligence` (`Memory Summary` & lời chào thời gian thực)** và **đua song song key miễn phí**.

### Tính năng & cải tiến mới
- **Sảnh chờ căn giữa Desktop, hào quang logo & `AlphaMotion`:** Đặt `Composer` giữa màn hình khi sảnh trống trên máy tính (trượt mượt xuống đáy khi gửi tin), thêm `AmbientLogoGlow` phản ứng theo theme & chế độ Trò chuyện tạm thời, và chuẩn hóa animation `AlphaReveal`/`AlphaExpand`/`AlphaScaleTap` tôn trọng `MediaQuery.disableAnimations`.
- **Hệ thống `AlphaIcons` thuần Dart (100% không phụ thuộc font lỗi):** Gỡ `lucide_icons_flutter` và `cupertino_icons`, tự vẽ vector trên lưới `24×24`. Hỗ trợ 4 gói icon khác biệt thực sự về hình học: **`Alpha` (duotone bo tròn)**, **`Minimal` (nét vuông mảnh góc nhọn)**, **`Seasonal` (hào quang dịu + họa tiết góc khóa theo mùa)** và **`Flutter Default`**.
- **Theme 4 mùa & hiệu ứng tuyết dày tương tác:** Thêm theme `4 mùa` khóa đúng mùa hiện tại, tăng mật độ tuyết mùa đông lên `125` bông đa tầng rơi chậm ngẫu nhiên, lớp tuyết tích tụ toàn đáy app (`64` cột Bézier mượt — chỉ dạt khi giữ chuột trái kéo hoặc vuốt cảm ứng; tuyết đang rơi không bị đẩy), và mũ tuyết trên đỉnh `Composer` tan một phần mỗi khi gửi tin.
- **Sidebar thu gọn (`Mini Rail 60px`), mở nội tuyến & Cài đặt 2 tầng:** Thêm nút `Tìm kiếm (Ctrl + K)` cạnh nút thu gọn sidebar; giữ nguyên Sidebar khi mở `Settings` / `Module` / `Lưu trữ` trên Desktop/Web; `Settings` 2 tầng (Hub dọc → Chi tiết chia cột); gỡ các mục trùng (`Theme & Data` → **`Theme`**, `Shortcuts & ATL` → **`Shortcuts`**, `Model Analytics & P/P` → **`Model Analytics`**).
- **Trung tâm `Lưu trữ` & sao lưu `.alpha.zip`:** Quản lý 3 tab (`Ảnh`, `Thư mục`, `Trò chuyện`), cấu hình hạn mức theo nền tảng (**Web `1–5 GB`, mặc định `1 GB`**; **Native `5–50 GB`, mặc định `10 GB`**) không giật màn hình khi kéo slider, xóa đồng bộ DB + tệp, xuất/nhập gói ZIP chuẩn `.alpha.zip` (chống ZIP bomb, path traversal, kiểm tra hạn mức thực tế & rollback khi lỗi).
- **Trung tâm `Module` (`Skills` / `Plugins` / `Link`):** Gộp `Skills` (`SKILL.md`), `Plugins` nội bộ (`ATL` có hộp thoại tra cứu chi tiết từng thẻ `[tag]`, `Web Search`, `Context Compressor`, `Local API Gateway`, `Wake Word`) và `Link` (6 preset + CRUD bookmark kiểm tra chặt `http://`/`https://`, không giả lập OAuth).
- **Nâng cấp `Composer`, `API Key Manager`, `Select Mode` & tốc độ nhả chữ:** Mở rộng menu `+` (`Thêm từ Lưu trữ` không nhân đôi dung lượng, `Tham chiếu đoạn chat khác` chỉ đọc, `Chèn Link nhanh`); nút `Add API Key` ở sảnh mở thẳng hộp nhập; thanh trên cùng đổi thành **`API Key Manager`**; menu `...` gộp chọn chế độ thành **`Select Mode`**; tốc độ nhả chữ `100–1000` kt/s (`Slow = 300`, `Normal = 600`, `Fast = 900`); bấm tiêu đề hội thoại để AI tự đặt lại tên (nén ngữ cảnh trước khi gọi, cooldown `10` prompt); mở rộng vùng chat lên `1080px`; ẩn/hiện `Composer` mượt khi cuộn; ẩn đồng hồ cát khi ở trong hội thoại.
- **Đua song song key miễn phí (Hedged Parallel Racing):** Trong `AiMode.auto` với key Ngăn 1 (`isGeneralSlot`), đua đồng thời tối đa `3` route để giảm thời gian phản hồi đầu tiên, hủy ngay các luồng chậm khi có chunk đầu; **không bao giờ đua song song key Ngăn 2 (`paidOnly`) hoặc chế độ `Manual`**.
- **Phase 7 — `Local API Gateway` & Cầu nối Web (`https://alpha-bet.pages.dev/app/alpha/`):** Bổ sung tùy chỉnh `defaultModel`, `defaultStream`, timeout `10–300s` (HTTP `504`), giới hạn body `256 KB – 8 MB` (mặc định `2 MB`, HTTP `413`), allowlist `Allowed Origins` (tuyệt đối chặn wildcard `*`), preflight PNA (`Access-Control-Allow-Private-Network: true`) cho Chromium, preset `https://alpha-bet.pages.dev`, 4 mẫu code (`curl`, `Python SDK`, `JavaScript / Fetch`, `VSCode Continue / Cursor`), kiểm tra `/health` + `/v1/models`, lọc log lỗi, và panel opt-in cho Web (token chỉ lưu trong phiên) kèm chẩn đoán Mixed Content.
- **Phase 8 — `Personal Intelligence` & Lời chào thời gian thực:** Lời chào ngẫu nhiên theo buổi/cuối tuần và lệch khung giờ mở app cục bộ (`usageHourCounts`); `Memory Summary` 3 nhóm (`Cốt lõi`, `Lập trình & Dự án`, `Thói quen & Lịch trình`) trích xuất 100% cục bộ (**loại trừ tuyệt đối Cuộc trò chuyện tạm thời `24h`**) với giao diện thêm/sửa/xóa trong `Cài đặt → AI & Bộ nhớ`; công tắc `Tham chiếu dữ liệu cá nhân trong hội thoại` **mặc định TẮT**.
- **Nút tải về trên Web (`Get App`) & đồng bộ chính sách:** Hiển thị nút tải bản Native ngay trên TopBar Web (bên trái đồng hồ cát) và cập nhật đầy đủ `app_policies.dart`, `PRIVACY_POLICY.md`, `TERMS_OF_USE.md`, `SECURITY.md`, `README.md`, `GUIDE_VI.md`.

---

## [1.1.0] - 2026-12-23

Phiên bản nâng cấp lớn (**v1.1.0+2**) chuyển sang giấy phép **Source-Available** (`https://github.com/ngkyann/Alpha`), nâng schema SQLite **v9**, tối ưu hiệu năng/UX riêng biệt cho Điện thoại vs Laptop/PC, nâng cấp **Skills & Duyệt web realtime**, **Bong bóng chat AI** và chuẩn bị **`Wake Word` tiếng Anh**.

### Tính năng & cải tiến mới
- **Nền tảng dữ liệu SQLite v9 & `AiGenerationConfig`:** Hỗ trợ phiên bản prompt `1/2`, `2/2` ngay trong cùng cuộc trò chuyện, thời hạn cuộc trò chuyện tạm thời `24h`, đổi tên `Qwen3-0.6B` thành **`Alpha AI`**, lưu cấu hình `WorkMode`, `Bubble`, `WakeWord` và model local tùy chỉnh.
- **Gửi không đơ, gõ chữ mượt, thẻ lỗi thân thiện & timeout động:** Phản hồi UI tức thời kèm spinner xoay, bộ làm mượt ký tự Grapheme (`TypingSmoother`), phân loại lỗi `429`/`401`/`402`/`5xx`/CORS thành thẻ dễ hiểu (chi tiết kỹ thuật chỉ trong `Dev Mode`), và timeout động `15s–120s` theo từng loại model.
- **Composer mới, `Điều chỉnh AI`, Chụp ảnh & Lưu nháp riêng:** Tự ẩn thanh nhập khi cuộn xuống (hiện lại khi cuộn lên), gợi ý theo `/` và `[` (`ATL` trong `Dev Mode`), nút **Điều chỉnh AI** (3 preset + Suy luận + Duyệt web + Nâng cao), chụp ảnh camera qua `image_picker`, lưu draft riêng từng cuộc trò chuyện.
- **Auto-Recall, Auto-Branch (`1/2`, `2/2`), Inline Edit & nút `A/B` duy nhất:** Chỉnh sửa prompt ngay tại chỗ kèm đổi model, hỗ trợ đầy đủ 4 tổ hợp `Auto-Branch × Auto-Recall`, hộp thoại `A/B` với 2 chế độ (**So sánh đồng thời** & **So sánh khác biệt**), tách riêng thao tác Mobile (chạm 1 sao chép / nhấn giữ mở menu) và Laptop/PC (giữ hàng nút + chuột phải).
- **Nhánh cuộc trò chuyện độc lập & Cuộc trò chuyện tạm thời `24h`:** Tạo nhánh nén ngữ cảnh sạch sẽ độc lập với 2 nút Auto; trò chuyện tạm thời có đồng hồ đếm ngược, cảnh báo cam `< 3h`, tự động xóa sau `24h`, gia hạn `+1 ngày` (1 lần/ngày) và chuyển thành vĩnh viễn.
- **Skills (`find-skills` mặc định), Progressive Disclosure, Duyệt web realtime & `Alpha AI` Local:** Sửa tìm kiếm GitHub đa đường dẫn, Import/Export `.md` & `.json`, Native Web Search (`Gemini googleSearch`, `OpenAI web_search_options`, `OpenRouter :online` có fallback), vòng lặp 4 tool (`web_search`, `fetch_url`, `search_skills`, `install_skill` kèm thẻ xác nhận bắt buộc), sửa nhãn `helium` tối đa 2 nhãn (`Free`/`Paid` + `Chat`/`Reasoning`/`Vision`), và **Trích xuất / Nhập / Khôi phục model `.gguf`** dạng stream kiểm tra magic header `GGUF` kèm auto-rollback.
- **UI/UX Điện thoại vs Laptop/PC, `Chat Mode` / `Dev Mode` & Cài đặt dọc:** Tinh gọn TopBar & Sidebar, danh sách Cài đặt dọc 10 mục (có đặt chỗ Tài khoản), bỏ nhập nhiều API key đồng thời, đổi hướng dẫn lấy key sang biểu tượng 🔑 / 💵.
- **Phím tắt `v2`, Command Palette (`Ctrl + K`) & tách `.gguf` khỏi Web:** `Ctrl + K` toàn app kèm mục `Help`, ưu tiên `Esc` đóng trang/hộp thoại trước khi đóng/mở sidebar, và tự bỏ qua `Monitor.gguf` khi build Web (`flutter >=3.41.0`).
- **Bong bóng chat AI nổi & `WakeWordService` (`"Hey Alpha"`):** Máy trạng thái 3 bước `tucked` `5s` → chạm 1 `awake` → chạm 2 `expanded` (kéo thả hít cạnh + vùng đóng `×`), cùng dịch vụ validate tiếng Anh ASCII & định dạng `keywords.txt` cho `sherpa_onnx`.
- **Chính sách Source-Available:** Đồng bộ `LICENSE`, `README.md`, `TERMS_OF_USE.md` và `app_policies.dart` theo giấy phép **Non-Commercial Research & Security Audit License**.
- **Gia cố bảo mật toàn diện & sửa lỗi bong bóng chat / UX trò chuyện tạm thời:** Mã hóa API key & Bearer token bằng `flutter_secure_storage` (Android `minSdk = 24`), chặn HTTP cleartext mặc định trên Android, bổ sung `SsrfGuard` + kiểm soát redirect, chống ZIP bomb, che khóa bí mật trong log/thẻ lỗi, làm sạch `attachmentId`, giới hạn dung lượng nhập file & request body (`2 MB`), bỏ wildcard CORS, thêm `web/_headers`, tùy chọn tắt tự động cập nhật `ATL` (kèm hỗ trợ SHA-256), sửa crash `Overlay` của bong bóng chat trên Windows/Web, chuyển nút đồng hồ cát động của trò chuyện tạm thời lên TopBar (ẩn trong chat trên điện thoại), bỏ mục trùng lặp trong menu `...` và bỏ nút Cài đặt trùng trên TopBar.
- **GitHub Actions (4 nền tảng):** Cấu hình `.github/workflows/release.yml` build **Web, Android (`--split-per-abi`), Windows (`.zip` + `.msi` qua WiX v5), Linux**.

---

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
