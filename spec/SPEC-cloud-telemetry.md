# Spec: Cloud Telemetry & Web Dashboard — V1

Status: superseded (diganti `spec/SPEC-firebase-telemetry-dashboard.md` — pindah dari Supabase ke Firebase)

## Objective

Menyimpan data sensor dari ESP32 ke database cloud dan menampilkannya lewat web dashboard yang bisa diakses dosen dari mana saja.

Saat ini data sensor hanya tersimpan lokal di sqflite HP (dan data dual sensor/DHT belum disimpan sama sekali). Tidak ada jalur keluar dari HP/ESP32 ke server, dan tidak ada tampilan web.

**User**:
- Mahasiswa (pemilik alat): jalankan ESP32 + app, data otomatis masuk cloud.
- Dosen/penguji: buka URL web, login, lihat data sensor realtime, grafik, dan tabel histori.

**User Stories**:
1. Mahasiswa set Supabase URL + anon key di app; setiap data sensor yang masuk (WiFi, BLE, Classic BT) ikut dikirim ke Supabase.
2. ESP32 (WiFi station mode) bisa POST data sensor langsung ke Supabase tanpa app menyala.
3. Dosen buka web dashboard, login dengan email/password, lihat nilai sensor terbaru update realtime.
4. Dosen pilih rentang waktu dan sensor, lihat grafik line + tabel histori.
5. Data yang gagal dikirim (offline) tidak hilang: app kirim ulang saat ada koneksi.

**Acceptance Criteria**:
- Data single sensor (`{"value": x}`) dan dual sensor (`{"temperature": t, "humidity": h}`) dari app tersimpan di tabel `sensor_readings` Supabase, ditandai `source = 'app'`.
- ESP32 WiFi station mode mengirim data ke tabel yang sama, ditandai `source = 'esp32'`.
- Data dobel (timestamp + device + widget sama) tidak tercatat dua kali.
- Web dashboard hanya bisa dibaca setelah login (Supabase Auth email/password).
- Web menampilkan: kartu nilai terbaru (realtime), grafik line per sensor, tabel histori dengan filter waktu + sensor.
- Data lokal sqflite di app tetap jalan seperti sekarang (tidak diganti).

## Tech Stack

- **Backend/DB**: Supabase free tier — Postgres + PostgREST + Realtime + Auth.
- **Hosting web**: GitHub Pages (static site). GitHub Pages tidak bisa jalankan server; semua akses data lewat Supabase JS SDK (`@supabase/supabase-js` v2, CDN).
- **Web dashboard**: HTML + CSS + JS vanilla, Chart.js untuk grafik.
- **App Flutter**: `http` 1.2+ (sudah ada di pubspec), `shared_preferences` (sudah ada). Tidak ada dependency baru.
- **ESP32**: library `WiFiClientSecure` (bawaan core ESP32), `ArduinoJson` (sudah dipakai), `DHT sensor library` jika pakai DHT.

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

# Deploy web dashboard: push ke branch main, GitHub Actions workflow publish ke Pages
# (Settings → Pages → Source: GitHub Actions)

# ESP32: upload arduino/wifi_test_cloud/wifi_test_cloud.ino via Arduino IDE
```

## Project Structure

```
lib/
├── models/
│   └── cloud_reading.dart          → Payload baris sensor_readings (toJson)
├── services/
│   ├── cloud_sync_service.dart     → Outbox + upload batch ke Supabase REST
│   └── database_service.dart       → Migrasi v2: kolom synced di sensor_data
└── providers/
    └── data_provider.dart          → Panggil cloudSync enqueue setelah insert lokal

web-dashboard/
├── index.html                      → Halaman login
├── dashboard.html                  → Dashboard (realtime + chart + tabel)
├── js/
│   ├── config.js                   → SUPABASE_URL, SUPABASE_ANON_KEY (public anon key)
│   ├── auth.js                     → Login, logout, guard halaman
│   └── dashboard.js                → Query, realtime subscribe, render chart/tabel
└── css/style.css

supabase/
└── schema.sql                      → Tabel sensor_readings + index + RLS policy

arduino/
└── wifi_test_cloud/
    ├── wifi_test_cloud.ino         → ESP32 station mode, NTP, POST ke Supabase
    └── secrets.h.example           → Template SSID/pass/URL/anon key (secrets.h di-.gitignore)

.github/workflows/
└── pages.yml                       → Deploy web-dashboard/ ke GitHub Pages
```

## Data Model (Supabase)

```sql
create table sensor_readings (
  id          bigint generated always as identity primary key,
  device_id   text        not null,          -- ESP32 MAC / nama device ("ESP32_IoT")
  widget_id   text        not null,          -- widget id di app, atau nama sensor di ESP32 ("sensor1", "dht")
  widget_name text,                          -- label tampilan di web ("Suhu", "Kelembapan")
  value       double precision not null,
  value2      double precision,              -- nilai kedua untuk dual sensor (humidity)
  unit        text,
  unit2       text,
  source      text        not null check (source in ('app','esp32')),
  recorded_at timestamptz not null,          -- waktu baca sensor (NTP di ESP32 / DateTime.now di app)
  created_at  timestamptz not null default now(),
  unique (device_id, widget_id, recorded_at)
);

create index idx_readings_device_time on sensor_readings (device_id, recorded_at desc);
create index idx_readings_widget_time on sensor_readings (widget_id, recorded_at desc);
```

- **RLS aktif**:
  - `insert` diizinkan untuk role `anon` (dipakai app + ESP32 dengan anon key).
  - `select` hanya untuk role `authenticated` (web setelah login).
  - `update`/`delete`: tidak ada untuk anon.
- **Dedup**: upload pakai header `Prefer: resolution=ignore-duplicates`; konflik di unique key diabaikan.
- **Realtime**: aktifkan `sensor_readings` di publication `supabase_realtime`.
- **Auth**: Supabase Auth email/password, user dosen dibuat manual di dashboard Supabase (tidak ada register di web).

## Code Style

```dart
// lib/services/cloud_sync_service.dart
class CloudSyncService {
  CloudSyncService({
    required http.Client client,
    required String supabaseUrl,
    required String anonKey,
  })  : _client = client,
        _supabaseUrl = supabaseUrl,
        _anonKey = anonKey;

  /// Kirim batch reading ke Supabase. Return jumlah yang terkirim.
  Future<int> uploadBatch(List<CloudReading> readings) async {
    final response = await _client.post(
      Uri.parse('$_supabaseUrl/rest/v1/sensor_readings'),
      headers: {
        'apikey': _anonKey,
        'Authorization': 'Bearer $_anonKey',
        'Content-Type': 'application/json',
        'Prefer': 'resolution=ignore-duplicates,return=minimal',
      },
      body: jsonEncode(readings.map((r) => r.toJson()).toList()),
    );
    if (response.statusCode >= 400) {
      throw CloudSyncException('Upload gagal: ${response.statusCode}');
    }
    return readings.length;
  }
}
```

Konvensi: nama field JSON Supabase snake_case, field Dart camelCase; semua error jaringan dibungkus exception dengan pesan bahasa Indonesia; service tidak pernah melempar ke UI tanpa ditangkap di provider.

## Testing Strategy

- **Flutter unit test** (`test/unit/services/cloud_sync_service_test.dart`): pakai `MockClient` — sukses upload, HTTP 4xx/5xx, offline (exception) → data tetap di outbox, retry berhasil, batch >100 dipecah.
- **Flutter unit test** migrasi sqflite: buka DB v1 → migrate ke v2 → kolom `synced` ada, data lama `synced = 0`.
- **Manual test Supabase**: insert via curl dengan anon key berhasil; select via anon key ditolak (RLS); select setelah login web berhasil.
- **Manual test web**: login salah ditolak, login benar masuk dashboard, data baru muncul realtime < 3 detik, filter waktu + sensor bekerja.
- **Manual test ESP32**: serial monitor log POST status 201, baris muncul di tabel dengan `source = 'esp32'`; matikan WiFi → data tidak hilang di app, terkirim setelah online lagi.
- **Manual dedup**: app dan ESP32 kirim reading dengan `recorded_at` sama → hanya 1 baris.

## Boundaries

- **Always do**:
  - Jangan commit `secrets.h`, anon key tetap anon key (boleh public), tapi service_role key TIDAK boleh ada di app/web/ESP32.
  - RLS aktif di `sensor_readings` sebelum web di-deploy.
  - Validasi input di ESP32 (nilai NaN/gagal baca sensor tidak dikirim).
  - Batasi outbox lokal (misal maks 5000 baris belum terkirim, buang yang paling lama).
  - `flutter analyze` + `flutter test` sebelum selesai.
- **Ask first**:
  - Mengubah skema tabel setelah data masuk.
  - Menambah dependency baru ke `pubspec.yaml`.
  - Mengubah alur koneksi BLE/Classic BT/WiFi yang sudah ada.
  - Menambah user/auth selain user dosen.
- **Never do**:
  - Hardcode service_role key atau password Supabase di source.
  - Kirim data sensor ke cloud tanpa user mengaktifkan / mengisi konfigurasi sync.
  - Menghapus data lokal sqflite setelah upload sukses (lokal tetap sumber utama app).
  - Menonaktifkan RLS demi memudahkan demo.

## Success Criteria

1. **Ingest app**: data sensor WiFi, BLE, dan Classic BT (single + dual) masuk ke `sensor_readings` dengan `source = 'app'` dalam ≤ 5 detik setelah diterima app (saat online).
2. **Ingest ESP32**: sketch `wifi_test_cloud.ino` connect ke WiFi, sync NTP, kirim minimal 1 reading tiap 5 detik dengan `source = 'esp32'`.
3. **Offline resilience**: dengan jaringan dimatikan, data tetap tersimpan lokal; setelah online, data terkirim otomatis tanpa aksi user.
4. **Dedup**: reading dobel (device + widget + recorded_at sama) tidak menambah baris.
5. **Web login**: `index.html` redirect ke `dashboard.html` hanya setelah login sukses; akses tanpa login diarahkan kembali ke login.
6. **Web dashboard**:
   - Kartu nilai terbaru per sensor update otomatis (realtime) tanpa refresh.
   - Grafik line menampilkan data sesuai rentang waktu yang dipilih (default 1 jam terakhir).
   - Tabel histori menampilkan kolom waktu, device, sensor, nilai, unit, source, dengan filter sensor + rentang waktu dan pagination (50 baris/halaman).
   - Tampil rapi di layar HP (lebar 360px).
7. **Deploy**: web dashboard dapat diakses di URL `https://<user>.github.io/<repo>/` setelah push ke `main`.
8. **Docs**: `web-dashboard/README.md` berisi langkah setup Supabase (jalankan `schema.sql`, buat user dosen, isi `config.js`), setup ESP32, dan deploy Pages.

## Out of Scope (Deferred)

- Multi-user / role admin / register mandiri di web — V1 satu user dosen dibuat manual.
- Export CSV / PDF dari web — ditunda.
- Alert / notifikasi (misal suhu > threshold kirim email/Telegram) — ditunda.
- Downsampling / agregasi data lama (data per detik akan menumpuk) — ditunda; V2 tambah retensi.
- HTTPS certificate pinning di ESP32 — V1 pakai `setInsecure()`; aman untuk demo, bukan untuk produksi.
- Realtime di app Flutter dari cloud — app tetap baca langsung dari ESP32.
- Device management UI (daftar device, provisioning WiFi) — ditunda.
- ESP8266 support untuk sketch cloud — V1 ESP32 saja.

## Assumptions (Resolved)

1. **Jalur data dua-duanya**: app Flutter forward semua data sensor yang diterima (WiFi/BLE/Classic BT) ke Supabase; ESP32 juga bisa POST langsung via WiFi station mode. Data yang sama bisa masuk dari dua jalur, di-dedup lewat unique key `(device_id, widget_id, recorded_at)`.
2. **`device_id`**: nama device koneksi di app (`connectedDeviceName`, fallback `'unknown'`); di ESP32 pakai MAC address (`WiFi.macAddress()`). Karena beda format, baris dari app dan ESP32 dengan device beda tidak akan ter-dedup otomatis — dedup hanya berlaku jika device_id sama. → Lihat Open Questions.
3. **Timestamp**: app pakai `DateTime.now()` (waktu HP); ESP32 sync NTP dan kirim `recorded_at` ISO8601 UTC. Jika NTP gagal, ESP32 pakai `recorded_at = now()` server? Tidak — ESP32 skip kirim sampai NTP sync berhasil.
4. **Data dual sensor (DHT)** saat ini tidak disimpan lokal; spec ini menambahkan penyimpanan lokal + cloud untuk dual sensor sebagai satu baris (`value` = suhu, `value2` = kelembapan).
5. **Outbox**: kolom `synced INTEGER NOT NULL DEFAULT 0` ditambahkan ke tabel `sensor_data` lokal via migrasi sqflite v1 → v2. Sync jalan tiap 10 detik dan saat app resume; batch 100 baris.
6. **Web static**: GitHub Pages hanya hosting file statis; Supabase yang jadi backend (DB, Auth, Realtime). Tidak ada server Express/Node.
7. **Login**: Supabase Auth email/password; user dibuat manual di dashboard Supabase. Anon key boleh ada di `config.js` karena RLS membatasi read hanya untuk authenticated.
8. **Widget name**: nama sensor di web diambil dari `widget_name` yang dikirim app (`WidgetConfig.name`). ESP32 mengirim nama sensor sendiri (`"sensor1"`, `"dht"`).

## Open Questions (Resolved)

1. **device_id app vs ESP32**: disamakan — keduanya pakai nama device (`ESP32_IoT`). ESP32 punya konstanta `BT_NAME = "ESP32_IoT"` dan mengirim itu sebagai `device_id`; MAC tidak dipakai. App mengirim `connectedDeviceName` (fallback `'unknown'`). Dedup antar jalur jalan.
2. **Sensor ESP32**: DHT11/DHT22 — satu baris dual (`value` = suhu, `value2` = kelembapan, `unit` = `°C`, `unit2` = `%`), `widget_id = 'dht'`, `widget_name = 'DHT'`.
