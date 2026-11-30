#include "ble_telemetry.h"

#include <math.h>
#include <Arduino.h>
#include <BLE2902.h>
#include <BLEDevice.h>
#include <BLEServer.h>
#include <esp_bt_main.h>

namespace {
constexpr char DEVICE_NAME[] = "ESP32-S3";
constexpr char SERVICE_UUID[] = "5373be34-d9fa-4974-b0fc-70564db1a5d4";
constexpr char TELEMETRY_UUID[] = "df2e911c-a4c4-4f93-8abd-a5a0a0f1bd63";
constexpr uint16_t NO_DISTANCE = UINT16_MAX;

BLECharacteristic* telemetryCharacteristic = nullptr;

class TelemetryServerCallbacks : public BLEServerCallbacks {
  void onDisconnect(BLEServer* server) override {
    server->startAdvertising();
  }
};

TelemetryServerCallbacks serverCallbacks;
}  // namespace

void beginBleTelemetry() {
  BLEDevice::init(DEVICE_NAME);
  if (esp_bluedroid_get_status() != ESP_BLUEDROID_STATUS_ENABLED) {
    Serial.println("ERROR: BLE initialization failed.");
    return;
  }

  BLEServer* server = BLEDevice::createServer();
  server->setCallbacks(&serverCallbacks);
  BLEService* service = server->createService(SERVICE_UUID);
  telemetryCharacteristic = service->createCharacteristic(
      TELEMETRY_UUID, BLECharacteristic::PROPERTY_NOTIFY);
  telemetryCharacteristic->addDescriptor(new BLE2902());
  service->start();

  BLEAdvertisementData data;
  data.setFlags(ESP_BLE_ADV_FLAG_GEN_DISC | ESP_BLE_ADV_FLAG_BREDR_NOT_SPT);
  data.setCompleteServices(BLEUUID(SERVICE_UUID));

  BLEAdvertisementData scanResponse;
  scanResponse.setName(DEVICE_NAME);

  BLEAdvertising* advertising = BLEDevice::getAdvertising();
  advertising->setAdvertisementData(data);
  advertising->setScanResponseData(scanResponse);
  advertising->start();
}

void publishBleTelemetry(float distanceCm, bool systemEnabled, bool sensorReady,
                         int8_t zone, uint8_t motorPower) {
  if (!telemetryCharacteristic) return;

  uint16_t distanceMm = distanceCm < 0
      ? NO_DISTANCE
      : static_cast<uint16_t>(lroundf(distanceCm * 10.0f));
  uint8_t flags = (systemEnabled ? 0x01 : 0) | (sensorReady ? 0x02 : 0);

  // Distance (little-endian), status flags, signed zone, motor PWM.
  uint8_t packet[] = {
      static_cast<uint8_t>(distanceMm),
      static_cast<uint8_t>(distanceMm >> 8),
      flags,
      static_cast<uint8_t>(zone),
      motorPower,
  };
  telemetryCharacteristic->setValue(packet, sizeof(packet));
  telemetryCharacteristic->notify();
}
