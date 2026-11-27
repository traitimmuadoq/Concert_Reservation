# Ý tưởng thiết kế (bản ngắn – để chỉnh sửa)

## 1. Quyết định cần chốt
- **Đề tài:** Sơ đồ chỗ ngồi Concert/Sân vận động (đề 1), khoảng ~200 ghế. *(Phương án khác: rạp phim ~150 ghế – dễ hơn.)*
- **Công nghệ:** Flutter + `CustomPainter` (đề cho phép). *(Hoặc Android Custom View.)*
- **State management:** Provider/Riverpod (hoặc `ChangeNotifier` thuần).
- **Dữ liệu:** Mock, sinh bằng code (không API/DB).

## 2. Dữ liệu (độc lập lớp vẽ)
- `Seat`: id, zone, row, col, rect (world coords), price, status gốc.
- Zone: Standing / VIP / Standard (+ sân khấu, lối đi, nhãn khu).
- Trạng thái: `available`, `booked`, `locked` (gốc) + `selected` (do người dùng, lưu tách riêng bằng `Set<id>`) → bỏ chọn luôn về đúng trạng thái cũ.
- Phân biệt trực quan: màu + viền + icon (ghế khóa có dấu X, ghế chọn có viền dày/tick).

## 3. Kiến trúc (3 lớp)
- `data/` – model + mock generator.
- `state/` – `MapController` (selection, filter, transform, sheet state).
- `ui/` – `MapCanvas` (CustomPainter + GestureDetector), `Legend`, `FilterBar`, `SeatBottomSheet`.

## 4. Canvas & tọa độ
- Một `CustomPaint` duy nhất; không tạo widget cho từng ghế.
- Transform: `screen = world * scale + offset`; `world = (screen - offset) / scale`.
- Pan: giới hạn offset (clamp) để sơ đồ không ra khỏi màn hình.
- Pinch: zoom quanh focal point (giữ điểm world dưới tâm 2 ngón không đổi), clamp scale [min, max].
- Hit-test: đổi tap → world, tìm ghế chứa điểm (có thêm lưới/spatial index nhẹ), dung sai nhỏ ở biên.
- Reset View: animate (AnimationController) về scale/offset mặc định, không xóa filter/selection.

## 5. Tính năng
- **Legend:** chip thu gọn/mở, không che bản đồ.
- **Filter:** theo zone + trạng thái; ghế không khớp thì làm mờ; hiển thị chip điều kiện đang áp dụng + nút xóa; thông báo khi không có kết quả; selection giữ nguyên (ghế đã chọn nhưng bị mờ vẫn giữ trong danh sách).
- **Bottom Sheet** (`DraggableScrollableSheet`): thu gọn = số ghế + tổng tiền; mở rộng = danh sách cuộn, bấm item → zoom/làm nổi ghế trên canvas, nút xóa từng item → cập nhật canvas.
- Đồng bộ 2 chiều qua một nguồn state duy nhất (`MapController`).

## 6. Xoay màn hình & hiệu năng
- State (selection, filter, transform theo tỉ lệ view) nằm ngoài widget → xoay không mất; bố cục ngang: sheet chuyển sang panel bên cạnh (hoặc giữ sheet).
- Cache `Paint`/`Path`/`Rect`; `shouldRepaint` chỉ khi state đổi; chỉ vẽ ghế trong viewport; ẩn nhãn ghế khi zoom nhỏ (LOD).

## 7. Lộ trình & nộp bài (≥ 5–7 commit)
1. Khởi tạo project + model + mock data
2. Vẽ canvas, zone, trạng thái
3. Pan/Zoom + clamp + tọa độ
4. Hit-test + chọn/bỏ chọn
5. Legend + filter + Reset View
6. Bottom Sheet + đồng bộ 2 chiều
7. Xoay màn hình, tối ưu, README + nhật ký AI + video (1–5 phút)

## 8. Điểm rủi ro cần lưu ý
- Hit-test sai sau pan/zoom → mất điểm phần đó.
- Phải compile/chạy được (nếu không tối đa 5/10).
- Phải có README đủ mục (công thức tọa độ, hit-test, state, hiệu năng, nhật ký AI).
