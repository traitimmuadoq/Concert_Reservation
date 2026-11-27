# Video minh họa

Bản dựng dài **1 phút 52 giây**. Vòng xanh là tín hiệu từ các sự kiện chạm trên Flutter khi chạy kịch bản Android. Phần chữ bên cạnh giải thích thao tác, còn khung ngang cho thấy mặt bằng và danh sách cùng lúc.

[Mở video MP4](demo/encore-demo.mp4)

| Mốc | Nội dung có thể đối chiếu |
| --- | --- |
| 00:00 | Toàn cảnh 200 vị trí, ba khu, sân khấu và lối vào |
| 00:04 | Mở chú thích, đọc trạng thái |
| 00:09 | Hai ngón phóng quanh tâm, theo dấu hai vòng xanh |
| 00:14 | Một ngón kéo sơ đồ |
| 00:18 | Chạm sát mép sau zoom và pan. Chọn, bỏ chọn, thử chạm chỗ đã đặt và tạm khóa |
| 00:34 | Lọc sang khu khác, giữ các vị trí đã chọn |
| 00:38 | Kéo mở danh sách, chạm mục để định vị, xóa mục và quan sát canvas. Thử lọc rỗng và xóa lọc |
| 00:58 | Reset về 1.0× khi còn bộ lọc và một vị trí đã chọn |
| 01:08 | Xoay ngang, tại 01:12 thấy danh sách bên phải. Về dọc ở 01:16 |
| 01:23 | Tìm theo mã vị trí, kiểm tra lựa chọn và xác nhận vé mẫu |
| 01:41 | Mở lại ứng dụng, kiểm tra vé mẫu vẫn có trong ví |

Để quay lại bằng máy ảo Android 720 × 1280, chạy hai lệnh sau từ gốc repo. Có thể đặt `FLUTTER_BIN` và `DEMO_DEVICE` cho máy khác. Bước dựng dùng FFmpeg 8 với `drawtext` và `libx264`.

```sh
python3 tool/record_android_demo.py
python3 tool/edit_android_demo.py
```
