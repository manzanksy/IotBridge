/*
 * IoTBridge WiFi Test (Access Point Mode) - ESP32/ESP8266
 *
 * WiFi AP : ESP32_IoTBridge
 * Pass    : 12345678
 * IP      : 192.168.4.1
 *
 * Endpoint:
 * - GET  /        - Test connection
 * - POST /control - Control commands (button/slider)
 * - GET  /sensor  - Sensor data (Potensiometer)
 *
 * JSON Format:
 * Control: {"pin": 2, "state": "on"} atau {"pin": 5, "value": 128}
 * Sensor : {"value": 25.5}
 */

#ifdef ESP32
  #include <WiFi.h>
  #include <WebServer.h>
#else
  #include <ESP8266WiFi.h>
  #include <ESP8266WebServer.h>
  #define WebServer ESP8266WebServer
#endif

#include <ArduinoJson.h>

// Nama & password WiFi yang dipancarkan ESP32 (password minimal 8 karakter)
const char* ap_ssid = "ESP32_IoTBridge";
const char* ap_password = "";

// Web server port
WebServer server(80);

// Pin configuration
const int LED_PIN = 2;  // Built-in LED (Button)
const int PWM_PIN = 4;  // LED Slider (ubah ke 5 jika rangkaianmu di GPIO 5)

#ifdef ESP32
  const int SENSOR_PIN = 34; // Potensiometer (ADC1 input-only)
  const int PWM_FREQ = 5000;
  const int PWM_RESOLUTION = 8;
#endif

void setup() {
  Serial.begin(115200);
  Serial.println("\n\nIoTBridge WiFi AP Mode");

  // Setup pins
  pinMode(LED_PIN, OUTPUT);
  digitalWrite(LED_PIN, LOW);

  // Setup PWM
  #ifdef ESP32
    ledcAttach(PWM_PIN, PWM_FREQ, PWM_RESOLUTION);
    pinMode(SENSOR_PIN, INPUT);
  #else
    analogWriteFreq(1000);
    pinMode(PWM_PIN, OUTPUT);
  #endif

  // Aktifkan Access Point (memancarkan WiFi sendiri)
  WiFi.mode(WIFI_AP);
  WiFi.softAP(ap_ssid, ap_password);

  Serial.println("Access Point aktif!");
  Serial.print("WiFi Name : ");
  Serial.println(ap_ssid);
  Serial.print("Password  : ");
  Serial.println(ap_password);
  Serial.print("IP Address: ");
  Serial.println(WiFi.softAPIP()); // Default: 192.168.4.1

  // Setup routes
  server.on("/", HTTP_GET, handleRoot);
  server.on("/control", HTTP_POST, handleControl);
  server.on("/sensor", HTTP_GET, handleSensor);
  server.onNotFound(handleNotFound);

  // Start server
  server.begin();
  Serial.println("HTTP server started");
}

void loop() {
  server.handleClient();
}

// Handler: GET / - Test connection
void handleRoot() {
  StaticJsonDocument<120> doc;
  doc["status"] = "ok";
  doc["device"] = "IoTBridge Test";
  doc["ip"] = WiFi.softAPIP().toString();

  String response;
  serializeJson(doc, response);

  server.send(200, "application/json", response);
  Serial.println("GET / - Connection test");
}

// Handler: POST /control - Control commands
void handleControl() {
  if (!server.hasArg("plain")) {
    server.send(400, "application/json", "{\"error\":\"No body\"}");
    return;
  }

  String body = server.arg("plain");
  Serial.println("POST /control - Body: " + body);

  StaticJsonDocument<200> doc;
  DeserializationError error = deserializeJson(doc, body);

  if (error) {
    server.send(400, "application/json", "{\"error\":\"Invalid JSON\"}");
    return;
  }

  int pin = doc["pin"] | -1;

  // Handle button command (state: on/off)
  if (doc.containsKey("state")) {
    String state = doc["state"].as<String>();
    state.toLowerCase();
    bool isOn = (state == "on" || state == "1" || state == "true");

    if (pin == -1) pin = LED_PIN;

    digitalWrite(pin, isOn ? HIGH : LOW);
    Serial.printf("Pin %d -> %s\n", pin, isOn ? "ON" : "OFF");

    server.send(200, "application/json", "{\"status\":\"ok\"}");
    return;
  }

  // Handle slider command (value: 0-255)
  if (doc.containsKey("value")) {
    int value = constrain(doc["value"].as<int>(), 0, 255);

    if (pin == -1) pin = PWM_PIN;

    #ifdef ESP32
      ledcWrite(PWM_PIN, value);
    #else
      analogWrite(pin, value);
    #endif

    Serial.printf("PWM Pin %d -> %d\n", pin, value);

    server.send(200, "application/json", "{\"status\":\"ok\"}");
    return;
  }

  server.send(400, "application/json", "{\"error\":\"Unknown command\"}");
}

// Handler: GET /sensor - Sensor data dari potensiometer (0 - 100%)
void handleSensor() {
  #ifdef ESP32
    long sum = 0;
    for (int i = 0; i < 8; i++) {
      sum += analogRead(SENSOR_PIN);
    }
    int rawValue = sum / 8;
    float value = (rawValue / 4095.0) * 100.0;
  #else
    int rawValue = analogRead(A0);
    float value = (rawValue / 1023.0) * 100.0;
  #endif

  StaticJsonDocument<120> doc;
  doc["value"] = round(value * 100.0) / 100.0;

  String response;
  serializeJson(doc, response);

  server.send(200, "application/json", response);
  Serial.printf("GET /sensor - Value: %.2f\n", value);
}

// Handler: Not Found
void handleNotFound() {
  server.send(404, "application/json", "{\"error\":\"Not found\"}");
}