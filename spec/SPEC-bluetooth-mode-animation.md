# Spec Delta: Animasi Tap Device BT di Scan List — V1

Status: implemented

## Objective
Tambah visual feedback animasi saat user tap device BT di list hasil scan (connection screen) agar user tahu device sudah ditekan dan sedang proses connect.

## Current Behavior
Device card di `connection_screen.dart` (`_buildBLEDeviceCard` dan `_buildClassicBTDeviceCard`) pakai `GlassCard` dengan `onTap`. Tidak ada visual feedback saat ditekan. User tap device langsung connect tanpa animasi feedback.

## New Behavior
Saat user tap device card di list scan:
1. Card kasih visual feedback (ripple effect atau scale animation)
2. Animasi smooth saat ditekan
3. Existing loading state (isConnecting) tetap jalan seperti sekarang

## Success Criteria
- [ ] Device card kasih visual feedback saat ditekan (ripple atau scale)
- [ ] Animasi smooth, durasi 150-300ms
- [ ] Tidak ganggu existing behavior (connect logic tetap sama)
- [ ] Pakai widget Flutter standar (InkWell atau AnimatedContainer)
- [ ] Apply untuk semua device card (WiFi, BLE, Classic BT)
- [ ] No new dependencies

## Implementation Notes
- Target: `_buildWiFiDeviceCard()`, `_buildBLEDeviceCard()`, `_buildClassicBTDeviceCard()` di `connection_screen.dart`
- Option 1: Wrap GlassCard content dengan InkWell untuk ripple
- Option 2: Tambah AnimatedScale atau AnimatedContainer untuk scale effect
- Pastikan animasi tidak bentrok dengan GlassCard existing style

## Boundaries
- Always: Pakai animasi Flutter built-in, test di device
- Ask first: Tambah animation library eksternal
- Never: Ubah connect logic yang sudah ada
