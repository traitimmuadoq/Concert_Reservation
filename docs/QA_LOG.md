# Nhật ký kiểm thử E2E & Đánh bóng trải nghiệm (QA Log)

Môi trường kiểm thử: **Flutter 3.50.1 · Dart 3.14.0 · Android Emulator `Small_Phone` (720×1280, 320 dpi, Impeller OpenGLES)** — ngày 29/11/2026.

## 1. Các lỗi trải nghiệm (UX / hình ảnh) phát hiện thực tế và đã khắc phục

| # | Phát hiện (từ chạy thật & đọc ảnh màn hình) | Nguyên nhân | Cách sửa | Kiểm chứng chống tái phát |
|---|---|---|---|---|
| 1 | Kéo cuộn quá biên trên Android 12+ làm **giãn biến dạng chữ & bố cục vé** | Material 3 bật `StretchingOverscrollIndicator` mặc định | Áp dụng `EncoreScrollBehavior` (tắt stretch indicator + `ClampingScrollPhysics` toàn app); thẻ vé chỉ nghiêng 3D theo cử chỉ kéo ngang, không can thiệp kéo dọc | `motion_regression_test.dart` + `immersive_e2e_test.dart` xác nhận `getRect()` và ma trận biến đổi chữ bất biến khi kéo mạnh 2 đầu |
| 2 | Mở bảng Chú thích ở chế độ giảm chuyển động (`disableAnimations: true`) phát sinh assertion layout | `AnimatedSize(duration: Duration.zero)` gọi `markNeedsLayout` trong pha layout | Bỏ qua `AnimatedSize`, render trực tiếp nhánh nội dung khi `disableAnimations` bật | `render3d_and_smart_features_test.dart` ở `textScaler: 1.35x` + `disableAnimations: true` xanh |
| 3 | Chế độ **So sánh 2 ghế 3D**: nhãn thông số của ghế dưới bị bảng HUD đáy đè lên | Vùng đệm đáy (`bottom: 136`) nhỏ hơn chiều cao thực của HUD (~168 dp) và nhãn đặt ở góc dưới | Chuyển cả 2 nhãn lên góc trên-trái mỗi khung, tăng `bottom: 168` và cập nhật dòng gợi ý riêng cho chế độ so sánh | Xem lại ảnh thật `09_3d_compare_seats.png` — tách bạch hoàn toàn |
| 4 | Góc nhìn **3D trên màn dọc** bị zoom quá sát vào giữa màn LED, khó thấy giàn đèn và khán giả xung quanh | `focalLength` neo theo `height * 0.5` làm góc nhìn ngang trên màn dọc hẹp (~37°) | Neo `focalLength` theo cạnh ngắn (`width * 0.56` trên dọc) → thấy trọn giàn đèn, loa, ban nhạc, rào chắn và sàn khán giả | Xem lại ảnh thật `05_3d_vip_showtime.png`, `08_3d_arena_orbit.png`, `10_3d_standing_floor.png` |
| 5 | Chữ trên màn LED 3D bị chạm mép khi xoay góc nghiêng (Orbit / Compare) | Cỡ chữ ước lượng theo `screenBounds.width` không tính phối cảnh xiên | Chiếu 2 biên trái/phải của màn LED, tính góc nghiêng thực và scale chữ vừa khít 88% bề rộng màn | Xem lại `08_3d_arena_orbit.png`, `09_3d_compare_seats.png` — chữ thẳng hàng, không tràn khung |
| 6 | Nút CTA trong màn 3D bị cắt lửng (`Đã chọn VP-A04 · Bấ...`), tiêu đề panel ngang cắt (`VỊ TRÍ CỦA ...`) | Nhãn lặp lại giá đã có phía trên; tỉ lệ `Expanded` ở header side panel chưa cân | Rút gọn nhãn tự nhiên (`Đã chọn VP-A04 · Bỏ`, `Chọn ST-A05`), phân tỉ lệ flex `6:4` cho header side panel | Xem lại `05_3d_vip_showtime.png`, `10_3d_standing_floor.png`, `12_landscape_panel.png` |
| 7 | Thanh `FilterBar` trên màn 360 dp cắt mất chữ cuối của chip `Standard` sau khi thêm nút `✨` | Padding chip + 3 nút icon rộng `48 dp` vượt bề rộng 360 dp | Thu gọn padding chip và kích thước nút icon (`36×42`) | Xem lại `01_initial_legend.png` — đủ cả 3 chip + 3 nút gọn gàng |
| 8 | Modal **Gợi ý chỗ ngồi liền kề** bị đẩy nút xác nhận xuống dưới màn hình `Small_Phone` | Khoảng cách dọc và chip 2 hàng chiếm quá nhiều chiều cao | Dùng dải chip cuộn ngang cho số người/khu vực và nén khoảng cách dọc | Xem lại `03_smart_finder.png` — thấy trọn thẻ kết quả + nút `3D` + `Chọn ngay 3 ghế` ngay lập tức |
| 9 | SnackBar nổi sau khi bỏ chọn ghế che nút `+` (khi thu gọn) hoặc che header `sheet-summary` (khi mở rộng) | SnackBar nổi toàn cục xung đột với vùng tương tác dày ở đáy màn hình | Chuyển thông báo **Hoàn tác** thành dải **inline** nằm ngay trong `SeatBottomSheet` dưới đường xé vé | Vượt qua đồng thời cả `concert_flow_test.dart` và `immersive_e2e_test.dart` trên máy ảo Android |
| 10 | Tràn ngang `RenderFlex` ở màn nhỏ (320 dp), side panel 300 dp và chữ lớn `1.35×` | Một số `Row` trong `ListTile.title`, thanh giữ chỗ và modal chưa bọc `Flexible`/`Wrap` | Đổi sang `Flexible`/`Expanded`/`Wrap`, giới hạn `maxLines` | Toàn bộ 38 unit/widget test (kể cả `320×640` và `textScaler 1.35×`) 0 exception |

## 2. Kết quả hiệu năng `--profile` trên máy ảo Android (Trước vs. Sau nâng cấp)

Đo bằng `flutter drive --profile --driver=test_driver/motion_test.dart --target=integration_test/motion_test.dart -d emulator-5554`:

| Kịch bản | UI median (Trước → Sau) | UI p95 (Trước → Sau) | UI > 16,7 ms (Trước → Sau) | Raster p95 (Trước → Sau) |
|---|---:|---:|---:|---:|
| **Ví vé (`wallet`)** *(đã thêm QR Canvas + nghiêng 3D)* | `0,57 ms` → **`0,51 ms`** | `2,28 ms` → `4,51 ms` | `0` → `2` | `23,73 ms` → `30,49 ms` |
| **Bottom Sheet (`selection_sheet`)** *(đã thêm điểm tầm nhìn, nút 3D, đồng hồ giữ chỗ)* | `1,30 ms` → `1,77 ms` | `6,16 ms` → `7,98 ms` | `2` → `3` | `30,17 ms` → **`26,33 ms`** |
| **Sơ đồ 200 ghế (`seat_map`)** *(đã thêm pulse, FOH, minimap, heatmap)* | `0,92 ms` → `1,79 ms` | `4,70 ms` → `7,80 ms` | **`0` → `0`** | `24,63 ms` → **`24,61 ms`** |

*(Ghi chú: Máy ảo Android `Small_Phone` dùng phần mềm dịch OpenGLES nên thời gian raster nền luôn quanh ~15–17 ms; thời gian dựng khung phía Dart/UI giữ rất thấp < 2 ms median và 0 khung vượt ngưỡng trên thao tác sơ đồ.)*

## 3. Các cổng kiểm thử đã vượt qua

- `flutter analyze`: **0 cảnh báo, 0 lỗi**.
- `flutter test`: **38/38 test đạt** (`map_controller_test`, `concert_screen_test`, `booking_store_test`, `motion_regression_test`, `render3d_and_smart_features_test`).
- `integration_test/concert_flow_test.dart` trên `emulator-5554`: **Đạt 100%** toàn bộ luồng tiêu chí đề gốc.
- `integration_test/immersive_e2e_test.dart` trên `emulator-5554`: **Đạt 100%**, đã kiểm tra trực quan toàn bộ 14 ảnh màn hình qua 3 vòng lặp tinh chỉnh.
- `flutter build apk --release --target-platform android-arm64` + Stress test `adb shell monkey` 1.500 sự kiện ngẫu nhiên trên bản Release APK: kiểm tra logcat `AndroidRuntime:E` / `flutter:E`.

## 4. Kịch bản 5 phút để bạn tự cảm nhận trên điện thoại thật / máy ảo

1. **Chạm & Zoom mượt:** Mở app → bật **Tầm nhìn** xem heatmap → bấm nút **`✨`** chọn nhanh nhóm 3 ghế liền kề → quan sát sơ đồ tự phóng vào ghế kèm **Minimap** góc phải.
2. **Trải nghiệm 3D:** Bấm **`3D · VP-A04`** → kéo ngón tay xoay đầu nhìn quanh → thử chuyển **Mở màn / Đang diễn / Cao trào** → chuyển **Toàn cảnh 3D** xoay 360° → bấm **So sánh 2 ghế** → bấm mũi tên `<` `>` chuyển ghế ngay trong 3D.
3. **Nghi thức đặt vé & Không giãn chữ:** Kéo Bottom Sheet lên/xuống mạnh ở 2 đầu biên (chữ đứng yên không giãn) → thử bấm `×` rồi bấm **Hoàn tác** → bấm **Kiểm tra vé mẫu** → **Xác nhận vé mẫu** để xem vé trượt in ra kèm ánh kim & **QR Canvas** → vuốt ngang trên thẻ vé để nghiêng 3D → thử **Hủy vé** trả ghế về trống.
