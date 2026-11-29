# Đối chiếu đề và kết quả kiểm chứng

Kiểm thử cập nhật ngày **29/11/2026** với **Flutter 3.50.1, Dart 3.14.0** trên máy ảo **Android Emulator `Small_Phone` (720 × 1280, Impeller OpenGLES)**. Chi tiết các vòng sửa lỗi trực quan và số liệu khung hình nằm trong [docs/QA_LOG.md](docs/QA_LOG.md).

| Tiêu chí chấm | Bằng chứng xác minh |
| --- | --- |
| **Canvas, bố cục và hiệu năng (25%)** | 200 vị trí trên một `CustomPainter` duy nhất (`VenuePainter`), 3 phân khu có nhãn/giá, sân khấu, FOH, lối đi, 4 trạng thái phân biệt bằng cả màu và ký hiệu, bổ sung chế độ heatmap tầm nhìn và LOD chi tiết ghế. Tái sử dụng `Paint`/`Path`/`TextPainter`, culling viewport, `RepaintBoundary`. Đo `--profile` trên sơ đồ: UI median `1,79 ms`, p95 `7,80 ms`, **0 khung > 16,7 ms**. |
| **Tương tác và tọa độ (25%)** | Unit test kiểm chứng nghịch đảo tọa độ, hit-testing toàn bộ 200 ghế qua 15 phép biến đổi, điểm gần biên, clamp biên, pinch giữ nguyên tâm điểm và đảo chiều pan tức thì. Hỗ trợ thêm double-tap zoom vùng trống, minimap tương tác khi zoom sâu và dung sai chạm thích ứng pixel màn hình (`≤ 4,2` world units, không lấn ghế cạnh). |
| **Chức năng và trải nghiệm (20%)** | Chú thích đầy đủ cả 4 trạng thái + 3 khu vực kèm số chỗ trống thực tế; lọc đa điều kiện + tìm mã + gợi ý nhóm 1–6 ghế liền kề không cắt lối đi; Reset View chuyển động mượt giữ nguyên bộ lọc & lựa chọn; Bottom Sheet thu/mở ghim header, đồng hồ giữ chỗ 5 phút, Hoàn tác inline không che nút, đồng bộ 2 chiều với Canvas. Bổ sung **Xem 3D từ chỗ ngồi**, **Toàn cảnh 3D 360°**, **So sánh 2 ghế 3D**, hiệu ứng **in vé mẫu có mã QR** và **Hủy vé**. |
| **Kiến trúc và trạng thái (15%)** | Tách biệt rõ `data/`, `state/`, `render3d/`, `ui/`. Một nguồn state duy nhất (`MapController`) sở hữu ở `EncoreApp`; xoay dọc/ngang giữ nguyên lựa chọn, bộ lọc, mức zoom tương đối và tâm nhìn; tự chuyển Bottom Sheet ↔ panel phải. |
| **Chất lượng mã và độ ổn định (10%)** | `dart format` chuẩn, `flutter analyze` **0 lỗi/cảnh báo**, **38/38 unit & widget test đạt** (gồm test chữ lớn `1.35×`, màn nhỏ `320×640`, chống giãn chữ overscroll, Near-clip 3D, raycast chạm ghế 3D và quỹ đạo bay tham quan), **2 bộ integration test Android đạt 100%** (`concert_flow_test.dart` và `immersive_e2e_test.dart`), **1.500 sự kiện `adb shell monkey`** trên bản Release APK không crash. |
| **Hồ sơ và quy trình (5%)** | Lịch sử Git có hơn 20 commit có ý nghĩa phân bổ qua nhiều ngày (27/11 và 29/11/2026) với thông điệp rõ ràng; đầy đủ `README.md`, `VALIDATION.md`, `docs/QA_LOG.md`, `docs/DESIGN_NOTES.md`, [video demo thuyết minh 4 phút 51 giây](https://drive.google.com/file/d/17rL-pdid3lngod_d47bOMsUFpAmpaXH-/view?usp=sharing) và bộ ảnh chụp Android mới nhất. |

## Kiểm tra bản bàn giao Release

- Build thành công `flutter build apk --release --target-platform android-arm64`, cài đặt trực tiếp trên `emulator-5554`, khởi chạy `MainActivity` và chạy stress test `adb shell monkey` 1.500 thao tác ngẫu nhiên — **0 crash, 0 FATAL EXCEPTION trong logcat**.
- Đã kiểm tra trực quan toàn bộ 14 ảnh chụp thật trên Android qua 3 vòng QA (xem `docs/QA_LOG.md` và `docs/screenshots/`).
- Lưu ý phạm vi: chưa thử trên điện thoại vật lý có GPU Vulkan và TalkBack thực tế; mọi kịch bản cảm nhận mượt đều có hướng dẫn 5 phút trong `docs/QA_LOG.md`.
