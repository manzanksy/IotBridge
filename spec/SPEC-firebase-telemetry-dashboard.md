# Spec: Cloud Telemetry Firebase & Web Dashboard — V1

Status: proposed
Tanggal: 2026-12-27 (revisi: auth dihapus, akses Firestore publik; revisi sebelumnya 2026-12-25 dengan Auth)
Menggantikan: `spec/SPEC-cloud-telemetry.md` (Supabase, belum diimplementasi)

## Objective

Menyimpan data semua widget sensor dari app IoTBridge (dan ESP32 langsung) ke database cloud Firebase Firestore, lalu menampilkannya di web dashboard yang di-deploy gratis ke GitHub Pages. Data dikirim dengan interval 5 menit. Tanpa login/auth — dashboard bisa langsung dibuka.

**User**:
- Mahasiswa (pemilik alat): jalankan ESP32 + app, data sensor otomatis masuk Firestore.
- Dosen/penguji: buka URL web dashboard, lihat data sensor terbaru dan histori tanpa login.

**User Stories**:
1. Mahasiswa mengisi konfigurasi Firebase (Project ID + Web API key) di app; semua nilai widget sensor (single dan dual) dikirim ke Firestore tiap 5 menit.
2. ESP32 (WiFi station mode) bisa POST data sensor langsung ke Firestore tanpa app menyala.
3. Data yang gagal dikirim saat offline tidak hilang: disimpan di outbox lokal dan dikirim ulang saat ada jaringan.
4. Dosen membuka URL GitHub Pages, langsung melihat kartu nilai terbaru, grafik per sensor, dan tabel histori dengan filter waktu dan sensor.

**Acceptance Criteria**:
- Semua widget sensor (tipe single `{"value": x}` dan dual `{"temperature": t, "humidity": h}`) dari jalur WiFi, BLE, dan Classic BT tersimpan ke koleksi Firestore `sensor_readings` dengan `source = 'app'`.
- Pengiriman app ke Firestore berjalan per interval 5 menit; data terakhir tiap widget yang dikirim (hanya widget yang punya data baru pada interval itu).
- ESP32 WiFi station mode bisa menulis langsung ke `sensor_readings` dengan `source = 'esp32'` (REST + API key, tanpa login).
- Data dobel (device + widget + recorded_at sama) tidak menambah dokumen ganda.
- Data offline (jaringan mati) tetap tersimpan lokal dan terkirim ulang otomatis setelah online.
- Web dashboard bisa dibaca langsung tanpa login. Firestore rules: `read` publik, `create` publik dengan validasi field, `update`/`delete` ditolak.
- Web menampilkan: kartu nilai terbaru per sensor (update realtime), grafik line per sensor (Chart.js), tabel histori dengan filter waktu + sensor dan pagination.
- Data lokal sqflite di app tetap berjalan seperti sekarang (tidak diganti).
- Web dashboard bisa diakses di `https://<username>.github.io/<repo>/`.

## Tech Stack

- **Backend/DB**: Firebase Firestore (Spark/free tier) — NoSQL + realtime listener. Mode publik (rules terbuka untuk read + create tervalidasi).
- **Auth**: tidak ada. Tidak ada Firebase Auth, tidak ada halaman login, tidak ada token.
- **Hosting web**: GitHub Pages (static site). Tidak ada server backend; akses data langsung dari browser ke Firestore Web SDK.
- **Web dashboard**: HTML + CSS + JS vanilla, Firebase JS SDK v10+ (CDN ES module, hanya Firestore), Chart.js untuk grafik.
- **App Flutter**: pakai dependency yang sudah ada (`http`, `shared_preferences`, `sqflite`). Tidak ada dependency baru — REST API Firestore dipanggil dengan `http`, API key lewat query `?key=API_KEY`.
- **ESP32**: `WiFiClientSecure` (bawaan core ESP32), `HTTPClient`, `ArduinoJson`. Firestore REST API dengan `?key=API_KEY`.

## Commands

```bash
# App Flutter (tetap sama)
flutter pub get
flutter run
flutter test
flutter analyze

# Web dashboard — preview lokal
npx serve web-dashboard
# atau
python -m http.server 8000 --directory web-dashboard

# Deploy web dashboard: push ke branch main, GitHub Actions (pages.yml) publish web-dashboard/ ke Pages

# ESP32: upload arduino/esp32_firestore/esp32_firestore.ino via Arduino IDE
```

## Project Structure

```
lib/
├── models/
│   └── cloud_reading.dart          → Payload dokumen Firestore (toJson)
├── services/
│   ├── firebase_config_service.dart → Simpan/load Project ID, Web API key, interval (SharedPreferences)
│   ├── cloud_sync_service.dart      → Outbox, batched commit Firestore REST (?key=API_KEY)
│   └── database_service.dart        → Migrasi sqflite v2: kolom synced + penyimpanan dual sensor
└── providers/
    └── data_provider.dart           → Enqueue ke outbox setelah data masuk (single + dual)

web-dashboard/
├── index.html                      → Dashboard (kartu realtime, chart, tabel)
├── js/
│   ├── config.js                   → Firebase config publik (apiKey, projectId) + catatan setup
│   └── dashboard.js                → Listener Firestore, filter, render chart/tabel, pagination
└── css/style.css

firestore/
└── firestore.rules                 → Security rules (read/create publik tervalidasi, update/delete ditolak)

arduino/
└── esp32_firestore/
    ├── esp32_firestore.ino         → ESP32 station mode, NTP, POST Firestore tiap 5 menit
    └── secrets.h.example           → Template SSID/pass WiFi + Project ID/API key (secrets.h masuk .gitignore)

.github/workflows/
└── pages.yml                       → Deploy web-dashboard/ ke GitHub Pages

docs/
└── setup-firebase.md               → Langkah setup Firebase (project, Firestore, rules, config.js, deploy)
```

## Data Model (Firestore)

Koleksi: `sensor_readings` (satu dokumen = satu pembacaan satu widget).

| Field         | Tipe            | Keterangan |
|---------------|-----------------|------------|
| `device_id`   | string          | Nama device (`ESP32_IoT` / nama koneksi di app, fallback `'unknown'`) |
| `widget_id`   | string          | Id widget di app, atau `'dht'`/`'potensio'` di ESP32 |
| `widget_name` | string          | Label tampilan (nama widget di app) |
| `value`       | number          | Nilai utama (single) atau nilai pertama dual (suhu) |
| `value2`      | number/null     | Nilai kedua untuk dual sensor (kelembapan) |
| `unit`        | string/null     | Satuan nilai utama (°C, %) |
| `unit2`       | string/null     | Satuan nilai kedua |
| `label1`      | string/null     | Label nilai pertama dual (mis. "Suhu") |
| `label2`      | string/null     | Label nilai kedua dual (mis. "Kelembapan") |
| `source`      | string          | `'app'` atau `'esp32'` |
| `recorded_at` | timestamp       | Waktu baca sensor (DateTime.now() di app / NTP UTC di ESP32) |
| `created_at`  | timestamp       | Server timestamp (`REQUEST_TIME` di REST) |

**Dedup**: `doc_id` deterministik = `{source}_{device_id}_{widget_id}_{recorded_at_unix_ms}`; penulisan pakai `POST .../documents/sensor_readings?documentId=<docId>` dengan precondition `exists: false`; konflik 409 dianggap sukses (sudah ada).

**Security Rules** (`firestore/firestore.rules`):

```
rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {
    match /sensor_readings/{doc} {
      allow read: if true;
      allow create: if request.resource.data.source in ['app', 'esp32']
        && request.resource.data.recorded_at is timestamp
        && request.resource.data.device_id is string
        && request.resource.data.widget_id is string
        && request.resource.data.widget_name is string
        && request.resource.data.value is number;
      allow update, delete: if false;
    }
  }
}
```

- Tidak ada Auth, tidak ada user/admin di Firebase Console.
- Web: Firestore read live via `onSnapshot` (realtime) tanpa login.
- App dan ESP32: panggil Firestore REST dengan query `?key=<Web API key>`; tanpa header Authorization.
- **Konsekuensi keamanan yang diterima**: siapa pun yang tahu projectId + API key (dan API key memang tampil di `web-dashboard/js/config.js` yang publik) bisa membaca `sensor_readings` dan menambah dokumen yang lolos validasi create. Mitigasi: update/delete ditolak rules, create dibatasi `source` + field wajib + `recorded_at` harus timestamp, docId deterministik (tidak bisa overwrite). Jangan simpan data sensitif. Opsi V2: App Check / auth dikembalikan.

## Code Style

```dart
// lib/services/cloud_sync_service.dart
class CloudSyncService {
  CloudSyncService({
    required http.Client client,
    required String projectId,
    required String apiKey,
  })  : _client = client,
        _projectId = projectId,
        _apiKey = apiKey;

  /// Kirim satu batch reading ke Firestore REST (commit). Return jumlah terkirim.
  Future<int> uploadBatch(List<CloudReading> readings) async {
    final response = await _client.post(
      Uri.parse(
        'https://firestore.googleapis.com/v1/projects/$_projectId/databases/(default)/documents:commit?key=$_apiKey',
      ),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'writes': readings.map(_toWrite).toList()}),
    );
    if (response.statusCode >= 400) {
      throw CloudSyncException('Upload gagal: ${response.statusCode}');
    }
    return readings.length;
  }
}
```

Konvensi: nama field Firestore snake_case, field Dart camelCase; semua error jaringan dibungkus exception berpesan bahasa Indonesia; service tidak melempar ke UI tanpa ditangkap di provider; tidak ada dependency baru di `pubspec.yaml`.

## Testing Strategy

- **Flutter unit test** (`test/unit/services/cloud_sync_service_test.dart`) dengan `MockClient`: upload sukses (URL berisi `?key=`), HTTP 4xx/409 (dedup dianggap sukses), HTTP 5xx, offline (exception) → data tetap di outbox, retry berhasil, batch >500 dipecah.
- **Flutter unit test** migrasi sqflite v1 → v2: kolom `synced` ada, data lama `synced = 0`; penyimpanan dual sensor lokal.
- **Manual test Firebase**: publish rules; POST tanpa `key` ditolak; POST dengan `key` + field valid sukses; POST `source` liar / tanpa `recorded_at` timestamp ditolak; update/delete ditolak; GET publik sukses.
- **Manual test web**: buka URL langsung tampil dashboard tanpa login, data baru muncul realtime < 3 detik, filter waktu + sensor bekerja, pagination bekerja, tampil rapi di lebar 360px.
- **Manual test ESP32**: serial monitor log tulis status 200/201; dokumen muncul dengan `source = 'esp32'`; matikan WiFi → ESP32 retry saat online; NTP gagal → skip kirim.
- **Manual dedup**: app dan ESP32 kirim reading dengan `recorded_at` sama → hanya 1 dokumen.

## Boundaries

- **Always do**:
  - Jangan commit `secrets.h` (SSID/password WiFi + API key ESP32); `secrets.h.example` tanpa nilai asli.
  - Web API key & config Firebase boleh ada di `config.js` (memang publik); jangan taruh service account key atau token di kode/repo.
  - Security rules terpasang sebelum web di-deploy; rules wajib memvalidasi create dan menolak update/delete.
  - Validasi input di ESP32 (nilai NaN/gagal baca sensor tidak dikirim).
  - Batasi outbox lokal (maks 5000 baris belum terkirim, buang yang paling lama).
  - `flutter analyze` + `flutter test` sebelum selesai.
- **Ask first**:
  - Mengubah struktur dokumen/koleksi Firestore setelah data masuk.
  - Menambah dependency baru ke `pubspec.yaml`.
  - Mengubah alur koneksi BLE/Classic BT/WiFi yang sudah ada.
- **Never do**:
  - Menambah/mengembalikan auth tanpa persetujuan user (V1 sengaja tanpa auth).
  - Membuka rules `allow update`, `allow delete`, atau `allow create` tanpa validasi field.
  - Hardcode service account key di source.
  - Kirim data sensor ke cloud tanpa user mengisi konfigurasi Firebase di app.
  - Menghapus data lokal sqflite setelah upload sukses (lokal tetap sumber utama app).
  - Deploy ke GitHub Pages sebelum rules & cache sudah benar.

## Success Criteria

1. **Ingest app**: data sensor single + dual dari WiFi, BLE, dan Classic BT masuk ke `sensor_readings` dengan `source = 'app'`, mengikuti interval 5 menit (hanya widget yang ada data baru yang dikirim).
2. **Ingest ESP32**: sketch `esp32_firestore.ino` connect WiFi, sync NTP, lalu kirim minimal 1 reading tiap 5 menit dengan `source = 'esp32'` tanpa login.
3. **Offline resilience**: dengan jaringan dimatikan, data tetap tersimpan lokal dan di outbox; setelah online, terkirim otomatis tanpa aksi user.
4. **Dedup**: reading dobel (source + device + widget + recorded_at sama) tidak menambah dokumen.
5. **Akses publik**: web `index.html` langsung menampilkan dashboard tanpa login; Firestore rules mengizinkan baca publik dan create tervalidasi, menolak update/delete.
6. **Web dashboard**:
   - Kartu nilai terbaru per sensor update otomatis (realtime) tanpa refresh.
   - Grafik line menampilkan data sesuai rentang waktu (default 1 jam terakhir; opsi 1h/6h/24h/7d).
   - Tabel histori menampilkan kolom waktu, device, sensor, nilai, unit, source, dengan filter sensor + rentang waktu dan pagination 50 baris/halaman.
   - Tampil rapi di layar HP (lebar 360px).
7. **Deploy**: web dashboard dapat diakses di `https://<user>.github.io/<repo>/` setelah push ke `main`.
8. **Docs**: `docs/setup-firebase.md` berisi langkah setup Firebase (project, Firestore, rules, isi `config.js`), setup ESP32, dan deploy Pages.

## Out of Scope (Deferred)

- Auth/login (Firebase Auth, App Check, multi-user) — V1 sengaja tanpa auth; V2 opsional.
- Export CSV/PDF dari web — ditunda.
- Alert/notifikasi (suhu > threshold kirim email/Telegram) — ditunda.
- Downsampling/retensi data lama — ditunda; V2 tambah retensi (Firestore TTL).
- Realtime di app Flutter dari cloud — app tetap baca langsung dari ESP32.
- Device management UI (daftar device, provisioning WiFi) — ditunda.
- ESP8266 support — V1 ESP32 saja.
- HTTPS certificate pinning di ESP32 — V1 pakai `setInsecure()`.

## Assumptions

1. **Interval 5 menit**: app punya buffer per widget; tiap 5 menit hanya nilai terakhir widget yang punya data baru dikirim (bukan semua data tiap detik). Data mentah per detik tetap di sqflite lokal.
2. **Firebase project milik mahasiswa** dibuat manual di Firebase Console; Web API key + projectId diisi di app (Settings) dan `web-dashboard/js/config.js`.
3. **Dua jalur ingest**: app (single + dual via WiFi/BLE/Classic BT) dan ESP32 (langsung via WiFi station mode). Dedup lewat doc_id deterministik.
4. **Dual sensor (DHT)** saat ini belum disimpan lokal; spec ini menambah penyimpanan lokal + cloud dual sensor sebagai satu dokumen (`value` = suhu, `value2` = kelembapan).
5. **`device_id`**: app pakai nama device koneksi (`connectedDeviceName`, fallback `'unknown'`); ESP32 pakai konstanta `"ESP32_IoT"` (sama dengan BT_NAME) supaya dedup antar jalur bisa jalan.
6. **Web static**: GitHub Pages hanya hosting file statis; Firebase yang jadi backend (DB, realtime). Tidak ada server Node/Express.
7. **Tanpa auth**: tidak ada login di web, tidak ada anonymous sign-in di app/ESP32. Keamanan sepenuhnya di Firestore rules (read publik, create tervalidasi, update/delete ditolak).
8. **Timestamp**: app pakai `DateTime.now().toUtc()`; ESP32 sync NTP dan kirim UTC; jika NTP gagal, ESP32 skip kirim sampai NTP sync.
9. **Dokumen Firestore** dibuat per pembacaan, bukan subcollection per device; semua di koleksi flat `sensor_readings` dengan field `device_id`/`widget_id` supaya query web sederhana.

## Open Questions

1. **Mock/test untuk Firebase REST**: unit test pakai `MockClient` (tanpa Firebase emulator). Perlu emulator? → Default: tidak, cukup manual test di project Firebase asli/buat project khusus dev.
2. **Batas ukuran batch commit Firestore**: REST commit maks 500 writes; batch >500 dipecah.
