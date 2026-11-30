#pragma once

#include <stdint.h>

void beginBleTelemetry();
void publishBleTelemetry(float distanceCm, bool systemEnabled, bool sensorReady,
                         int8_t zone, uint8_t motorPower);
