# Implementation Plan: Cloud Telemetry Firebase & Web Dashboard

Spec: `spec/SPEC-firebase-telemetry-dashboard.md` (V1 tanpa auth — read publik, create tervalidasi, update/delete ditolak)

## Component Dependencies

```
firestore/firestore.rules (read publik; create publik + validasi field; update/delete ditolak)
        ↓
Flutter: CloudReading model → DatabaseService v2 (synced + dual) → FirebaseConfigService
         → CloudSyncService (outbox, timer 5 menit, REST ?key=API_KEY) → DataProvider hooks → UI setting
        ↓
Web dashboard (realtime kartu → chart → tabel) → GitHub Actions Pages deploy
ESP32: esp32_firestore.ino (WiFi station + NTP + POST Firestore REST ?key=API_KEY tiap 5 menit)
```

Web dashboard dan ESP32 independen satu sama lain setelah rules + project Firebase siap. Bisa paralel.

## Implementation Order

### Phase 1: Firebase (fondasi, manual oleh user + file rules)
**1.1 `firestore/firestore.rules`**
- `sensor_readings`: `allow read: if true`; `allow create` hanya `source in ['app','esp32']` + `recorded_at is timestamp` + `device_id`/`widget_id`/`widget_name` string + `value` number; `update`/`delete` false.
- **1.2 Setup manual (user)**: buat project Firebase → aktifkan Firestore (mode production) → publish rules → salin projectId + Web API key. Tidak perlu aktifkan Auth, tidak perlu buat user admin.

Verify: curl GET tanpa key/token → 403 (rules) atau 400 (key wajib); POST dengan `?key=API_KEY` + field valid sukses; POST `source` liar / tanpa `recorded_at` timestamp ditolak; update/delete ditolak.

### Phase 2: Flutter — Outbox, Sync
**2.1 `lib/models/cloud_reading.dart`**
- Class `CloudReading` (deviceId, widgetId, widgetName, value, value2, unit, unit2, label1, label2, source, recordedAt) + `toJson()` snake_case Firestore value-map (`{"stringValue": ...}`, `{"doubleValue": ...}`, `{"timestampValue": ...}`).
- `docId` deterministik: `{source}_{device_id}_{widget_id}_{recordedAt_unix_ms}`.

**2.2 `DatabaseService` migrasi v1 → v2**
- `onUpgrade`: `ALTER TABLE sensor_data ADD COLUMN synced INTEGER NOT NULL DEFAULT 0`; tabel `dual_sensor_data` (widget_id, timestamp, value1, value2, unit1, unit2, label1, label2, synced) + index.
- Method baru: `queryUnsynced(limit)`, `markSynced(ids)`, `insertDualData(DualSensorData)`, `queryDualDataByWidget`.

**2.3 `lib/services/firebase_config_service.dart`**
- Simpan di SharedPreferences: `firebaseProjectId`, `firebaseApiKey`, `syncEnabled`, `syncIntervalMinutes` (default 5). UI setting di home screen.

**2.4 `lib/services/cloud_sync_service.dart`**
- Outbox: baca `queryUnsynced` dari sqflite (single + dual), kirim `POST https://firestore.googleapis.com/v1/projects/{projectId}/databases/(default)/documents:commit?key={apiKey}` batch ≤500 writes, tanpa header Authorization; tiap write `update`/`create` dengan `currentDocument.exists=false` (dedup: 409 dianggap sukses).
- Interval 5 menit: simpan nilai terakhir per widget yang punya data baru di buffer memori; timer 5 menit flush buffer ke outbox → sync. (Data per detik tetap di sqflite lokal.)
- Timer sync juga jalan saat `syncNow()` / app resume; batas outbox 5000 baris (buang paling lama); error jaringan ditangkap, tidak crash.

**2.5 `DataProvider` + wiring `main.dart` + UI setting**
- Setelah data masuk (WiFi/BLE/Classic BT, single + dual): insert lokal (dual ditambah) lalu `cloudSync.recordLatest(...)` dengan `widgetName = config.name`.
- `deviceId` = `connectionProvider.connectedDeviceName ?? 'unknown'`.
- Dialog setting di home screen: Project ID, Web API Key, toggle sync, interval (default 5 menit).

Verify: `flutter analyze`, unit test MockClient (upload sukses dengan `?key=`, 409 dedup, 4xx/5xx, offline retry, batch split), migrasi DB v1→v2, test serialisasi.

### Phase 3: Web Dashboard (static, GitHub Pages, tanpa login)
**3.1 `web-dashboard/js/config.js`** — `firebaseConfig` (apiKey, projectId) — publik.
**3.2 `index.html` + `js/dashboard.js` + `css/style.css`**
- Inisialisasi Firebase SDK v10 hanya Firestore (tanpa Auth SDK); tanpa halaman login/guard.
- Kartu nilai terbaru per sensor via `onSnapshot` (`orderBy('recorded_at','desc').limit(50)` + query per widget) → update realtime.
- Grafik line Chart.js: filter sensor + rentang waktu (1 jam / 6 jam / 24 jam / 7 hari).
- Tabel histori: waktu, device, sensor, nilai, unit, source; pagination 50/halaman.
- Responsive 360px, dark theme mengikuti app.
**3.3 `.github/workflows/pages.yml`** — deploy folder `web-dashboard/` ke Pages.
**3.4 `docs/setup-firebase.md`** — setup project, Firestore, rules, config.js, deploy, ESP32. Tanpa langkah Auth/admin user.

Verify: buka URL langsung tampil dashboard tanpa login, realtime < 3 detik, filter + pagination, layar 360px, URL Pages hidup.

### Phase 4: ESP32
**4.1 `arduino/esp32_firestore/esp32_firestore.ino`**
- WiFi station mode, NTP (`configTime`), skip kirim bila NTP belum sync.
- Tanpa login/token: POST Firestore REST dengan `?key=API_KEY`.
- Baca sensor (potensiometer analog sesuai `wifi_test.ino`, opsional DHT) → validasi NaN → tiap 5 menit kirim ke `sensor_readings` lewat `commit` dengan `docId` deterministik (`source='esp32'`, `device_id="ESP32_IoT"`).
- `WiFiClientSecure` + `setInsecure()`, retry 3x, buffer ring kecil bila gagal.
- `secrets.h.example` + `.gitignore` entry `secrets.h`.

Verify: serial log commit 200/201; dokumen muncul `source='esp32'`; WiFi mati → retry; NTP gagal → skip.

### Phase 5: End-to-end verification
- App → data `source='app'` masuk Firestore sesuai interval 5 menit (flush manual untuk uji cepat).
- Offline → tersimpan outbox → online terkirim otomatis.
- Dedup: kirim ulang reading sama → tetap 1 dokumen.
- Web realtime menampilkan data app + ESP32; grafik + tabel konsisten; rules menolak update/delete dan create tidak valid.
- `flutter analyze` + `flutter test` pass.

## Risks & Mitigation

| Risk | Mitigation |
|------|-----------|
| Tanpa auth: siapa pun bisa baca/tulis pakai projectId + API key publik | Read-only untuk publik wajar (data non-sensitif); create dibatasi rules (source, field wajib, timestamp); update/delete ditolak; docId deterministik (tidak bisa overwrite). V2 opsi App Check / auth |
| Spam dokumen memenuhi kuota Firestore | Rules validasi create + docId deterministik; V2 TTL + App Check |
| Kuota gratis Firestore (50k baca/hari) habis karena data per detik | Hanya 1 dokumen per widget per 5 menit via buffer; web pakai query terbatas + onSnapshot |
| Web API key public | Wajar (Firebase key memang publik); keamanan ada di rules |
| ESP32 tidak bisa HTTPS Firebase | `setInsecure()` V1; `HTTPClient` + `WiFiClientSecure` |
| Dedup gagal (docId) | DocId deterministik dari source+device+widget+timestamp; precondition `exists=false`, 409 = sukses |
| sqflite migrasi rusak data lama | `onUpgrade` hanya ALTER + CREATE TABLE; unit test migrasi v1→v2 |
| GitHub Pages tidak bisa backend | Semua akses via Firebase JS SDK; Pages hanya static |

## Verification Checkpoints

- [ ] Phase 1: rules terpasang, POST valid sukses pakai `?key=`, POST tidak valid & update/delete ditolak
- [ ] Phase 2: `flutter analyze` + unit test pass, data lokal unsynced → synced
- [ ] Phase 3: web langsung tampil tanpa login + realtime + chart + tabel + deploy Pages
- [ ] Phase 4: ESP32 commit sukses, data tampil `source='esp32'`
- [ ] Phase 5: end-to-end app + ESP32 → Firestore → web

## Parallel Work

Phase 3 (web) dan Phase 4 (ESP32) bisa paralel setelah Phase 1. Phase 2 independen dari Phase 3/4.
