/*
 * IoTBridge WiFi Test - ESP32 Access Point Mode
 *
 * ESP32 membuat WiFi sendiri yang bisa diconnect dari HP
 * IP Address: 192.168.4.1 (default AP)
 *
 * Endpoint:
 * - GET  / - Test connection
 * - POST /control - Control commands (button/slider)
 * - GET  /sensor - Sensor data
 *
 * JSON Format:
 * Control: {"pin": 2, "state": "on"} atau {"pin": 5, "value": 128}
 * Sensor: {"value": 25.5}
 */

#ifdef ESP32
  #include <WiFi.h>
  #include <WebServer.h>
  #include <ESPmDNS.h>
#else
  #include <ESP8266WiFi.h>
  #include <ESP8266WebServer.h>
  #include <ESP8266mDNS.h>
  #define WebServer ESP8266WebServer
#endif

#include <ArduinoJson.h>

// Access Point credentials
const char* ap_ssid = "IoTBridge-ESP32";     // Nama WiFi yang muncul
const char* ap_password = "12345678";        // Password WiFi (min 8 karakter)
const char* mdns_hostname = "iotbridge";     // Hostname untuk mDNS

// Web server port
WebServer server(80);

// Pin configuration
const int LED_PIN = 2;  // Built-in LED
const int PWM_PIN = 5;  // PWM output untuk slider test

#ifdef ESP32
  const int SENSOR_PIN = 34; // Analog sensor untuk gauge/chart test
  const int PWM_FREQ = 5000;
  const int PWM_RESOLUTION = 8;
#endif

void setup() {
  Serial.begin(115200);
  Serial.println("\n\nIoTBridge WiFi Test - AP Mode");

  // Setup pins
  pinMode(LED_PIN, OUTPUT);
  digitalWrite(LED_PIN, LOW);

  // Setup PWM
  #ifdef ESP32
    ledcAttach(PWM_PIN, PWM_FREQ, PWM_RESOLUTION);
  #else
    analogWriteFreq(1000);
    pinMode(PWM_PIN, OUTPUT);
  #endif

  // Start Access Point
  Serial.println("Starting Access Point...");
  WiFi.softAP(ap_ssid, ap_password);

  IPAddress IP = WiFi.softAPIP();
  Serial.println("\n=================================");
  Serial.println("WiFi AP Started!");
  Serial.print("SSID: ");
  Serial.println(ap_ssid);
  Serial.print("Password: ");
  Serial.println(ap_password);
  Serial.print("IP Address: ");
  Serial.println(IP);
  Serial.println("=================================\n");

  // Setup routes
  server.on("/", HTTP_GET, handleRoot);
  server.on("/control", HTTP_POST, handleControl);
  server.on("/sensor", HTTP_GET, handleSensor);
  server.onNotFound(handleNotFound);

  // Start server
  server.begin();
  Serial.println("HTTP server started");
  Serial.println("Connect HP ke WiFi: " + String(ap_ssid));
  Serial.println("Lalu buka app, pilih WiFi mode, IP: " + IP.toString());
}

void loop() {
  server.handleClient();
  #ifdef ESP32
    MDNS.update();
  #endif
}

// Handler: GET / - Test connection
void handleRoot() {
  StaticJsonDocument<100> doc;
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

  // Handle pin number if specified
  int pin = doc["pin"] | -1;

  // Handle button command (state: on/off)
  if (doc.containsKey("state")) {
    String state = doc["state"].as<String>();
    bool isOn = (state == "on");

    if (pin == -1) pin = LED_PIN; // Default pin

    digitalWrite(pin, isOn ? HIGH : LOW);
    Serial.printf("Pin %d -> %s\n", pin, isOn ? "ON" : "OFF");

    server.send(200, "application/json", "{\"status\":\"ok\"}");
    return;
  }

  // Handle slider command (value: 0-255)
  if (doc.containsKey("value")) {
    int value = doc["value"];

    if (pin == -1) pin = PWM_PIN; // Default PWM pin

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

// Handler: GET /sensor - Sensor data
void handleSensor() {
  // Simulasi sensor dengan random value
  float value = random(0, 100) + (random(0, 100) / 100.0);

  // Atau baca analog (uncomment untuk pakai sensor):
  // #ifdef ESP32
  //   int rawValue = analogRead(SENSOR_PIN);
  //   float value = (rawValue / 4095.0) * 100.0;
  // #else
  //   int rawValue = analogRead(A0);
  //   float value = (rawValue / 1023.0) * 100.0;
  // #endif

  StaticJsonDocument<100> doc;
  doc["value"] = value;

  String response;
  serializeJson(doc, response);

  server.send(200, "application/json", response);
  Serial.printf("GET /sensor - Value: %.2f\n", value);
}

// Handler: Not Found
void handleNotFound() {
  server.send(404, "application/json", "{\"error\":\"Not found\"}");
}
