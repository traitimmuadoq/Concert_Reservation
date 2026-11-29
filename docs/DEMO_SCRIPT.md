# Video minh họa (4 phút 45 giây)

Bản dựng chính thức dài **4 phút 45 giây** (`1600 × 1000`, 30 fps, H.264), quay hoàn toàn từ tương tác thực trên máy ảo Android (`Small_Phone`), có **7 màn hình chữ chuyển cảnh**, **hộp phụ đề tiếng Việt** dùng bộ chữ `Be Vietnam Pro` & `IBM Plex Mono`, **vòng chạm xanh chanh** hiển thị trực quan thao tác tay, thanh tiến trình ở đáy khung hình và tập trung sâu hơn **2 phút 20 giây** cho trải nghiệm **khán đài 3D thực tế**.

[Mở video MP4](demo/encore-demo.mp4)

| Mốc | Phần | Nội dung trình diễn |
| --- | --- | --- |
| 00:00 | Mở đầu | Màn hình giới thiệu *Encore · Đêm ngoài tần số* |
| 00:04 | Phần 01 | **Chuyển cảnh:** Sơ đồ 2D & Tương tác cốt lõi |
| 00:06 | Phần 01 | Toàn cảnh 200 vị trí trên 1 Canvas & Bảng chú thích đầy đủ 4 trạng thái + 3 khu kèm số chỗ trống |
| 00:14 | Phần 01 | Pinch-to-Zoom hai ngón phóng quanh tâm điểm (1.0× → 6.0×) |
| 00:18 | Phần 01 | Kéo một ngón (Pan) có giới hạn biên & Minimap tự động hiện ở góc phải |
| 00:24 | Phần 01 | Hit-testing chính xác sau Pan & Zoom (chạm sát mép +1.5 unit, chọn/bỏ chọn, phản hồi ghế Đã đặt & Tạm khóa) |
| 00:38 | Phần 02 | **Chuyển cảnh:** Bộ lọc, Cuống vé & Xoay màn hình |
| 00:40 | Phần 02 | Lọc khu vực, kéo mở Expandable Bottom Sheet, định vị ghế ngoài lọc, đồng bộ 2 chiều, Hoàn tác inline & lọc rỗng |
| 01:07 | Phần 02 | Reset View mượt 360 ms về 1.0×, giữ nguyên bộ lọc & lựa chọn |
| 01:13 | Phần 02 | Xoay dọc → **Chế độ ngang (Landscape)** với panel danh sách bên phải → trở về dọc không mất dữ liệu |
| 01:25 | Phần 03 | **Chuyển cảnh:** Bản đồ Tầm nhìn & Gợi ý thông minh |
| 01:28 | Phần 03 | Bật Bản đồ Tầm nhìn (Heatmap) tính từ hình học 3D thực |
| 01:32 | Phần 03 | Gợi ý nhóm 3 ghế liền kề đẹp nhất (`VP-A03`–`VP-A05`, 95/100) & phóng thẳng tới vị trí |
| 01:42 | Phần 04 | **Chuyển cảnh (Điểm nhấn):** Trải nghiệm Khán đài 3D thực tế |
| 01:45 | Phần 04 | **Từ chỗ ngồi VIP (`VP-A04`):** kéo xoay đầu nhìn quanh, sàn catwalk, màn LED sóng âm, 2 màn IMAG phát LIVE & radar FOV |
| 02:01 | Phần 04 | **3 khoảnh khắc ánh sáng:** Mở màn → Đang diễn (8 đèn quét volumetric) → **Cao trào Encore** (pháo sáng + hoa giấy + lightstick) |
| 02:31 | Phần 04 | **Nhảy tầng 1 chạm & đi bộ 4 hướng:** sàn Standing nhìn lên ca sĩ → khán đài Standard nhìn xuống 3 ghế VIP đang sáng |
| 03:08 | Phần 04 | **Toàn cảnh 3D 360° & Raycast chạm thẳng ghế trong 3D:** xoay toàn sân vận động và chạm trực tiếp vào ghế để bay vòng cung ngồi vào |
| 03:34 | Phần 04 | **Bay tham quan Drone:** quỹ đạo đường cong Catmull-Rom lượn quanh sân vận động |
| 03:50 | Phần 04 | **So sánh 2 ghế 3D xoay đồng bộ:** chia đôi màn hình `VP-A04` (`ĐẸP HƠN`) vs `VP-A03`, kéo xoay cả 2 góc nhìn cùng lúc |
| 04:06 | Phần 05 | **Chuyển cảnh:** Tìm mã, In vé QR & Độ mượt bền vững |
| 04:08 | Phần 05 | Tìm ghế theo mã (`VP-A04`), kiểm tra lựa chọn kèm đồng hồ giữ chỗ 5 phút |
| 04:19 | Phần 05 | Xác nhận vé mẫu: hiệu ứng trượt in vé ánh kim + mã QR Canvas + vuốt ngang nghiêng 3D + kéo dọc kiểm chứng không giãn chữ |
| 04:36 | Phần 05 | Khởi động lại ứng dụng: xác nhận vé mẫu & ghế đã đặt khôi phục nguyên vẹn |
| 04:42 | Kết thúc | Màn hình tổng kết & cảm ơn |

## Tái tạo lại video

Từ thư mục gốc dự án (khi máy ảo Android `Small_Phone` đang chạy):

```sh
python3 tool/record_showcase_video.py
python3 tool/edit_showcase_video.py
```
