# Nhật ký kiểm chứng

Các mục dưới đây đang được cập nhật trong quá trình chạy kiểm tra. Chỉ đánh dấu đạt khi lệnh hoặc thao tác thực tế hoàn tất.

- [x] Dart format
- [x] Flutter analyze — không có issue
- [x] 12 unit tests: hình học, hit-test sau transform, pinch focal, clamp, selection/filter, xoay viewport
- [x] 8 widget tests: chạm, kéo, filter, sheet, focus, reset và xoay màn hình
- [x] Tạo và kiểm tra trực quan ảnh dọc, danh sách mở rộng và ngang bằng engine Flutter
- [ ] Android APK debug
- [ ] Kiểm tra trực quan trên Android
- [ ] Video minh họa thao tác thật

## Môi trường

Flutter SDK chính thức được tải để chạy kiểm tra vì máy chưa có `flutter`/`dart` trong PATH. Android SDK và máy ảo `Small_Phone` đã có sẵn.

- Flutter 3.50.1 stable; Dart 3.14.0; JDK JetBrains 25.
- SDK dùng trong phiên này: `/private/tmp/gk-mobile-flutter`. Thêm `bin` vào PATH để chạy lệnh, hoặc chọn đường dẫn SDK này trong Android Studio. Đây là thư mục tạm; nên cài SDK ở vị trí bền vững cho quá trình sử dụng lâu dài.

## Lỗi và điều chỉnh

- Giữ `ScrollController` của panel trong state và dispose đúng vòng đời thay vì tạo mới mỗi lần build.
- Hủy animation reset/focus khi người dùng bắt đầu thao tác trực tiếp hoặc canvas đổi kích thước; đích animation cũ sử dụng tọa độ viewport cũ.
- Định vị từ danh sách sẽ thu sheet để vị trí đang làm nổi không bị sheet che mất.
- Test màn hình 320 px phát hiện hàng logo tràn 38 px: giới hạn logo bằng `Expanded` và `FittedBox`.
- Preview phát hiện sheet khởi đầu mở dư: khởi tạo theo chiều cao thu gọn 104 px của viewport.
- Khai báo rõ font và màu chip/nhãn canvas để chữ hiển thị nhất quán trong preview và ứng dụng.
- Sửa kỳ vọng kiểm thử: ghế sát mép phải hiện trong viewport sau focus, không bắt buộc nằm đúng tâm khi clamp; so sánh tọa độ số thực bằng dung sai.
- Flutter 3.50 cảnh báo deprecated cho API Material công khai. Giữ API này để tương thích Flutter trước 3.47; bỏ cảnh báo đúng tại import/bridge localization, không tắt cảnh báo toàn dự án.

## Việc sinh viên cần hoàn thiện

- Xác minh trên điện thoại thật và xem lại video trước khi nộp.
- Điền thông tin sinh viên, URL GitHub và URL video công khai theo yêu cầu giảng viên.
- Tiếp tục các commit phản ánh quá trình kiểm tra/điều chỉnh thực tế; không tạo giả thời gian commit.
