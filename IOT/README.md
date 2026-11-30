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

## Dữ liệu BLE

- Dịch vụ GATT `5373be34-d9fa-4974-b0fc-70564db1a5d4`
- Characteristic thông báo `df2e911c-a4c4-4f93-8abd-a5a0a0f1bd63`

Mỗi notification chứa 5 byte.

| Byte | Nội dung |
| --- | --- |
| 0–1 | Khoảng cách theo mm, số nguyên không dấu little-endian. `0xffff` là số đo không hợp lệ. |
| 2 | Bit 0 cho biết cảnh báo đang bật. Bit 1 cho biết cảm biến đã khởi tạo. |
| 3 | Vùng khoảng cách, số nguyên có dấu từ `-1` (chưa có vùng) đến `3` (gần nhất). |
| 4 | Mức PWM của động cơ rung, từ `0` đến `255`. |
