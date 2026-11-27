# Đối chiếu đề và kết quả kiểm chứng

Kiểm thử ngày 27/11/2026 với Flutter 3.50.1, Dart 3.14.0, JDK JetBrains 25 và Android Emulator 37.2 ở 720 × 1280. Các mốc bên dưới trỏ vào [video minh họa](docs/demo/encore-demo.mp4).

| Tiêu chí chấm | Bằng chứng |
| --- | --- |
| Canvas, bố cục và hiệu năng (25%) | 200 vị trí trên một `CustomPainter` của sơ đồ, 3 khu với lối đi, nhãn, 4 trạng thái. Painter giữ tài nguyên hình học và chỉ vẽ ghế giao viewport. Xem 00:00–00:09. |
| Tương tác và tọa độ (25%) | Test kiểm tra nghịch đảo tọa độ, 200 ghế qua 15 transform, điểm gần biên, clamp và tâm pinch. Test Android thao tác hai ngón rồi pan, chạm ngoài mép ghế 1,5 world unit và kiểm tra trúng đúng ghế. Xem 00:09–00:34. |
| Chức năng và trải nghiệm (20%) | Chú thích, bộ lọc theo khu và trạng thái, thông báo rỗng, tìm mã, Reset có chuyển động, Bottom Sheet thu/mở bằng kéo, định vị và xóa mục. Test Android xác nhận lượt bấm làm đổi dữ liệu ở cả hai chiều và Reset giữ bộ lọc, lựa chọn. Xem 00:34–01:08. |
| Kiến trúc và trạng thái (15%) | `data/`, `state/`, `ui/`. Sơ đồ, bộ lọc và danh sách lấy dữ liệu từ cùng controller. Xoay dọc/ngang trên Android giữa lúc đang zoom, lọc và có lựa chọn. Xem 01:08–01:23. |
| Chất lượng mã và độ ổn định (10%) | `flutter analyze` sạch. 24 unit/widget test đạt. Integration test Android đạt cả lượt nhanh và lượt quay. Luồng vé xử lý lỗi lưu, chặn xác nhận trùng và kiểm tra khôi phục. |
| Hồ sơ và quy trình (5%) | Video 111,53 giây. README có hướng dẫn chạy, kiến trúc, dữ liệu, công thức, hit-test, state, hiệu năng, link video và nhật ký AI. Commit có ý nghĩa và tập trung trong một ngày. Quyền mở hai đường dẫn của giảng viên còn cần xác nhận khi công bố. |

## Kiểm tra bản bàn giao

- Bản clone sạch đã lấy dependency rồi build bằng `flutter build apk --release --target-platform android-arm64`. Flutter tái tạo Gradle wrapper từ SDK. APK release arm64 được cài và khởi động trên máy ảo. Bản release cho bài thực hành dùng chữ ký debug để cài thử.
- Bản web đã build bằng `flutter build web`. Bản Android đã được kiểm tra tương tác trực tiếp qua integration test. Chưa kiểm tra điện thoại thật hoặc TalkBack.
- Video H.264, 1600 × 1000 ở 30 fps. Đã giải mã toàn bộ và xem khung tại từng nhóm thao tác, gồm hai vòng chạm, vùng chạm mép, tổng tiền, nút Reset, màn ngang và ví vé.
- Kịch bản Android dùng kho riêng, chạy các cử chỉ thật qua Flutter và khôi phục vé từ lưu trữ thiết bị. Khi quay, vòng chạm chỉ nằm trong lớp kiểm thử. Trình dựng đưa cảnh quay về 30 fps trước khi cắt để màn ngang đứng yên vẫn có hình.

## Phần sinh viên xác nhận

Sinh viên chạy lại bài, kiểm tra hiểu phần chuyển tọa độ, chỉ mục ghế và đồng bộ trạng thái, rồi ghi các kiểm tra và điều chỉnh do mình thực hiện trong README. Giảng viên cần mở được link repository và link video bằng tài khoản có quyền phù hợp.
