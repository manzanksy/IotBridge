# Task List: Cloud Telemetry Firebase & Web Dashboard

## Phase 1: Firebase

- [ ] Task: Buat `firestore/firestore.rules`
  - Acceptance: `read` publik (`if true`); `create` publik hanya `source in ['app','esp32']` + `recorded_at is timestamp` + `device_id`/`widget_id`/`widget_name` string + `value` number; `update`/`delete` ditolak
  - Verify: publish di Firebase Console; curl POST dengan `?key=API_KEY` + field valid sukses; field tidak valid, source liar, update/delete ditolak
  - Files: `firestore/firestore.rules`

- [ ] Task: Setup manual Firebase (user)
  - Acceptance: project Firebase dibuat, Firestore aktif, rules terpasang, projectId + Web API key tercatat. Tanpa Auth / admin user
  - Verify: lihat koleksi `sensor_readings` di Firebase Console; POST uji via curl sukses
  - Files: N/A

## Phase 2: Flutter — Outbox, Sync

- [ ] Task: Buat model `CloudReading`
  - Acceptance: class + `toJson()` Firestore value-map snake_case (`device_id`, `widget_id`, `widget_name`, `value`, `value2`, `unit`, `unit2`, `label1`, `label2`, `source`, `recorded_at` timestamp); `docId` deterministik
  - Verify: unit test serialisasi + docId
  - Files: `lib/models/cloud_reading.dart`, `test/unit/models/cloud_reading_test.dart`

- [ ] Task: Migrasi `DatabaseService` v1 → v2 + dual sensor
  - Acceptance: `sensor_data.synced` default 0; tabel `dual_sensor_data`; method `queryUnsynced`, `markSynced`, `insertDualData`, `queryDualDataByWidget`
  - Verify: unit test migrasi v1→v2 (data lama `synced=0`), `flutter analyze`
  - Files: `lib/services/database_service.dart`, `test/unit/services/database_service_test.dart`

- [ ] Task: Buat `FirebaseConfigService`
  - Acceptance: config (Project ID, Web API key, syncEnabled, syncIntervalMinutes default 5) tersimpan di SharedPreferences
  - Verify: unit test simpan/load
  - Files: `lib/services/firebase_config_service.dart`, `test/unit/services/firebase_config_service_test.dart`

- [ ] Task: Buat `CloudSyncService`
  - Acceptance: `commit` batch ≤500 writes dengan precondition `exists=false` ke `.../documents:commit?key={apiKey}` (tanpa header Authorization); 409 dianggap sukses; interval default 5 menit (buffer nilai terakhir per widget); `syncNow()`; trigger resume; batas outbox 5000; error jaringan tidak crash
  - Verify: unit test MockClient (sukses dengan `?key=`, 409 dedup, 4xx/5xx, offline → outbox tetap, retry, split batch)
  - Files: `lib/services/cloud_sync_service.dart`, `test/unit/services/cloud_sync_service_test.dart`

- [ ] Task: Integrasi `DataProvider` + wiring `main.dart` + UI setting
  - Acceptance: WiFi/BLE/Classic BT single & dual record ke cloud buffer dengan `widgetName`; `deviceId` dari `connectedDeviceName`; dialog setting Project ID + Web API Key + toggle sync + interval
  - Verify: `flutter analyze`, `flutter test`; manual: data masuk Firestore `source='app'`
  - Files: `lib/providers/data_provider.dart`, `lib/main.dart`, `lib/screens/home_screen.dart` (dialog setting)

## Phase 3: Web Dashboard

- [ ] Task: Dashboard realtime + grafik + tabel (tanpa login)
  - Acceptance: `index.html` langsung tampil dashboard (tanpa halaman login/guard, tanpa Firebase Auth SDK); kartu nilai terbaru per sensor update realtime (`onSnapshot`); Chart.js line; filter waktu (1h/6h/24h/7d) + sensor; tabel histori pagination 50/halaman; responsive 360px; config publik di `config.js` (apiKey, projectId)
  - Verify: manual test dengan data dari app/ESP32 — buka URL langsung tampil tanpa login
  - Files: `web-dashboard/index.html`, `web-dashboard/js/config.js`, `web-dashboard/js/dashboard.js`, `web-dashboard/css/style.css`

- [ ] Task: Deploy GitHub Pages + docs
  - Acceptance: workflow `.github/workflows/pages.yml` publish `web-dashboard/`; `docs/setup-firebase.md` berisi langkah setup project, Firestore, rules, config.js, ESP32, deploy (tanpa Auth/admin)
  - Verify: push ke `main`, URL `https://<user>.github.io/<repo>/` terbuka
  - Files: `.github/workflows/pages.yml`, `docs/setup-firebase.md`

## Phase 4: ESP32

- [ ] Task: Sketch `esp32_firestore.ino`
  - Acceptance: WiFi station, NTP sync (skip kirim kalau gagal), tanpa login/token (POST Firestore REST `?key=API_KEY`), baca sensor, commit tiap 5 menit dengan `docId` deterministik, `device_id="ESP32_IoT"`, `source='esp32'`, retry 3x, `setInsecure()`
  - Verify: serial log commit 200/201; dokumen muncul di Firestore; WiFi mati → retry; NTP gagal → skip
  - Files: `arduino/esp32_firestore/esp32_firestore.ino`, `arduino/esp32_firestore/secrets.h.example`, `.gitignore`

## Phase 5: End-to-end

- [ ] Task: Verifikasi end-to-end
  - Acceptance: app → Firestore sesuai interval; offline → online terkirim; dedup 1 dokumen; web realtime + grafik + tabel benar; rules menolak update/delete & create tidak valid; `flutter analyze` + `flutter test` pass
  - Verify: checklist manual + log
  - Files: N/A
