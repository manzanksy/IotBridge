# Spec Delta: Disconnect Button & Pin Number Field — V1

Status: implemented

## Objective
Tambah 2 fitur:
1. Tombol disconnect di connection screen (AppBar kanan atas) untuk putus koneksi WiFi/Bluetooth
2. Field pin number di form widget untuk kontrol multiple komponen (2+ LED/sensor)

## Current Behavior (Before)
- Tidak ada tombol disconnect manual.
- Widget tidak punya field pin mikrokontroler.

## New Behavior (Implemented)

### Feature 1: Disconnect Button
- **UI:** Icon `Icons.link_off` (merah) di AppBar kanan atas Connection Screen.
- **Position:** Digeser 5px dari kanan untuk kerapihan.
- **Logic:** Memanggil `provider.disconnect()` yang sekarang sudah benar-benar memutus koneksi Bluetooth Classic, BLE, dan WiFi.
- **Bug Fix:** Memperbaiki route disconnect yang sebelumnya melewatkan Bluetooth Classic.

### Feature 2: Pin Number Field
- **UI:** Field "Pin Number (Optional)" di form Add/Edit Widget.
- **Validation:** Angka 1-99, opsional.
- **Format Command:** 
  - Jika pin diisi: Kirim `P{pin}\n` lalu value command (contoh: `P13\n` lalu `1\n`).
  - Jika pin kosong: Langsung kirim value command (backward compatible).
- **WiFi/BLE:** Pin disertakan dalam payload JSON `{"pin": 13, ...}`.

### UX Improvements
- **Default Mode:** App sekarang mengingat pilihan mode terakhir (WiFi/Bluetooth). Default awal: Bluetooth.
- **Widget Protection:** Button widget di Home Screen otomatis disable dan berwarna pudar (gray) jika koneksi terputus.
- **Animations:** 
  - `GlassCard` (dasar semua card) sekarang punya animasi scale (0.98), color overlay (purple), dan border highlight saat ditekan (200ms duration).
  - Menggunakan callback internal `InkWell` untuk responsivitas maksimal tanpa konflik gesture.
- **Reconnect Logic:** Menambah delay 2 detik dan reset state jika auto-reconnect gagal untuk mencegah konflik socket ESP.

## Success Criteria (Verified)
- [x] Tombol disconnect berfungsi penuh tanpa error socket.
- [x] Pin number tersimpan dan terkirim dengan prefix `P`.
- [x] Widget otomatis disable saat disconnected.
- [x] Animasi klik terlihat jelas dan responsif.
- [x] Pilihan mode (WiFi/BT) tersimpan secara lokal.

## Implementation Details
- `lib/models/widget_config.dart`: Tambah field `pinNumber`.
- `lib/providers/connection_provider.dart`: Fix routing disconnect & save mode preference.
- `lib/providers/data_provider.dart`: Implementasi prefix pin command.
- `lib/screens/connection_screen.dart`: UI AppBar disconnect & padding adjustments.
- `lib/widgets/common/glass_card.dart`: Integrasi animasi scale & color overlay.
- `lib/services/storage_service.dart`: Tambah persistence mode preference.
