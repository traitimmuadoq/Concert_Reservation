# Encore — Sơ đồ concert tương tác & Xem góc nhìn 3D

Encore trình bày đêm nhạc hư cấu **Đêm ngoài tần số** qua một ứng dụng Flutter vẽ toàn bộ 200 vị trí (40 vị trí Standing, 60 ghế VIP và 100 ghế Standard) trên **một `CustomPainter` duy nhất**, kết hợp **góc nhìn 3D tương tác trực tiếp từ từng vị trí ngồi**, **bản đồ tầm nhìn**, **gợi ý nhóm ghế liền kề**, và **luồng in vé mẫu kèm mã QR**.

Giao diện lấy cảm hứng từ bố cục bất đối xứng và nhịp hình học của áp phích hòa nhạc Thụy Sĩ. Khi chuyển sang chế độ 3D, không gian tự "tắt đèn" từ giấy ngà sang nền sân khấu tối với điểm nhấn xanh chanh `#D9FA47`, cho phép người đặt vé hình dung trực quan sân khấu, màn LED chuyển động, giàn đèn và khán giả xung quanh trước khi xác nhận. Chi tiết thiết kế nằm trong [ghi chú thiết kế](docs/DESIGN_NOTES.md) và [nhật ký QA thực tế](docs/QA_LOG.md).

[Xem video demo 4 phút 51 giây trên Google Drive (có thuyết minh tiếng Việt)](https://drive.google.com/file/d/17rL-pdid3lngod_d47bOMsUFpAmpaXH-/view?usp=sharing) · [Bản dự phòng MP4](https://raw.githubusercontent.com/traitimmuadoq/Concert_Reservation/main/docs/demo/encore-demo.mp4) · [Mốc thời gian](docs/DEMO_SCRIPT.md) · [Đối chiếu tiêu chí & kết quả kiểm thử](VALIDATION.md) · [Nhật ký QA](docs/QA_LOG.md)

## Chạy dự án

Dự án được kiểm tra với **Flutter 3.50.1** và **Dart 3.14.0**. Mở **thư mục gốc** trong Android Studio có plugin Flutter/Dart, chọn thiết bị Android (hoặc AVD `Small_Phone`) rồi bấm Run.

```sh
flutter doctor
flutter pub get
flutter devices
flutter run -d <ma-thiet-bi-android>
```

Build APK release cho Android arm64:

```sh
flutter build apk --release --target-platform android-arm64
# build/app/outputs/flutter-apk/app-release.apk
```

Chạy đầy đủ kiểm thử (format, phân tích tĩnh, 38 unit/widget test, E2E Android và đo hiệu năng `--profile`):

```sh
dart format --output=none --set-exit-if-changed lib test integration_test tool
flutter analyze
flutter test
flutter test integration_test/concert_flow_test.dart -d emulator-5554
flutter test integration_test/immersive_e2e_test.dart -d emulator-5554
flutter drive --profile --driver=test_driver/motion_test.dart --target=integration_test/motion_test.dart -d emulator-5554
```

Ảnh chụp trực tiếp từ máy ảo Android: [màn chính & chú thích](docs/screenshots/android-initial.png), [bản đồ tầm nhìn](docs/screenshots/android-heatmap.png), [gợi ý ghế liền kề](docs/screenshots/android-smart-finder.png), [góc nhìn 3D từ ghế](docs/screenshots/android-3d-pov.png), [cao trào Encore 3D](docs/screenshots/android-3d-encore.png), [toàn cảnh 3D](docs/screenshots/android-3d-orbit.png), [bay tham quan 3D](docs/screenshots/android-3d-tour.png), [so sánh 2 ghế 3D](docs/screenshots/android-3d-compare.png), [danh sách mở](docs/screenshots/android-portrait.png), [màn hình ngang](docs/screenshots/android-landscape.png) và [vé mẫu QR](docs/screenshots/android-ticket.png).

## Tính năng & Thao tác

### Sơ đồ 2D tương tác (200 vị trí trên một Canvas)
- **Chọn/bỏ chọn mượt:** Chạm vị trí còn trống có rung haptic nhẹ và hiệu ứng "nảy" + vòng sóng trên Canvas. Chạm vị trí đã đặt, tạm khóa hoặc ngoài bộ lọc sẽ rung phản hồi và lắc nhẹ đúng vị trí đó kèm thông báo.
- **Pan, Pinch & Double-tap:** Kéo một ngón để di chuyển có giới hạn biên; chụm hai ngón để thu phóng quanh tâm ngón tay; chạm đúp vùng trống để phóng nhanh `2.8×` / thu về `1.0×`; hỗ trợ `+`/`−` và con lăn chuột.
- **Minimap & Reset View:** Khi zoom từ `2.1×` trở lên, bản đồ thu nhỏ tự xuất hiện ở góc dưới-phải, hiển thị khung nhìn và chấm xanh các vị trí đang chọn (chạm/kéo để nhảy nhanh). Nút tâm ngắm đưa góc nhìn về mặc định bằng animation 360 ms mà vẫn giữ nguyên bộ lọc và lựa chọn.
- **Bản đồ tầm nhìn (Heatmap) & Chú thích đầy đủ:** Nút **Tầm nhìn** tô màu mức độ đẹp của góc nhìn (`90+` vàng, `75–89` cân bằng, `<75` góc rộng). Bảng **Chú thích** giải thích cả 4 trạng thái (màu + ký hiệu) lẫn 3 khu vực kèm số chỗ trống thực tế (`Standing · đứng`, `VIP`, `Standard`).
- **Bộ lọc, Tìm mã & Gợi ý chỗ ngồi thông minh (`✨`):** Lọc đa điều kiện (OR trong nhóm, AND giữa Khu vực và Trạng thái), tìm theo mã (`VP-A03`, `A03`) kèm điểm tầm nhìn và nút xem 3D nhanh. Nút **`✨`** tự động tìm cụm **1–6 ghế liền kề cùng hàng không cắt qua lối đi** theo ưu tiên *Tầm nhìn đẹp nhất / Đáng tiền nhất / Gần sân khấu nhất*.

### Trải nghiệm 3D từ chỗ ngồi & Nghi thức đặt vé
- **Khám phá 3D tức thì & Xem từ vị trí ngồi (`Khám phá 3D` / `3D · <mã ghế>`):** Mở trực tiếp sân vận động 3D ngay từ màn hình chính. Camera phối cảnh 3D đặt đúng tọa độ `(x, cao độ mắt, z)` của từng ghế — đứng sàn Standing nhìn ngược lên **sàn catwalk** & ca sĩ chính, VIP trên khán đài bậc thang có lan can kính, hay Standard nhìn bao quát toàn sân vận động. Dựng đầy đủ vách khán đài kèm đèn tường & biển `EXIT`, giàn truss đan chéo, cụm loa line-array treo cong, **màn LED trung tâm chạy sóng âm + cột phổ đỉnh**, **2 màn IMAG phát hình cận cảnh có chấm `● LIVE`**, ban nhạc (trống, ca sĩ, guitar), **ghế 3D khối nổi có tay vịn** và **khán giả viền sáng rim-light**.
- **Chạm trực tiếp vào ghế trong 3D (Raycast Tap-to-Dive):** Trong cả *Toàn cảnh 3D*, *Bay tham quan* lẫn *Từ chỗ ngồi*, chạm thẳng vào bất kỳ ghế nào trên sân vận động 3D để khóa mục tiêu (target reticle) và bay vòng cung hạ thẳng xuống đúng vị trí đó.
- **Bay tham quan 3D (`Bay tham quan`), Toàn cảnh 360°, Radar góc nhìn & Đi bộ 4 hướng:** Chế độ drone bay mượt theo quỹ đạo vòng quanh sân vận động (chạm màn hình bất kỳ lúc nào để chuyển sang tự xoay); radar góc nhìn góc trên-phải hiển thị hình nón FOV xoay theo đầu theo thời gian thực; bấm chip khu vực (`Standing` / `VIP` / `Standard`) để nhảy tầng 1 chạm và dùng 4 phím `<` `>` `▲` `▼` đi ngang hàng hoặc tiến/lùi tầng ghế.
- **So sánh 2 ghế xoay đồng bộ (`So sánh 2 ghế`):** Chia đôi màn hình so sánh trực tiếp 2 ghế đã chọn kèm huy hiệu **`ĐẸP HƠN`**, kéo ngón tay để xoay đồng bộ cả 2 camera cùng lúc.
- **3 Khoảnh khắc ánh sáng:** *Mở màn* (sáng rõ kiến trúc), *Đang diễn* (8 đèn quét volumetric hai lớp, sương khói sân khấu), *Cao trào* (**4 đài pháo sáng trước sân khấu**, hoa giấy 3D lơ lửng và biển lightstick vẫy trong khán giả).
- **Bottom Sheet đồng bộ 2 chiều, Giữ chỗ 5 phút & Hoàn tác inline:** Header ghim kèm đồng hồ đếm ngược giữ chỗ `05:00` (lưu theo mốc thời gian). Bấm mục để thu sheet và định vị kèm vòng sóng kép; bấm `×` hoặc **Bỏ chọn hết** hiện dải **Hoàn tác** ngay bên trong sheet (không bao giờ che thanh công cụ hay tiêu đề). Xoay ngang tự chuyển sang panel bên phải, giữ nguyên mọi trạng thái.
- **In vé mẫu & Ví vé QR:** Xác nhận vé mẫu kích hoạt hiệu ứng **trượt in từ khe máy kèm vệt ánh kim xanh chanh**, hiển thị **mã QR vẽ bằng Canvas**, đếm ngược đến giờ diễn, hỗ trợ nghiêng thẻ 3D nhẹ khi vuốt ngang (không làm giãn chữ khi cuộn dọc), xem lại 3D và **Hủy vé** để trả chỗ về trạng thái trống.

## Kiến trúc

```text
lib/
  data/
    seat.dart                Seat, SeatZone, SeatStatus, định dạng VND
    mock_venue.dart          Hình học venue 200 vị trí và bộ sinh mock cố định
    sightline.dart           Hình học 3D thực, bộ chấm điểm tầm nhìn & gợi ý nhóm ghế liền kề
    booking_store.dart       Snapshot bản nháp, mốc giữ chỗ 5 phút và vé mẫu cục bộ
  state/
    map_controller.dart      Selection, filter, transform, spatial index, heatmap, hold timer, cancel
  render3d/
    camera3d.dart            Camera phối cảnh 3D, cắt mặt phẳng gần (Sutherland–Hodgman), orbit & lerp
    arena_painter3d.dart     Bộ dựng sân khấu, màn LED, giàn đèn, 200 ghế & khán giả theo độ sâu
    seat_view_3d_screen.dart Màn hình 3D tương tác (Seat POV, Orbit 360°, So sánh 2 ghế, 3 bầu không khí)
  ui/
    concert_screen.dart      Bố cục dọc/ngang, sở hữu controller và animation
    map_canvas.dart          GestureDetector, pan/pinch/double-tap, pulse, minimap & nút 3D nhanh
    venue_painter.dart       Toàn bộ sân khấu, FOH, phân khu, lối đi, heatmap và 200 vị trí
    filter_bar.dart          Lọc nhanh, hộp lọc, tìm mã và modal gợi ý nhóm ghế liền kề
    legend.dart              Chú thích trạng thái, khu vực + số chỗ trống và thang màu tầm nhìn
    seat_bottom_sheet.dart   Header ghim, đếm ngược giữ chỗ, Hoàn tác inline, điểm tầm nhìn, nút 3D
    qr_canvas.dart           CustomPainter vẽ mã QR mẫu sắc nét không phụ thuộc gói ngoài
    app_theme.dart           Màu, typography và EncoreScrollBehavior chống giãn chữ overscroll
    event_poster.dart        Áp phích đêm nhạc và badge số vé đã lưu
    booking_views.dart       Kiểm tra lựa chọn, hiệu ứng trượt in vé, thẻ nghiêng 3D & hủy vé
  main.dart                  Khởi động, MaterialApp và locale tiếng Việt
test/
  map_controller_test.dart             Hình học, hit-test 200×15, selection/filter, transform, rotation
  concert_screen_test.dart             Tương tác widget thực và bố cục dọc/ngang
  booking_store_test.dart              Lỗi ghi, chặn xác nhận trùng và khôi phục vé
  motion_regression_test.dart          Đảo chiều biên, chống giãn chữ overscroll và giữ màn hình khi lưu
  render3d_and_smart_features_test.dart Phép chiếu 3D, near-clip, tầm nhìn, nhóm liền kề, giữ chỗ, QR, 1.35× font
integration_test/
  concert_flow_test.dart               Luồng kiểm chứng đầy đủ tiêu chí đề gốc trên Android
  immersive_e2e_test.dart              Luồng E2E toàn diện 2D, Heatmap, Gợi ý, 3D POV/Orbit/Compare, QR & Hủy vé
  demo_showcase_test.dart              Kịch bản tương tác người dùng phục vụ quay video giới thiệu sản phẩm
  motion_test.dart                     Đo thời gian khung hình UI/Raster ở chế độ --profile
```

### Dữ liệu
`Seat` có id duy nhất, zone, row, col, rectangle trong world coordinates, giá từ zone và trạng thái gốc bất biến (`available`, `booked`, `locked`). Dữ liệu sinh xác định (deterministic). `selected` lưu tách riêng trong `Set<String>` của `MapController`; `statusOf` kết hợp trạng thái gốc với các vé đang giữ trên thiết bị, nên bỏ chọn hoặc hủy vé mẫu luôn trả ghế về đúng trạng thái ban đầu.

### Tọa độ, Zoom & Phép chiếu 3D

```text
2D Canvas:
  screen = world × scale + offset
  world  = (screen − offset) / scale
  minScale = min((viewportWidth − 32) / worldWidth,
                 (viewportHeight − 32) / worldHeight)
  maxScale = minScale × 6
  newScale  = clamp(startScale × gestureScale, minScale, maxScale)
  newOffset = currentLocalFocalPoint − worldAnchor × newScale

3D Perspective (Seat POV & Orbit):
  cam = (dot(p − eye, right), dot(p − eye, up), dot(p − eye, forward))
  clip polygon against cam.z >= nearPlane (Sutherland–Hodgman)
  screen = (W/2 + (cam.x / cam.z) × focal, H/2 − (cam.y / cam.z) × focal)
```

Khi xoay màn hình, `MapController` giữ tâm world và tỷ số `scale / minScale`, tính lại scale nền và clamp theo biên mới; mọi animation cũ tự dừng để tránh nhảy tọa độ.

### Hit-testing
Chuyển điểm chạm sang tọa độ world và tra spatial grid `64 × 64` world units. Ưu tiên rectangle thật của ghế; nếu không trúng thì xét rectangle mở rộng với dung sai thích ứng màn hình `(6 / scale).clamp(3.0, 4.2)` world units (nhỏ hơn nửa khoảng cách hàng `4.5` và cột `7.5` nên không bao giờ lấn sang ghế kế bên) và chọn ghế có tâm gần nhất.

### Quản lý trạng thái & Hiệu năng
- `EncoreApp` sở hữu `MapController` duy nhất; xoay màn hình chỉ đổi layout, không tái tạo controller.
- Tách `viewChanges` cho thao tác pan/zoom nên danh sách và bộ lọc không rebuild từng frame; cache `_matchingCount` và `SightlineProfile` cho 200 ghế.
- `VenuePainter` tái sử dụng toàn bộ `Paint`, `Path`, `RRect`, `TextPainter`, chỉ vẽ ghế nằm trong `visibleWorld` và áp dụng LOD ẩn chữ khi zoom nhỏ, thêm chi tiết ghế khi zoom gần.
- `EncoreScrollBehavior` tắt `StretchingOverscrollIndicator` của Android 12+ và dùng `ClampingScrollPhysics` để chữ và hình học vé không bao giờ bị co giãn khi cuộn.
- Mọi hiệu ứng chuyển động đều kiểm tra `MediaQuery.disableAnimationsOf(context)`.

## Nhật ký sử dụng AI Agent

| Ngày | Agent | Nhiệm vụ và phần mã hỗ trợ | Kiểm tra, hạn chế phát hiện & cách sinh viên điều chỉnh |
| --- | --- | --- | --- |
| 27/11/2026 | OpenAI Codex & ImageGen | Xây dựng nền tảng Flutter (`lib/data/`, `lib/state/`, `lib/ui/`), bố cục áp phích Thụy Sĩ, tạo ảnh nền sân khấu `assets/art/stage-grain.jpg`, bộ test cơ bản và kịch bản kiểm thử đầu tiên | Chạy `flutter analyze`, 24 unit/widget test, integration test trên máy ảo Android và build APK release; phát hiện và sửa lỗi hiển thị cuống vé thu gọn trước khi đóng mốc cơ sở |
| 29/11/2026 | Antigravity | Nâng cấp mượt cuộn không giãn chữ (`EncoreScrollBehavior`), xây dựng động cơ khán đài 3D hoàn chỉnh (`lib/render3d/`: catwalk, màn LED sóng âm, 2 màn IMAG, pháo sáng, chạm ghế 3D raycast, bay tham quan, radar góc nhìn, so sánh 2 ghế), phân tích tầm nhìn & gợi ý nhóm ghế (`lib/data/sightline.dart`), giữ chỗ 5 phút, minimap, Hoàn tác inline, mã QR Canvas, bộ kiểm thử mở rộng (`test/`, `integration_test/`) và kịch bản quay/thuyết minh video (`tool/`) | Sinh viên trực tiếp chạy thử trên Android Studio (`Small_Phone`), kiểm tra ảnh chụp thực tế qua 3 vòng QA để phát hiện và chỉnh sửa 10 lỗi UX (giãn chữ khi cuộn Android 12+, cắt nhãn nút 3D, đè nhãn so sánh 2 ghế, góc nhìn dọc hẹp, SnackBar che nút, tràn bố cục ở 320 dp và chữ `1.35×`); đồng thời góp ý loại bỏ văn phong kỹ thuật khỏi video demo để dựng lại bản walkthrough có giọng thuyết trình tiếng Việt tự nhiên. Chi tiết số liệu `--profile` và kiểm thử ghi trong [docs/QA_LOG.md](docs/QA_LOG.md) |
