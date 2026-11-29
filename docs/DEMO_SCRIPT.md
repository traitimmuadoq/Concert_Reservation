# Video giới thiệu ứng dụng (4 phút 51 giây · có thuyết minh tiếng Việt)

Video walkthrough dài **4 phút 51 giây** (`1600 × 1000`, `30 fps`, H.264 + âm thanh stereo AAC `48 kHz`), quay trực tiếp từ trải nghiệm trên máy ảo Android (`Small_Phone`), có **giọng thuyết trình tiếng Việt xuyên suốt** (`vi-VN-HoaiMyNeural`), **phụ đề tiếng Việt chạy đồng bộ từng câu nói**, **7 màn hình chữ chuyển cảnh**, thanh tiến trình ở đáy khung hình và dành hơn **2 phút** cho trải nghiệm **khán đài 3D thực tế**.

[Xem video trên Google Drive (4 phút 51 giây)](https://drive.google.com/file/d/17rL-pdid3lngod_d47bOMsUFpAmpaXH-/view?usp=sharing) · [Mở bản MP4 lưu trong repo](demo/encore-demo.mp4)

| Mốc | Phần | Nội dung giới thiệu |
| --- | --- | --- |
| 00:00 | Mở đầu | Giới thiệu *Encore · Đêm ngoài tần số* |
| 00:09 | Phần 01 | **Chuyển cảnh:** Khám phá sơ đồ & Chọn chỗ ngồi |
| 00:14 | Phần 01 | Toàn cảnh 200 vị trí (Standing, VIP, Standard) & Bảng chú thích trạng thái + chỗ trống |
| 00:27 | Phần 01 | Phóng to mượt mà hai ngón (Pinch-to-Zoom) quanh điểm chạm |
| 00:32 | Phần 01 | Di chuyển quanh khán đài (Pan) kèm bản đồ thu nhỏ (Minimap) tự hiện |
| 00:42 | Phần 01 | Chạm chọn / bỏ chọn ghế trực tiếp, rung nhẹ & thông báo khi chạm ghế đã đặt hoặc tạm khóa |
| 00:54 | Phần 02 | **Chuyển cảnh:** Bộ lọc, Cuống vé & Xoay màn hình |
| 00:59 | Phần 02 | Lọc khu vực, kéo mở cuống vé đồng bộ 2 chiều, định vị ghế, Hoàn tác 1 chạm & xử lý lọc trống |
| 01:27 | Phần 02 | Nút tâm ngắm (Reset View) thu về toàn cảnh mượt mà, giữ nguyên bộ lọc & lựa chọn |
| 01:34 | Phần 02 | Xoay ngang màn hình → bố cục 2 cột rộng rãi → xoay lại dọc liền mạch không mất dữ liệu |
| 01:50 | Phần 03 | **Chuyển cảnh:** Bản đồ Tầm nhìn & Gợi ý nhóm ghế |
| 01:56 | Phần 03 | Bật Bản đồ Tầm nhìn (Heatmap) hiển thị độ đẹp góc nhìn theo thang màu |
| 02:02 | Phần 03 | Gợi ý cụm 3 ghế liền kề đẹp nhất cùng hàng (`VP-A03`–`VP-A05`) & phóng thẳng tới vị trí |
| 02:14 | Phần 04 | **Chuyển cảnh (Điểm nhấn):** Trải nghiệm Khán đài 3D |
| 02:20 | Phần 04 | **Ngồi thử tại ghế VIP (`VP-A04`):** kéo xoay đầu ngắm sân khấu chữ T, màn LED sóng âm, 2 màn trực tiếp & la bàn góc nhìn |
| 02:36 | Phần 04 | **3 khoảnh khắc ánh sáng:** Mở màn → Đang diễn → **Cao trào Encore** (pháo sáng, hoa giấy & biển lightstick) |
| 03:00 | Phần 04 | **Nhảy tầng 1 chạm & dạo quanh khán đài:** từ sàn Standing sát sân khấu lên khán đài Standard trên cao + đi bộ 4 hướng |
| 03:23 | Phần 04 | **Toàn cảnh 360° & chạm thẳng ghế bay tới:** xoay toàn sân vận động 3D và chạm trực tiếp vào ghế để bay xuống ngồi thử |
| 03:42 | Phần 04 | **Bay tham quan:** góc quay flycam tự động lượn một vòng quanh khán đài |
| 03:51 | Phần 04 | **So sánh 2 ghế 3D xoay đồng bộ:** chia đôi màn hình `VP-A04` (`ĐẸP HƠN`) vs `VP-A03` cùng xoay song song |
| 04:05 | Phần 05 | **Chuyển cảnh:** Tìm kiếm & Nhận vé điện tử QR |
| 04:11 | Phần 05 | Tìm nhanh theo mã vị trí (`VP-A04`) & kiểm tra đơn vé kèm đồng hồ giữ chỗ 5 phút |
| 04:23 | Phần 05 | Hiệu ứng trượt in vé ánh kim, mã QR riêng & vuốt nghiêng thẻ vé 3D |
| 04:36 | Phần 05 | Đóng mở lại ứng dụng: vé đã đặt cùng bộ đếm ngược tới đêm diễn vẫn lưu nguyên vẹn |
| 04:43 | Kết thúc | Màn hình cảm ơn & kết thúc |

## Tái tạo lại video

Từ thư mục gốc dự án (khi máy ảo Android `Small_Phone` đang chạy):

```sh
python3 tool/record_showcase_video.py
uvx --from edge-tts python3 tool/generate_voiceover.py
python3 tool/edit_showcase_video.py
```

Ba kịch bản lần lượt là [record_showcase_video.py](../tool/record_showcase_video.py), [generate_voiceover.py](../tool/generate_voiceover.py) và [edit_showcase_video.py](../tool/edit_showcase_video.py), chạy kịch bản tương tác [demo_showcase_test.dart](../integration_test/demo_showcase_test.dart).
