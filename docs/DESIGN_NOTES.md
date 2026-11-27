# Đêm ngoài tần số

Nguồn tham chiếu là áp phích hòa nhạc *Beethoven* (1955) của Josef Müller-Brockmann. Bản Encore mượn cách dùng hình học có nhịp, phân cấp chữ và bố cục bất đối xứng. Áp phích của app đưa ảnh sân khấu sang mép phải, để ngày giờ, tên chương trình và địa điểm thẳng cùng một trục ở bên trái. [Hồ sơ tác phẩm tại Cooper Hewitt, Smithsonian Design Museum](https://www.si.edu/object/beethoven%3Achndm_2019-22-6).

Màu giấy ngà và mực đen nối áp phích, mặt bằng và cuống vé. Xanh chanh đánh dấu thao tác chính và vị trí đã chọn. Mỗi khu giữ một màu riêng, còn ghế đã đặt, tạm khóa và đang chọn được nhận ra bằng dấu chấm, dấu X và dấu kiểm. Dấu xé trên vé phân tách thông tin sự kiện với mã vé và mã vị trí. Sơ đồ vẫn được đọc từ sân khấu xuống lối vào ở cả hai hướng màn hình.

## Tài nguyên

- Ảnh sân khấu hư cấu được tạo bằng ImageGen và lưu ở `assets/art/stage-grain.jpg`. Yêu cầu hình ảnh dùng ảnh hòa nhạc đen trắng kiểu phim 35 mm, nhìn từ sau khán giả, tay trống ở xa, một luồng sáng chéo từ trên phải, hạt phim và nền tối bên trái để đặt chữ. Ảnh không có chữ hay logo. Tên chương trình và thông tin sự kiện dùng chữ thật trong Flutter.
- Be Vietnam Pro và IBM Plex Mono được đóng gói cùng ứng dụng. Hai giấy phép SIL OFL nằm trong `assets/fonts/`.

## Đã thực hiện và phần còn lại

| Phần | Hành vi hiện tại | Bước tiếp theo nếu triển khai thật |
| --- | --- | --- |
| Sự kiện và chỗ ngồi | Sự kiện, mặt bằng, giá và trạng thái ban đầu là dữ liệu mẫu. Mã vị trí ổn định để tìm kiếm và lưu vé. | Nhập sơ đồ và hạng vé từ dữ liệu nhà tổ chức, xác minh sức chứa, lối đi và thông tin tiếp cận. |
| Giữ chỗ | Bản nháp được lưu cục bộ. Xác nhận tạo một vé mẫu, đánh dấu ghế đã đặt và xử lý lỗi ghi mà không mất lựa chọn đang thấy. | Để máy chủ quyết định kho ghế. Dùng giữ chỗ có hạn, xác nhận lặp an toàn, đồng hồ máy chủ và xử lý hai người chọn cùng ghế. |
| Ví và thanh toán | Ví đọc lại vé mẫu trên cùng thiết bị hoặc hồ sơ trình duyệt. Mã `OUT-…` phục vụ tra cứu cục bộ. | Kết nối môi trường thử nghiệm của cổng thanh toán sau khi kho ghế và vòng đời đơn hàng ổn định. Thêm vé có mã xác thực và công cụ quét tại cửa sau khi chốt quy trình hoàn tiền và thu hồi. |
| Khả năng tiếp cận | Nút zoom có nhãn. Tìm theo mã là đường vào bổ sung bên cạnh thao tác trực tiếp trên canvas. Trạng thái dùng cả ký hiệu lẫn màu. | Thử trên thiết bị thật với TalkBack, chữ lớn và điều khiển bàn phím. Hoàn thiện điều hướng ghế theo hàng/cột cho người dùng trình đọc màn hình. |

Dữ liệu cục bộ thuộc từng bản cài hoặc hồ sơ trình duyệt. Xóa dữ liệu ứng dụng sẽ xóa vé mẫu. Bản hiện tại giả định một phiên app thao tác tại một thời điểm, chưa có đồng bộ hay điều phối giữa thiết bị và tab.

Prompt cuối cho công cụ ImageGen tích hợp:

> Use case: photorealistic-natural. Asset type: right-side photograph for a Vietnamese independent live music poster inside an app. Editorial 35mm black-and-white concert photo, narrow tripod-like view from the back of the floor looking at a drummer as a distant silhouette, a few imperfect heads along bottom edge, one sharply diagonal off-white beam from top right across hazy stage, deep near-black exposure, pronounced silver halide grain, documentary contact print circa late 1990s. Composition portrait 2:3, focal light on the right half with quiet dark left edge for type overlap. Strict monochrome black and warm off-white. No words, no lettering, no numbers, no logos, no borders, no color lights, no giant person, no futuristic graphics, no gloss. Original fictional show photograph; observed and tactile, asymmetrical.
