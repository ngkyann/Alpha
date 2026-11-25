# Alpha

**Alpha** là ứng dụng chat AI đa nền tảng được xây dựng bằng Flutter. Ứng dụng hỗ trợ Gemini qua Gemini API Key (BYOK), mô hình GGUF chạy trực tiếp trên máy và lưu trữ lịch sử cuộc trò chuyện bằng SQLite.

Phiên bản hiện tại: `0.1.0+1`.

## Tính năng

- Chat với các model Gemini bằng API Key cá nhân.
- Chế độ **Auto** tự chuyển model khi gặp giới hạn hoặc lỗi tạm thời.
- Chế độ **Manual** để chọn model cụ thể.
- Chạy model local `Qwen3-0.6B` từ file GGUF trên desktop.
- Quản lý nhiều cuộc trò chuyện, đổi tên, ghim hoặc lưu trữ.
- Đính kèm và xem trước hình ảnh, PDF và các tệp tài liệu.
- Xuất/hiển thị nội dung Markdown, code highlight và attachment.
- Ba giao diện: Light, Dark và Gray.
- Phím tắt tùy chỉnh cho hội thoại, tìm kiếm, thanh bên và thêm tệp.
- Tìm kiếm model Gemini khả dụng và kiểm tra trạng thái model.
- Cập nhật cấu hình ATL từ kho cấu hình trực tuyến.

## Yêu cầu

- Flutter `>=3.38.6`
- Dart SDK `>=3.10.7 <4.0.0`
- Gemini API Key để sử dụng model Gemini
- Windows, Linux, macOS, Android, iOS hoặc Web

## Cài đặt

```powershell
cd C:\Download\Alpha\app
flutter pub get
```

## Chạy ứng dụng

### Windows

```powershell
flutter run -d windows
```

### Android

```powershell
flutter run -d android
```

### Web

```powershell
flutter run -d chrome
```

Các nền tảng khác có thể chạy bằng:

```powershell
flutter devices
flutter run -d <device_id>
```

## Cấu hình Gemini API Key

1. Mở ứng dụng.
2. Vào **Settings**.
3. Nhập Gemini API Key trong mục **Gemini API Key**.
4. Lưu cấu hình.

API Key được lưu cục bộ trên thiết bị bằng `SharedPreferences`. Không commit API Key hoặc bất kỳ tệp chứa khóa bí mật nào lên Git.

Bạn có thể thay đổi giao diện và phím tắt trong cùng màn hình Settings.

## Chế độ AI

### Auto

Ứng dụng thử các model trong danh sách miễn phí theo thứ tự ưu tiên. Khi model gặp lỗi quota, timeout hoặc lỗi máy chủ tạm thời, hệ thống có cơ chế fallback sang model khác và cooldown model lỗi trong một khoảng thời gian ngắn.

### Manual

Bạn có thể chọn một model Gemini cụ thể. Chế độ này sử dụng model đã chọn thay vì tự động chuyển sang model khác.

### Local AI

Ứng dụng sẽ tự tải file `assets/models/Monitor.gguf` vào thư mục hỗ trợ của ứng dụng và nạp model `Qwen3-0.6B` bằng `llamadart`. Phiên bản local hiện được khởi tạo trên các nền tảng native, không phải Web.

Model local không yêu cầu Gemini API Key.

## Tệp đính kèm

Ứng dụng có thể xử lý:

- Hình ảnh: PNG, JPG, JPEG, WebP, GIF và BMP.
- PDF.
- Văn bản và tài liệu như TXT, Markdown, CSV, JSON, XML, HTML và DOCX/XLSX/XLS tùy thuộc đường dẫn trích xuất của từng nền tảng.
- Tệp đính kèm có thể xem trước, tải xuống hoặc lưu lại bằng hộp thoại hệ thống.

## Phím tắt mặc định

| Chức năng               | Phím tắt   |
| ----------------------- | ---------- |
| Thêm tệp                | `Ctrl + F` |
| Tìm tin nhắn            | `Ctrl + K` |
| Cuộc trò chuyện mới     | `Ctrl + N` |
| Đóng/mở thanh bên       | `Esc`      |
| Hiện danh sách phím tắt | `Ctrl + \` |
| Dừng tạo phản hồi       | `Esc`      |

Phím tắt có thể được tùy chỉnh trong Settings.

## Build ứng dụng

### Android APK

```powershell
flutter build apk --release
```

### Windows

```powershell
flutter build windows --release
```

### Web

```powershell
flutter build web --release
```

Các file build đầu ra nằm trong thư mục `build/` của dự án.

## Kiểm tra mã nguồn

```powershell
flutter analyze
flutter test
```

## Cấu trúc thư mục

```text
lib/
├── core/          # Theme, constants và dependency toàn ứng dụng
├── models/        # Model cuộc trò chuyện, tin nhắn và attachment
├── screens/       # Chat và Settings
├── services/      # Gemini, local AI, SQLite, settings và ATL
└── widgets/       # Composer, message bubble và widget giao diện
assets/
└── models/        # File model GGUF đóng gói cùng ứng dụng
```

## Ghi chú kỹ thuật

- Lịch sử chat và metadata cuộc trò chuyện được lưu bằng SQLite.
- Trên Windows, Linux và macOS, ứng dụng sử dụng `sqflite_common_ffi`.
- Cấu hình người dùng được lưu bằng `SharedPreferences`.
- Model local được nạp vào RAM khi ứng dụng khởi động.
- Ứng dụng không lưu hoặc mã hóa Gemini API Key ở máy chủ của dự án; API Key thuộc cấu hình cục bộ của thiết bị.

## Giấy phép

Dự án được phát hành theo **MIT License**. Xem chi tiết tại [LICENSE](LICENSE).

Bản dịch tiếng Việt nằm ngay dưới phần MIT License gốc trong tệp LICENSE để thuận tiện tham khảo. Chỉ bản tiếng Anh là văn bản pháp lý có hiệu lực.
