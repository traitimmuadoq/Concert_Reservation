# Encore — Sơ đồ concert tương tác

Encore trình bày đêm nhạc hư cấu **Đêm ngoài tần số** qua một sơ đồ Flutter có 200 vị trí, gồm 40 vị trí Standing, 60 ghế VIP và 100 ghế Standard. Toàn bộ mặt bằng dùng một `CustomPainter`. Người dùng có thể tìm mã, chọn chỗ, kiểm tra giá mẫu và lưu vé trong thiết bị.

Giao diện lấy cảm hứng từ bố cục bất đối xứng và nhịp hình học của áp phích hòa nhạc Thụy Sĩ. Khi chọn ghế, sắc xanh chanh nối sơ đồ với cuống vé; dấu chấm, dấu X và dấu kiểm giữ các trạng thái phân biệt được khi nhìn nhanh. Chi tiết về nguồn cảm hứng, tài nguyên hình ảnh và phạm vi phát triển tiếp theo nằm trong [ghi chú thiết kế](docs/DESIGN_NOTES.md).

[Tải video demo 1 phút 52 giây](https://raw.githubusercontent.com/traitimmuadoq/Concert_Reservation/main/docs/demo/encore-demo.mp4) · [Mốc thời gian các thao tác](docs/DEMO_SCRIPT.md) · [Đối chiếu tiêu chí và kết quả kiểm thử](VALIDATION.md)

## Chạy dự án

Bản này được kiểm tra với Flutter 3.50.1 và Dart 3.14.0. Để build Android, cần Android SDK và JDK tương thích Flutter. Mở **thư mục gốc** này trong Android Studio có plugin Flutter/Dart, chọn Flutter SDK rồi chọn thiết bị Android.

Sau khi clone, mở thư mục dự án và chạy:

```sh
flutter doctor
flutter pub get
flutter devices
flutter run -d <ma-thiet-bi-android>
```

Build APK cài trên Android arm64. Lần đầu cần Internet để lấy dependency và các thành phần Gradle/Android SDK.

```sh
flutter build apk --release --target-platform android-arm64
# build/app/outputs/flutter-apk/app-release.apk
```

Có thể dùng `flutter run -d chrome` để xem bản web. Kiểm thử mã và luồng Android:

```sh
dart format --output=none --set-exit-if-changed lib test integration_test tool
flutter analyze
flutter test
flutter test integration_test/concert_flow_test.dart -d emulator-5554
```

Thay `emulator-5554` bằng mã thiết bị từ `flutter devices`. Integration test lưu dữ liệu dưới khóa riêng. Ảnh trực tiếp từ Android gồm [màn chính](docs/screenshots/android-initial.png), [danh sách mở](docs/screenshots/android-portrait.png), [màn hình ngang](docs/screenshots/android-landscape.png) và [vé mẫu](docs/screenshots/android-ticket.png).

## Thao tác

- Chạm vị trí còn trống để chọn/bỏ chọn. Vị trí đã đặt hoặc tạm khóa có thông báo riêng và không thể chọn.
- Kéo một ngón để pan; dùng hai ngón để pinch. Nút `+`/`−` và con lăn chuột cũng thu phóng quanh tâm/điểm trỏ.
- Nút tâm ngắm đưa góc nhìn về mặc định bằng animation 360 ms, giữ nguyên bộ lọc và lựa chọn.
- Chạm **Chú thích** để mở/thu bảng ký hiệu. Standing là khu đứng với các vị trí đánh số, không phải ghế vật lý.
- Chip khu vực lọc nhanh; **Bộ lọc** mở thêm lựa chọn trạng thái. Nhiều điều kiện cùng nhóm kết hợp OR; hai nhóm khu vực và trạng thái kết hợp AND.
- Vị trí không khớp bộ lọc được làm mờ, không nhận chọn trên canvas. Nếu vị trí đó đã được chọn, nó vẫn nằm trong danh sách, có ghi “Ngoài bộ lọc hiện tại”. Xóa từng điều kiện hoặc **Xóa lọc** để hiển thị lại.
- Dùng nút kính lúp để tìm theo mã, ví dụ `VP-A03` hoặc `A03`. Kết quả hiển thị trạng thái và có thể định vị ghế ngay cả khi đang lọc khu khác.
- Kéo phần danh sách phía dưới lên, hoặc chạm phần tóm tắt, để xem tất cả vị trí đã chọn. Danh sách cuộn được. Chạm một mục để thu sheet và phóng tới vị trí; nút `×` bỏ chọn ngay trên canvas.
- Khi màn hình ngang đủ rộng, danh sách chuyển thành panel bên phải. Selection, filter, mức zoom tương đối và tâm nhìn được giữ lại. Sheet tối đa 61% vùng nội dung và ghim phần tóm tắt khi cuộn.
- Sau khi chọn vị trí, bấm **Kiểm tra vé mẫu** để xem lại danh sách và tổng giá. **Xác nhận vé mẫu** lưu vé vào **Vé của tôi** và chuyển các vị trí đó sang đã đặt trên thiết bị.

## Kiến trúc

```text
lib/
  data/
    seat.dart                Seat, SeatZone, SeatStatus, định dạng VND
    mock_venue.dart          Hình học venue và bộ sinh mock cố định
    booking_store.dart       Snapshot bản nháp và vé mẫu trên thiết bị
  state/
    map_controller.dart      Selection, filter, transform, spatial index, sheet extent
  ui/
    concert_screen.dart      Bố cục dọc/ngang, sở hữu controller và animation
    map_canvas.dart          GestureDetector, pinch/pan/tap, điều khiển góc nhìn
    venue_painter.dart       Toàn bộ sân khấu, phân khu, lối đi và vị trí
    filter_bar.dart          Lọc nhanh, hộp lọc và tìm mã vị trí
    legend.dart              Chú thích thu gọn/mở rộng
    seat_bottom_sheet.dart   Tóm tắt, tổng tiền, danh sách, định vị, bỏ chọn
    app_theme.dart           Màu và chữ
    event_poster.dart        Áp phích đêm nhạc
    booking_views.dart       Kiểm tra lựa chọn và ví vé mẫu
  main.dart                  Khởi động, MaterialApp và locale tiếng Việt
test/
  map_controller_test.dart  Hình học, hit-test, selection/filter, transform, rotation
  concert_screen_test.dart  Tương tác thực qua widget và bố cục dọc/ngang
  booking_store_test.dart   Ghi lỗi, chặn xác nhận trùng và khôi phục vé
integration_test/
  concert_flow_test.dart    Luồng Android thật, pinch hai ngón và xoay native
  demo_touches.dart         Dấu chạm chỉ xuất hiện khi quay
tool/
  capture_previews.dart     Tạo ảnh kiểm tra bằng Flutter
  record_android_demo.py   Quay màn hình Android và lưu mốc thao tác
  edit_android_demo.py     Dựng MP4 theo mốc
```

### Dữ liệu

`Seat` có id duy nhất, zone, row, col, rectangle trong world coordinates, giá từ zone và trạng thái gốc bất biến (`available`, `booked`, `locked`). Dữ liệu sinh xác định, không random theo lần khởi động, thuận tiện tái hiện lỗi. Lối đi trung tâm và khoảng cách giữa ba khu là khoảng trống hình học thật.

Giá: Standing 650.000 ₫, VIP 1.500.000 ₫, Standard 900.000 ₫. `selected` nằm trong `Set<String>` ở controller. `statusOf` kết hợp trạng thái gốc với các vé đã lưu. Vì thế bỏ chọn trả ghế về trạng thái hiện hành và việc xác nhận vé không sửa dữ liệu nguồn.

### Tọa độ và zoom

```text
screen = world × scale + offset
world  = (screen − offset) / scale
minScale = min((viewportWidth − 32) / worldWidth,
               (viewportHeight − 32) / worldHeight)
maxScale = minScale × 6
```

Khi bắt đầu pinch, lưu `worldAnchor = screenToWorld(localFocalPoint)` và `startScale`. Mỗi frame:

```text
newScale  = clamp(startScale × gestureScale, minScale, maxScale)
newOffset = currentLocalFocalPoint − worldAnchor × newScale
```

Điểm world dưới tâm hai ngón được giữ nguyên, trừ khi cần clamp để bảo đảm giới hạn biên. Một ngón di chuyển tâm nhưng không thay đổi `gestureScale`, nên dùng cùng phép tính cho pan.

Với mỗi trục, khi sơ đồ lớn hơn vùng nhìn, offset nằm trong `[viewportExtent − 16 − scaledWorldExtent, 16]`. Khi sơ đồ nhỏ hơn vùng nhìn, trục đó được căn giữa. Vì thế sơ đồ không thể bị kéo hoàn toàn ra ngoài.

Khi kích thước canvas thay đổi, controller ghi nhớ tâm world và tỷ số `scale / minScale`, tính lại scale nền rồi căn lại tâm, cuối cùng clamp. Tại biên, tâm có thể dịch nhẹ để tuân thủ giới hạn. Resize giữa animation hủy đích cũ để tránh nhảy sai tọa độ.

### Hit-testing

Đổi tọa độ chạm cục bộ của canvas sang world, tra spatial grid ô 64 × 64 world units. Mỗi vị trí được đưa vào mọi ô mà rectangle mở rộng chạm đến. Ưu tiên rectangle thật, sau đó rectangle nới 3 world units; nếu có nhiều ứng viên thì lấy tâm gần nhất. Dung sai không lấn sang các vị trí bên cạnh vì khoảng cách giữa ghế lớn hơn hai lần dung sai.

Kiểm thử quét tâm và gần biên của **toàn bộ 200 vị trí qua 15 phép biến đổi** với seed cố định, thay vì chỉ thử ở góc nhìn mặc định.

### Quản lý trạng thái

`EncoreApp` khôi phục dữ liệu, sở hữu `MapController` và truyền cùng controller cho `ConcertScreen`. `MediaQuery` thay đổi khi xoay chỉ đổi bố cục, không tái tạo controller. Controller giữ selection, filter, transform, focus và độ mở sheet. Canvas và danh sách cùng đọc/ghi controller; không có bản sao selection cục bộ.

`viewChanges` chỉ thông báo thay đổi góc nhìn cho painter và nhãn zoom. `notifyListeners()` chính dùng cho selection/filter, nên pan/zoom không dựng lại danh sách. Reset chỉ đổi transform; focus danh sách vẫn hoạt động với mục ngoài bộ lọc và không xóa bộ lọc.

Trạng thái góc nhìn và bộ lọc được giữ khi xoay trong cùng phiên. Bản nháp và lịch sử vé mẫu được lưu thành một snapshot có phiên bản bằng `SharedPreferencesAsync`. Các lần ghi được xếp hàng theo thứ tự. Khi xác nhận, vị trí chỉ chuyển sang đã đặt sau khi snapshot ghi thành công; lỗi ghi cho phép thử lại với lựa chọn cũ. Bộ lọc và góc nhìn về mặc định khi mở lại ứng dụng.

### Hiệu năng

- Một `CustomPaint` và một `GestureDetector` cho venue; không có widget riêng cho từng vị trí.
- `Paint`, `Path` tick/X, `RRect`, `TextPainter` được tạo và layout trước, tái sử dụng trong `paint()`.
- Loại bỏ các ghế nằm ngoài viewport trước khi vẽ.
- Ẩn số vị trí khi scale < 0,62 để giảm chữ nhỏ và chi phí vẽ (LOD).
- Painter nghe state trực tiếp; `shouldRepaint` chỉ yêu cầu vẽ khi thay controller. `RepaintBoundary` cô lập vùng canvas.
- `SliverList` chỉ dựng các dòng danh sách cần thiết. Hủy controller animation, scroll và tài nguyên text đúng vòng đời.

## Kiểm chứng và hồ sơ nộp

Video quay trên Android Emulator bằng kịch bản kiểm thử, có chỉ điểm chạm duy nhất trong chế độ quay, chú thích tiếng Việt và khung riêng cho màn ngang. [Cách quay lại và các mốc thao tác](docs/DEMO_SCRIPT.md).

Lịch sử Git phản ánh các mốc làm việc thực tế. Các commit hiện tập trung trong ngày 27/11/2026. Đây là giới hạn của bằng chứng tiến độ khi đối chiếu yêu cầu phân bổ commit trong thời gian làm bài.

## Nhật ký sử dụng AI Agent

| Ngày | Agent | Nhiệm vụ và phần mã hỗ trợ | Cách kiểm tra / giới hạn |
| --- | --- | --- | --- |
| 27/11/2026 | OpenAI Codex | Đọc `DESIGN_SHORT.md` và đề PDF; tạo Flutter project, `lib/data`, `lib/state`, `lib/ui`, cấu hình Android/Web, test và tài liệu | Phân tích tĩnh, unit/widget test, build và kiểm tra trực quan; xem `VALIDATION.md` để biết kết quả đã thực hiện |
| 27/11/2026 | OpenAI Codex | Chạy integration test trên máy ảo Android; sửa offset danh sách khi focus; bổ sung kịch bản quay video | Chạy lại unit/widget test và toàn luồng Android; lỗi định vị nút ngoài viewport được sửa trong kịch bản kiểm thử |
| 27/11/2026 | OpenAI Codex và ImageGen | Thiết kế lại áp phích, mặt bằng và cuống vé. Tạo ảnh sân khấu minh họa, bổ sung tìm theo mã, lưu vé nội bộ và dựng lại demo | Test khôi phục vé sau khi dựng lại app trên Android, kiểm tra lỗi ghi và chọn trùng, xem ảnh máy ảo và video sau dựng |
| 27/11/2026 | OpenAI Codex | Đối chiếu đề, mở rộng integration test, thêm lớp chỉ điểm chạm khi quay, dựng video và kiểm tra APK từ bản clone sạch | Chạy trên Android, xem các đoạn video tại mốc tiêu chí. Build release với quy trình Flutter chuẩn sau khi phát hiện lỗi đăng ký plugin kiểm thử khi bỏ qua bước xử lý package |

Các mục trên ghi công việc và kiểm chứng do agent thực hiện. Sinh viên bổ sung phần tự chạy, tự kiểm tra và các điều chỉnh do mình thực hiện dựa trên kết quả thực tế.
