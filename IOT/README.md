# Theo dõi khoảng cách ESP32-S3 qua Bluetooth

ESP32-S3 gửi số đo từ VL53L1X và trạng thái hệ thống qua Bluetooth Low Energy (BLE) mỗi 250 ms. Trang `web/` nhận dữ liệu trực tiếp qua Web Bluetooth và chạy bằng HTML, CSS và JavaScript thuần.

## Chạy trên máy tính

1. Kết nối ESP32-S3 bằng USB. Mở thư mục `IOT` trong PlatformIO và chọn **Upload**, hoặc chạy `pio run -e esp32s3usbotg -t upload` tại thư mục `IOT`.
2. Tại thư mục `IOT`, chạy máy chủ tĩnh bằng Python 3.

   ```sh
   python3 -m http.server 8000 --bind 127.0.0.1 --directory web
   ```

3. Bật Bluetooth trên máy tính. Mở [http://localhost:8000](http://localhost:8000) bằng Chrome có hỗ trợ Web Bluetooth, bấm **Kết nối Bluetooth** và chọn **ESP32-S3**.
4. Di chuyển một vật trước cảm biến để theo dõi khoảng cách. Dùng nút vật lý trên mạch để bật hoặc tắt cảnh báo. Trang vẫn nhận số đo khi cảnh báo đang tắt.

Khi mở trang từ thiết bị khác, phục vụ thư mục `web/` qua HTTPS và dùng trình duyệt có hỗ trợ Web Bluetooth. Xem [tài liệu Web Bluetooth của Chrome](https://developer.chrome.com/docs/capabilities/bluetooth).

## Kiểm tra thiết bị và đổi ngưỡng

- **Trạng thái hệ thống** hiển thị khả năng nhận mẫu đo từ VL53L1X, trạng thái cảnh báo, kết quả khởi tạo hai đầu ra PWM và việc ESP32 đã ghi nhận lần nhấn nút kể từ lần khởi động gần nhất. Để kiểm tra motor thực sự rung và còi thực sự kêu, bật cảnh báo rồi đưa vật lại gần cảm biến.
- **Ngưỡng khoảng cách** đọc bốn giá trị đang dùng trên ESP32. Nhập số nguyên từ 4 đến 400 cm theo thứ tự tăng dần từ cảnh báo liên tục, bắt đầu rung, bíp nhanh đến giới hạn cảnh báo.
- Bấm **Lưu và khởi động lại** để lưu cả bốn ngưỡng vào bộ nhớ của ESP32. Nếu máy yêu cầu ghép đôi, nhập mã mặc định **482731**. ESP32 xác nhận kết quả ghi rồi tự khởi động lại.
- Sau khi ESP32 ngắt Bluetooth để khởi động lại, bấm **Kết nối Bluetooth** để đọc lại các ngưỡng. Cảnh báo về trạng thái tắt như lúc bật nguồn, bấm nút vật lý để bật lại.

## Dữ liệu BLE

- Dịch vụ GATT `5373be34-d9fa-4974-b0fc-70564db1a5d4`
- Characteristic thông báo `df2e911c-a4c4-4f93-8abd-a5a0a0f1bd63`
- Characteristic cài đặt `a2fcb908-f39e-434b-9607-6d778b2d53e2`, ghi qua liên kết BLE đã ghép đôi và xác thực bằng mã

Mỗi notification chứa 5 byte.

| Byte | Nội dung |
| --- | --- |
| 0–1 | Khoảng cách theo mm, số nguyên không dấu little-endian. `0xffff` là số đo không hợp lệ. |
| 2 | Bit 0 cảnh báo bật, bit 1 cảm biến đã khởi tạo, bit 2 PWM motor sẵn sàng, bit 3 PWM còi sẵn sàng, bit 4 đã ghi nhận lần nhấn nút, bit 5 đã nhận mẫu đo trong 500 ms qua, bit 6 mẫu gần nhất hợp lệ, bit 7 có trạng thái mở rộng. |
| 3 | Vùng khoảng cách, số nguyên có dấu từ `-1` (chưa có vùng) đến `3` (gần nhất). |
| 4 | Mức PWM của động cơ rung, từ `0` đến `255`. |

Characteristic cài đặt nhận bốn số nguyên không dấu 16 bit little-endian theo thứ tự giới hạn cảnh báo, bíp nhanh, bắt đầu rung, cảnh báo liên tục. Kết quả đọc có thêm một byte đầu cho trạng thái thao tác gồm `0` chưa lưu, `1` đã lưu và sẽ khởi động lại, `2` ngưỡng không hợp lệ, `3` lỗi ghi bộ nhớ. Bốn ngưỡng mặc định là 200, 150, 100 và 50 cm.
