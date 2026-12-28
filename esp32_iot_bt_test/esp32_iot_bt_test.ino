#include "BluetoothSerial.h"
#include <ArduinoJson.h>

#if !defined(CONFIG_BT_ENABLED) || !defined(CONFIG_BLUEDROID_ENABLED)
#error Bluetooth is not enabled! Please run `make menuconfig` to enable it
#endif

// Pin definitions
#define LED_BUTTON 2   // LED bawaan ESP32 (untuk widget Button)
#define LED_SLIDER 4   // LED eksternal (untuk widget Slider)
#define POT_PIN 34     // Potensiometer (input-only ADC1)

BluetoothSerial SerialBT;

bool ledButtonState = false;
int ledSliderValue = 0;
int potValue = 0;
int currentPin = 0;

unsigned long lastSensorSend = 0;
const unsigned long SENSOR_INTERVAL = 1000; // Kirim tiap 1 detik

void setup() {
  Serial.begin(115200);

  pinMode(LED_BUTTON, OUTPUT);
  pinMode(LED_SLIDER, OUTPUT);
  pinMode(POT_PIN, INPUT);

  digitalWrite(LED_BUTTON, LOW);
  analogWrite(LED_SLIDER, 0);

  SerialBT.begin("ESP32_IoT");
  SerialBT.setTimeout(20); // Timeout pendek biar loop tidak blocking lama
  Serial.println("Bluetooth Started! Device name: ESP32_IoT");
  Serial.println("Waiting for connection...");
}

void loop() {
  // Baca perintah per baris tanpa blocking lama (timeout 20ms)
  if (SerialBT.available()) {
    String data = SerialBT.readStringUntil('\n');
    data.trim();
    if (data.length() > 0) {
      handleCommand(data);
    }
  }

  // Update pembacaan potensiometer (rata-rata 8 sampel biar tidak jitter)
  long sum = 0;
  for (int i = 0; i < 8; i++) {
    sum += analogRead(POT_PIN);
  }
  potValue = sum / 8;

  if (millis() - lastSensorSend >= SENSOR_INTERVAL) {
    lastSensorSend = millis();
    sendSensorData();
  }
}

bool isNumeric(String str) {
  if (str.length() == 0) return false;
  for (unsigned int i = 0; i < str.length(); i++) {
    if (!isDigit(str.charAt(i))) return false;
  }
  return true;
}

void handleCommand(String cmd) {
  Serial.print("Received: ");
  Serial.println(cmd);

  // 1. Cek prefix pin terlebih dahulu: P2, P4, dst.
  if (cmd.startsWith("P") || cmd.startsWith("p")) {
    currentPin = cmd.substring(1).toInt();
    Serial.print("Pin set to: ");
    Serial.println(currentPin);
    return;
  }

  // 2. Cek JSON dulu sebelum parsing angka
  if (cmd.startsWith("{")) {
    handleJsonCommand(cmd);
    currentPin = 0;
    return;
  }

  // 3. Cek perintah angka murni (supaya teks acak tidak jadi 0)
  if (isNumeric(cmd)) {
    int val = cmd.toInt();

    if (currentPin == LED_SLIDER) {
      handleSliderCommand(val);
    } else if (currentPin == LED_BUTTON) {
      handleButtonCommand(val == 1);
    } else {
      // Fallback jika tidak pakai prefix P2/P4
      if (val == 0 || val == 1) {
        handleButtonCommand(val == 1);
      } else if (val <= 100) {
        handleSliderCommand(val);
      }
    }
  }

  currentPin = 0;
}

void handleButtonCommand(bool state) {
  ledButtonState = state;
  digitalWrite(LED_BUTTON, state ? HIGH : LOW);
  Serial.print("Button LED: ");
  Serial.println(state ? "ON" : "OFF");
}

void handleSliderCommand(int value) {
  value = constrain(value, 0, 100);
  int pwmValue = map(value, 0, 100, 0, 255); // Konversi 0-100 ke PWM 0-255

  ledSliderValue = value;
  analogWrite(LED_SLIDER, pwmValue);

  Serial.print("Slider LED: ");
  Serial.print(value);
  Serial.print("% (PWM: ");
  Serial.print(pwmValue);
  Serial.println(")");
}

void handleJsonCommand(String json) {
  StaticJsonDocument<200> doc; // Jika pakai ArduinoJson v7, ganti ke: JsonDocument doc;
  DeserializationError error = deserializeJson(doc, json);

  if (error) {
    Serial.print("JSON parse error: ");
    Serial.println(error.c_str());
    return;
  }

  if (doc.containsKey("state")) {
    String state = doc["state"].as<String>();
    state.toLowerCase();
    handleButtonCommand(state == "on" || state == "1" || state == "true");
  }

  if (doc.containsKey("value")) {
    int value = doc["value"].as<int>();
    handleSliderCommand(value);
  }
}

void sendSensorData() {
  StaticJsonDocument<200> doc; // Jika pakai ArduinoJson v7, ganti ke: JsonDocument doc;

  doc["value"] = map(potValue, 0, 4095, 0, 100);
  doc["raw"] = potValue;
  doc["voltage"] = round(((potValue / 4095.0) * 3.3) * 100.0) / 100.0;

  String output;
  serializeJson(doc, output);

  // Hanya kirim kalau masih ada client terhubung (hindari buffer BT penuh)
  if (SerialBT.hasClient()) {
    SerialBT.println(output);
  }

  Serial.print("Sent sensor: ");
  Serial.println(output);
}