"use strict";

const SERVICE_UUID = "5373be34-d9fa-4974-b0fc-70564db1a5d4";
const TELEMETRY_UUID = "df2e911c-a4c4-4f93-8abd-a5a0a0f1bd63";
const NO_DISTANCE = 0xffff;

const connectButton = document.querySelector("#connect");
const connectionStatus = document.querySelector("#connection-status");
const distance = document.querySelector("#distance");
const system = document.querySelector("#system");
const sensor = document.querySelector("#sensor");
const zone = document.querySelector("#zone");
const motor = document.querySelector("#motor");

const zoneLabels = [
  "Từ 200 cm",
  "150 đến dưới 200 cm",
  "Trên 50 đến dưới 150 cm",
  "Từ 50 cm trở xuống",
];
const cmFormatter = new Intl.NumberFormat("vi-VN", {
  minimumFractionDigits: 1,
  maximumFractionDigits: 1,
});

let device = null;
let telemetry = null;

function updateReadings(event) {
  const packet = event.target.value;
  if (packet.byteLength !== 5) return;

  const distanceMm = packet.getUint16(0, true);
  const flags = packet.getUint8(2);
  const motorPower = packet.getUint8(4);
  distance.textContent = distanceMm === NO_DISTANCE
    ? "Chưa có số đo hợp lệ"
    : `${cmFormatter.format(distanceMm / 10)} cm`;
  system.textContent = flags & 0x01 ? "Bật" : "Tắt";
  sensor.textContent = flags & 0x02 ? "Đã khởi tạo" : "Lỗi khởi tạo";
  zone.textContent = zoneLabels[packet.getInt8(3)] ?? "—";
  motor.textContent = `${motorPower} / 255`;
}

function clearConnection() {
  telemetry?.removeEventListener("characteristicvaluechanged", updateReadings);
  telemetry = null;

  if (device) {
    device.removeEventListener("gattserverdisconnected", handleDisconnect);
    if (device.gatt.connected) device.gatt.disconnect();
    device = null;
  }

  for (const reading of [distance, system, sensor, zone, motor]) {
    reading.textContent = "—";
  }
  connectButton.textContent = "Kết nối Bluetooth";
}

function handleDisconnect() {
  clearConnection();
  connectionStatus.textContent = "Đã ngắt kết nối.";
}

async function connect() {
  connectButton.disabled = true;
  connectionStatus.textContent = "Chọn ESP32-S3 trong danh sách Bluetooth.";
  let selectedDevice;

  try {
    selectedDevice = await navigator.bluetooth.requestDevice({
      filters: [{ services: [SERVICE_UUID] }],
    });
    device = selectedDevice;
    device.addEventListener("gattserverdisconnected", handleDisconnect);
    connectionStatus.textContent = "Đang kết nối với ESP32-S3…";

    const server = await device.gatt.connect();
    const service = await server.getPrimaryService(SERVICE_UUID);
    telemetry = await service.getCharacteristic(TELEMETRY_UUID);
    telemetry.addEventListener("characteristicvaluechanged", updateReadings);
    await telemetry.startNotifications();
    if (!server.connected) throw new Error("GATT disconnected");

    connectButton.textContent = "Ngắt kết nối";
    connectionStatus.textContent = "Đã kết nối với ESP32-S3.";
  } catch (error) {
    clearConnection();
    connectionStatus.textContent = !selectedDevice && error.name === "NotFoundError"
      ? "Chưa chọn thiết bị. Hãy bật ESP32-S3 và thử lại."
      : "Kết nối thất bại. Kiểm tra Bluetooth và thử lại.";
  } finally {
    connectButton.disabled = false;
  }
}

if (!window.isSecureContext || !navigator.bluetooth) {
  connectButton.disabled = true;
  connectionStatus.textContent =
    "Mở trang trên Chrome có hỗ trợ Web Bluetooth qua localhost hoặc HTTPS.";
} else {
  connectButton.addEventListener("click", () => {
    if (device?.gatt.connected) {
      handleDisconnect();
    } else {
      connect();
    }
  });
}
