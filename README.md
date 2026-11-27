# Encore — Sơ đồ concert tương tác

Ứng dụng Flutter cho đề tài 1: 200 vị trí trên **một `CustomPainter`**, gồm 40 vị trí Standing, 60 ghế VIP và 100 ghế Standard. Sự kiện, giá vé và trạng thái đều là dữ liệu mô phỏng; không gọi API, không có cơ sở dữ liệu, đặt vé hoặc thanh toán thật.

## Chạy dự án

Cần Flutter stable với Dart >= 3.4, Android SDK và JDK tương thích Flutter. Mở **thư mục gốc** này trong Android Studio có plugin Flutter/Dart, chọn Flutter SDK rồi chọn thiết bị Android.

Trên máy hiện tại, SDK dùng để kiểm thử nằm tại `/private/tmp/gk-mobile-flutter`. Có thể chạy `export PATH="/private/tmp/gk-mobile-flutter/bin:$PATH"` trước các lệnh dưới đây. Nên chuyển sang bản cài Flutter cố định cho quá trình sử dụng lâu dài.

```sh
flutter pub get
flutter run
```

Xem nhanh trên Chrome hoặc build APK:

```sh
flutter run -d chrome
flutter build apk --debug
# build/app/outputs/flutter-apk/app-debug.apk
```

Kiểm tra mã và hành vi:

```sh
dart format --output=none --set-exit-if-changed lib test integration_test tool
flutter analyze
flutter test
```

Không cần thư viện state bên ngoài: `ChangeNotifier` tích hợp Flutter là nguồn state duy nhất.

Kiểm thử trên thiết bị/máy ảo Android đã kết nối:

```sh
flutter test integration_test/concert_flow_test.dart -d emulator-5554
# Thêm --dart-define=DEMO_RECORDING=true để chạy chậm, thuận tiện quay video.
```

Ảnh kiểm tra giao diện bằng engine Flutter: [dọc](docs/screenshots/portrait.png), [danh sách mở rộng](docs/screenshots/selection.png), [ngang](docs/screenshots/landscape.png). Có thể tạo lại bằng `flutter test tool/capture_previews.dart` với biến `FLUTTER_ROOT` trỏ đến SDK.

## Thao tác

- Chạm vị trí còn trống để chọn/bỏ chọn. Vị trí đã đặt hoặc tạm khóa có thông báo riêng và không thể chọn.
- Kéo một ngón để pan; dùng hai ngón để pinch. Nút `+`/`−` và con lăn chuột cũng thu phóng quanh tâm/điểm trỏ.
- Nút tâm ngắm đưa góc nhìn về mặc định bằng animation 360 ms, giữ nguyên bộ lọc và lựa chọn.
- Chạm **Chú thích** để mở/thu bảng ký hiệu. Standing là khu đứng với các vị trí đánh số, không phải ghế vật lý.
- Chip khu vực lọc nhanh; **Bộ lọc** mở thêm lựa chọn trạng thái. Nhiều điều kiện cùng nhóm kết hợp OR; hai nhóm khu vực và trạng thái kết hợp AND.
- Vị trí không khớp bộ lọc được làm mờ, không nhận chọn trên canvas. Nếu vị trí đó đã được chọn, nó vẫn nằm trong danh sách, có ghi “Ngoài bộ lọc hiện tại”. Xóa từng điều kiện hoặc **Xóa lọc** để hiển thị lại.
- Kéo phần danh sách phía dưới lên, hoặc chạm phần tóm tắt, để xem tất cả vị trí đã chọn. Danh sách cuộn được. Chạm một mục để thu sheet và phóng tới vị trí; nút `×` bỏ chọn ngay trên canvas.
- Khi màn hình ngang đủ rộng, danh sách chuyển thành panel bên phải. Selection, filter, mức zoom tương đối và tâm nhìn được giữ lại. Sheet tối đa 64% vùng nội dung, không phủ kín sơ đồ.

## Kiến trúc

```text
lib/
  data/
    seat.dart                Seat, SeatZone, SeatStatus, định dạng VND
    mock_venue.dart          Hình học venue và bộ sinh mock cố định
  state/
    map_controller.dart      Selection, filter, transform, spatial index, sheet extent
  ui/
    concert_screen.dart      Bố cục dọc/ngang, sở hữu controller và animation
    map_canvas.dart          GestureDetector, pinch/pan/tap, điều khiển góc nhìn
    venue_painter.dart       Toàn bộ sân khấu, phân khu, lối đi và vị trí
    filter_bar.dart          Lọc nhanh và hộp lọc đầy đủ
    legend.dart              Chú thích thu gọn/mở rộng
    seat_bottom_sheet.dart   Tóm tắt, tổng tiền, danh sách, định vị, bỏ chọn
    app_theme.dart           Màu và theme
  main.dart                  Khởi động, MaterialApp và locale tiếng Việt
test/
  map_controller_test.dart  Hình học, hit-test, selection/filter, transform, rotation
  concert_screen_test.dart  Tương tác thực qua widget và bố cục dọc/ngang
integration_test/
  concert_flow_test.dart    Luồng Android thật, pinch hai ngón và xoay native
tool/
  capture_previews.dart     Tạo ảnh kiểm tra với font thật của SDK
```

### Dữ liệu

`Seat` có id duy nhất, zone, row, col, rectangle trong world coordinates, giá từ zone và trạng thái gốc bất biến (`available`, `booked`, `locked`). Dữ liệu sinh xác định, không random theo lần khởi động, thuận tiện tái hiện lỗi. Lối đi trung tâm và khoảng cách giữa ba khu là khoảng trống hình học thật.

Giá: Standing 650.000 ₫, VIP 1.500.000 ₫, Standard 900.000 ₫. `selected` chỉ nằm trong `Set<String>` ở controller, không ghi đè `Seat.status`. Vì thế bỏ chọn luôn trả lại đúng trạng thái gốc; tập hợp ngăn mục trùng và tổng tiền được tính từ cùng dữ liệu.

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

`ConcertScreen` sở hữu `MapController` bên ngoài các widget canvas/sheet. `MediaQuery` thay đổi khi xoay chỉ đổi bố cục, không tái tạo controller. Controller giữ selection, filter, transform, focus và độ mở sheet. Canvas và danh sách cùng đọc/ghi controller; không có bản sao selection cục bộ.

`viewChanges` chỉ thông báo thay đổi góc nhìn cho painter và nhãn zoom. `notifyListeners()` chính dùng cho selection/filter, nên pan/zoom không dựng lại danh sách. Reset chỉ đổi transform; focus danh sách vẫn hoạt động với mục ngoài bộ lọc và không xóa bộ lọc.

Trạng thái được giữ khi xoay màn hình trong cùng phiên chạy. Khởi động lại tiến trình sẽ trở về mock ban đầu; bản thiết kế không yêu cầu lưu vĩnh viễn.

### Hiệu năng

- Một `CustomPaint` và một `GestureDetector` cho venue; không có widget riêng cho từng vị trí.
- `Paint`, `Path` tick/X, `RRect`, `TextPainter` được tạo và layout trước, tái sử dụng trong `paint()`.
- Loại bỏ các ghế nằm ngoài viewport trước khi vẽ.
- Ẩn số vị trí khi scale < 0,65 để giảm chữ nhỏ và chi phí vẽ (LOD).
- Painter nghe state trực tiếp; `shouldRepaint` chỉ yêu cầu vẽ khi thay controller. `RepaintBoundary` cô lập vùng canvas.
- `SliverList` chỉ dựng các dòng danh sách cần thiết. Hủy controller animation, scroll và tài nguyên text đúng vòng đời.

## Kiểm chứng và hồ sơ nộp

Kết quả kiểm tra thực tế được ghi trong [VALIDATION.md](VALIDATION.md). Kịch bản video có trong [docs/DEMO_SCRIPT.md](docs/DEMO_SCRIPT.md).

[Video demo Android](docs/demo/encore-demo.mp4) được quay trực tiếp trên máy ảo bằng kịch bản integration test: pinch hai ngón, pan, chọn/bỏ chọn, trạng thái không khả dụng, lọc, sheet, focus, xóa mục, Reset View và xoay dọc/ngang. Có thể quay lại bằng `python3 tool/record_android_demo.py` khi Flutter đã có trong PATH và máy ảo `emulator-5554` đang chạy. Ảnh native: [mở ứng dụng](docs/screenshots/android-initial.png), [dọc với danh sách](docs/screenshots/android-portrait.png), [ngang với bộ lọc](docs/screenshots/android-landscape.png).

Repository đang được triển khai theo các mốc commit có ý nghĩa trong `DESIGN_SHORT.md`. Các commit của phiên hỗ trợ diễn ra trong cùng ngày; không thay đổi thời gian commit hay mô phỏng lịch sử nhiều ngày. Yêu cầu lịch sử phân bổ trong một tuần cần được sinh viên đáp ứng qua quá trình kiểm tra, điều chỉnh và hoàn thiện thực tế.

## Nhật ký sử dụng AI Agent

| Ngày | Agent | Nhiệm vụ và phần mã hỗ trợ | Cách kiểm tra / giới hạn |
| --- | --- | --- | --- |
| 27/11/2026 | OpenAI Codex | Đọc `DESIGN_SHORT.md` và đề PDF; tạo Flutter project, `lib/data`, `lib/state`, `lib/ui`, cấu hình Android/Web, test và tài liệu | Phân tích tĩnh, unit/widget test, build và kiểm tra trực quan; xem `VALIDATION.md` để biết kết quả đã thực hiện |
| 27/11/2026 | OpenAI Codex | Chạy integration test trên máy ảo Android; sửa offset danh sách khi focus; bổ sung kịch bản quay video | Chạy lại unit/widget test và toàn luồng Android; không coi lỗi tìm nút ngoài viewport của kịch bản là lỗi ứng dụng |

AI đã hỗ trợ sinh mã trong các thư mục trên. Sinh viên cần đọc, chạy và hiểu mã trước khi nộp; xác nhận thêm trên thiết bị thật. Không ghi nhận việc sinh viên đã kiểm tra, điều chỉnh hoặc quay video khi chưa có bằng chứng. Các lỗi phát hiện và sửa trong phiên triển khai được ghi ở `VALIDATION.md`.
