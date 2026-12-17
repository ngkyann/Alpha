# Chính Sách Bảo Mật / Security Policy — Alpha

## Hướng dẫn bảo mật cho người dùng BYOK

1. **Bảo vệ API Key:** Không chụp ảnh màn hình lộ toàn bộ key và không commit tệp cấu hình chứa key lên kho mã nguồn công khai.
2. **Kiểm tra Key 0-token:** Cơ chế lọc model của Alpha chỉ sử dụng endpoint danh sách metadata (`GET /models`), không tự động gửi prompt tiêu tốn tiền hay token.
3. **Bảo mật Local OpenAI API Gateway:**
   - Mặc định server chỉ lắng nghe ở `127.0.0.1` (chỉ các ứng dụng trên chính máy bạn mới gọi được).
   - Mọi request tới `/v1/*` bắt buộc phải có header `Authorization: Bearer <token>`.
   - Chỉ bật tùy chọn `0.0.0.0` (LAN) khi dùng trên mạng riêng tư đáng tin cậy và nên nhấn **Regenerate Token** sau khi thử nghiệm xong.
4. **Báo cáo lỗ hổng:** Mở issue bảo mật hoặc liên hệ trực tiếp maintainer của repository trước khi công bố rộng rãi.
