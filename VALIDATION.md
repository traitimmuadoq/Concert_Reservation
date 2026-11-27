# Nhật ký kiểm chứng

Các mục dưới đây đang được cập nhật trong quá trình chạy kiểm tra. Chỉ đánh dấu đạt khi lệnh hoặc thao tác thực tế hoàn tất.

- [x] Dart format
- [x] Flutter analyze — không có issue
- [x] 12 unit tests: hình học, hit-test sau transform, pinch focal, clamp, selection/filter, xoay viewport
- [x] 8 widget tests: chạm, kéo, filter, sheet, focus, reset và xoay màn hình
- [x] Tạo và kiểm tra trực quan ảnh dọc, danh sách mở rộng và ngang bằng engine Flutter
- [x] Android APK debug arm64 — build thành công, cài và mở được trên máy ảo
- [x] Kiểm tra trực quan màn hình ban đầu trên Android 37.2, 720 × 1280
- [x] Integration test toàn luồng trên Android — 1 test đạt, gồm pinch hai ngón và xoay native qua lại
- [x] Video minh họa thao tác thật — 106,68 giây, H.264, 720 × 1280; luồng quay đạt toàn bộ integration test

## Tệp bàn giao

- APK debug Android arm64: `build/app/outputs/flutter-apk/app-debug.apk` (khởi động `lib/main.dart`, không tự chạy test).
- Video: [encore-demo.mp4](docs/demo/encore-demo.mp4), khoảng 2,46 MB; đã kiểm tra metadata và khung hình cuối. Chế độ ngang hiển thị trọn trong khung video dọc với khoảng đen phía trên và dưới.
- Ảnh native: `docs/screenshots/android-initial.png`, `android-portrait.png`, `android-landscape.png`.
- 20 unit/widget test đạt; 1 integration test Android đạt cả chế độ chạy nhanh và chế độ quay demo; công cụ preview đạt.
- `flutter analyze`: không có issue. `dart format --output=none --set-exit-if-changed lib test integration_test tool`: không có thay đổi.

Build đầu cần tải SDK/dependency; các lần build từ cache sau đó hoàn tất trong khoảng 6–9 giây trên môi trường này. APK build được, cài được và mở được trên máy ảo. Chưa kiểm thử trên điện thoại thật hoặc build iOS.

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
- Integration test trên Android phát hiện: chọn một mục sau khi cuộn danh sách rồi thu sheet giữ offset cũ, làm ẩn phần tóm tắt. Đưa scroll về đầu trước khi thu sheet và thêm kiểm tra hồi quy trong widget test.
- Điều chỉnh kịch bản integration: cuộn thanh lọc tới nút “Xóa lọc” được dựng lazy trên màn hình hẹp; chờ hết Snackbar trước khi bấm vùng nó che; chờ sự kiện xoay native. Luồng chạy nhanh sau điều chỉnh đạt toàn bộ.

## Việc sinh viên cần hoàn thiện

- Xác minh trên điện thoại thật và xem lại video trước khi nộp.
- Điền thông tin sinh viên, URL GitHub và URL video công khai theo yêu cầu giảng viên.
- Tiếp tục các commit phản ánh quá trình kiểm tra/điều chỉnh thực tế; không tạo giả thời gian commit.
