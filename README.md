# IoTBridge

Aplikasi Flutter untuk kontrol & monitor ESP32 via **WiFi** atau **Bluetooth (BLE / Classic BT)**.

Widget tersedia: **Button**, **Slider**, **Gauge**, **Chart** — bisa drag & drop untuk atur urutan.

## Hardware Test

| Komponen | Pin ESP32 | Keterangan |
|---|---|---|
| LED1 | GPIO 2 | Widget Button (ON/OFF) |
| LED2 | GPIO 5 | Widget Slider (PWM 0-255) |
| Sensor Analog | GPIO 34 | Gauge & Chart (ADC 0-4095) |

**Code Arduino:**
- WiFi AP Mode: `arduino/wifi_test_ap/wifi_test_ap.ino` - ESP32 jadi Access Point (SSID: `IoTBridge-ESP32`, IP: `192.168.4.1`)
- WiFi Station Mode: `arduino/wifi_test/wifi_test.ino` - ESP32 connect ke WiFi rumah
- Bluetooth Classic: `esp32_iot_bt_test/esp32_iot_bt_test.ino` (device name: `ESP32_IoT`)

## Format Data

**Control Endpoint (Button/Slider)**
- WiFi: `POST /control` 
  - Button: `{"pin": 2, "state": "on"}` / `{"state": "off"}`
  - Slider: `{"pin": 5, "value": 0-255}`
- Classic BT: `P2\n` lalu `1\n` / `0\n` (atau custom command)

**Sensor Endpoint (Gauge/Chart)**
- WiFi: `GET /sensor` → `{"value": 42.5}` (nilai 0-100)
- Classic BT: ESP32 kirim JSON `{"value":...}` tiap 1 detik otomatis

## Perubahan yang Dikerjakan

### WiFi Connection & Auto-Detect Endpoint
- **Manual IP Input**: Kolom input IP address + port langsung di halaman WiFi (tidak perlu scan)
  - Default IP: `192.168.4.1`, Port: `80` (untuk ESP32 AP mode)
  - User bisa edit IP dan port sebelum connect
- **Auto-Detect Endpoint**: App otomatis deteksi endpoint saat connect WiFi
  - Coba endpoint umum: `/control`, `/api/control`, `/led`, `/device` untuk control
  - Coba endpoint umum: `/sensor`, `/api/sensor`, `/data`, `/read` untuk monitoring
  - Simpan endpoint yang berhasil response
  - Widget otomatis pakai endpoint yang terdeteksi:
    - Button/Slider → `controlEndpoint` (default `/control`) + POST
    - Gauge/Chart → `sensorEndpoint` (default `/sensor`) + GET
- **Auto-Fill Widget Config**: Endpoint dan HTTP Method otomatis terisi berdasarkan tipe widget
  - User tidak perlu isi manual kolom HTTP Endpoint dan HTTP Method
  - Ganti tipe widget → endpoint auto-update (Button→`/control` POST, Gauge→`/sensor` GET)

### Kode ESP32
- **WiFi AP Mode** (`wifi_test_ap.ino`): ESP32 jadi WiFi Access Point
  - SSID: `IoTBridge-ESP32`, Password: `12345678`
  - IP Address: `192.168.4.1` (default AP)
  - Endpoint: `GET /` (test), `POST /control`, `GET /sensor`
- **WiFi Station Mode** (`wifi_test.ino`): ESP32 connect ke WiFi existing
- **Compatibility**: Support ESP32 dan ESP8266 dengan conditional compile `#ifdef ESP32`
- Kode Bluetooth Classic (`esp32_iot_bt_test.ino`): kirim sensor JSON tiap 1 detik, terima command dengan prefix pin `P2`/`P4`
- ESP32 hardening:
  - `SerialBT.setTimeout(20)` agar read tidak blocking lama
  - Sensor hanya dikirim jika `SerialBT.hasClient()` cegah buffer BT penuh

### Fitur & UI
- **Animasi Icon FAB Menu**: Icon delete/edit/tambah dengan animasi pressed
  - Background dan border berubah warna saat ditekan (merah untuk delete, ungu untuk edit/tambah)
  - Transisi smooth 150ms dengan `AnimatedContainer`
- **Gauge & Chart Classic BT**: tambah `_startClassicBTMonitoring` di `DataProvider` (subscribe `classicBTService.dataStream`, parse JSON)
- **Button Widget**: redesign — icon kecil + nama di atas, tombol besar ON/OFF di tengah; warna & layout disamakan dengan widget lain
- **Menu FAB** (icon garis 3 di kanan bawah):
  - Ganti dari bottom sheet → menu icon bulat floating di atas FAB
  - Icon: Tambah (+), Edit, Hapus
  - Animasi slide fade muncul satu per satu dari bawah ke atas
  - Icon morph hamburger ↔ X pakai `AnimatedIcon(AnimatedIcons.menu_close)` + `AnimationController`
  - Reset state menu saat navigasi ke Add/Edit/Delete (icon tidak stuck X)
  - FAB size 48px sama dengan icon menu, icon center di bulatan
  - Warna icon: ungu (Tambah/Edit), merah (Hapus)
- **Hapus long press menu** widget; widget tetap bisa di-drag
- **State disconnected**:
  - Slider terkunci (`AbsorbPointer`) + redup saat tidak ada koneksi
  - Button, Gauge, Chart: nama widget & icon abu-abu + opacity 0.5 saat tidak ada koneksi
  - Semua widget disabled saat tidak koneksi (WiFi maupun Bluetooth)
- **Connectivity / Classic BT**:
  - Deteksi koneksi putus (`connectionStateStream`) + auto-reconnect Classic BT di `ConnectionProvider`
  - Auto-reconnect tidak jalan setelah manual disconnect (clear `_lastConfig` + delay `_manualDisconnect` flag 2 detik)
  - Stop BLE scan sebelum connect Classic BT
  - Tambah `BLEService.stopScan()`
  - Pesan error di-humanize ke bahasa Indonesia (contoh: "Bluetooth belum dinyalakan")
- **Bahasa Indonesia**: semua teks UI (menu, dialog, label, tombol, error, empty state) diubah ke bahasa Indonesia; kecuali nama app "IoTBridge", "IoT Controller", nama tipe widget (Button/Slider/Gauge/Chart), dan istilah teknis (HTTP Endpoint, UUID)
- **Perbaikan visual**:
  - Placeholder putih saat drag widget dihilangkan dengan `dragWidgetBuilder`
  - AppBar tidak berubah ungu saat scroll → `scrolledUnderElevation: 0` + `surfaceTintColor: Colors.transparent`
  - Chart empty text → "Belum ada data"

### Bug Fixes
- **Widget dispose crash**: Wrap `context.read<DataProvider>()` di `dispose()` dengan try-catch untuk Gauge dan Chart widget
- **WiFi scan mDNS error**: Ignore mDNS error (network unreachable) di WiFi scan, tidak crash app

## Cara Run

```bash
flutter pub get
flutter run --release
```

**Setup ESP32:**
1. Arduino IDE: install library **ArduinoJson**
2. Upload `arduino/wifi_test_ap/wifi_test_ap.ino` ke ESP32
3. ESP32 buat WiFi AP: `IoTBridge-ESP32` (password: `12345678`)
4. Connect HP ke WiFi ESP32
5. Buka app IoTBridge → WiFi mode → masukkan IP `192.168.4.1` → Sambungkan
6. Tambah widget (Button/Slider/Gauge/Chart) - endpoint auto-terisi
7. Test control dan monitoring
