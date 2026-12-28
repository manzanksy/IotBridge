# Spec Delta: Pushbutton Widget

Status: proposed

## Objective

Tambah widget type baru **Pushbutton** untuk kirim command sekali tap tanpa state ON/OFF. Use case: tombol Reboot, Capture Photo, Reset Counter, Trigger Action di microcontroller.

**Perbedaan dengan Button widget existing**:
- Button widget sekarang: toggle ON/OFF, simpan state, kirim `{"state": "on"}` atau `{"state": "off"}`
- Pushbutton widget baru: tap sekali kirim custom JSON/command, tidak ada state, visual feedback selesai lalu reset

## Current Behavior

SPEC.md V1 line 20, 334: Ada 4 widget types (Button, Slider, Gauge, Chart).

Button widget (line 245-258):
- Icon circle (48px) dengan background sesuai state (gold ON, gray OFF)
- Toggle indicator kanan atas
- Large button tengah untuk toggle
- Kirim JSON `{"state": "on/off"}` via HTTP POST atau BLE write

## New Behavior

Tambah `WidgetType.pushbutton` ke enum di `models/widget_config.dart`.

**Pushbutton Widget Behavior**:
1. User tap pushbutton → kirim custom JSON payload ke endpoint/characteristic
2. Visual feedback: button scale down + purple glow (200ms)
3. Tampilkan loading indicator (spinner 300ms minimum)
4. Response success → green checkmark flash (500ms) → reset
5. Response error → red X flash (500ms) → reset
6. Tidak ada persistent state (selalu tampilan default setelah animation selesai)

**JSON Payload**:
- User konfigurasi custom payload di widget config: `{"action": "reboot"}`, `{"cmd": "capture"}`, atau payload bebas
- HTTP: POST ke endpoint dengan payload JSON
- BLE: write payload ke characteristic

**UI Layout** (height ~140px):
```
┌─────────────────────────────────┐
│ [Icon] Widget Name              │
│                                 │
│    [   PRESS TO EXECUTE   ]    │
│         (Button)                │
└─────────────────────────────────┘
```
- Icon circle (48px) kiri atas, background static purple (tidak berubah)
- Widget name + endpoint/characteristic caption
- Large button tengah dengan label custom (default: "PRESS TO EXECUTE")
- Tidak ada toggle indicator

**Widget Config Form Fields**:
- Name (text): nama widget
- Button Label (text): label di button (default: "EXECUTE")
- Icon (dropdown): pilih icon
- Payload (JSON text): custom JSON untuk dikirim, contoh: `{"action": "reboot"}`
- Endpoint (WiFi) atau Characteristic (BLE)

## Success Criteria

1. ✅ Enum `WidgetType.pushbutton` ditambahkan di `models/widget_config.dart`
2. ✅ Widget config form punya field untuk Pushbutton: name, buttonLabel, icon, payload (JSON text)
3. ✅ `PushbuttonWidget` component di `lib/widgets/control_widgets/pushbutton_widget.dart`:
   - Render card dengan icon + name + button
   - Tap button → scale animation + kirim payload
   - Loading state (spinner) minimal 300ms
   - Success state (green checkmark) flash 500ms
   - Error state (red X) flash 500ms
4. ✅ WiFi: `wifi_service.dart` kirim POST request dengan custom JSON payload
5. ✅ BLE: `ble_service.dart` write custom payload ke characteristic
6. ✅ Home screen dialog "Add Widget" tampilkan Pushbutton sebagai pilihan ke-5
7. ✅ Manual test dengan ESP32: tap pushbutton kirim payload, microcontroller terima dan eksekusi

## Boundaries

**Always do**:
- Validate JSON payload di config form (harus valid JSON atau show error)
- Show loading indicator minimal 300ms (tidak flicker jika response cepat)
- Retry policy sama dengan Button widget (3x retry, 1s delay)

**Ask first**:
- Tidak ada (straightforward widget addition)

**Never do**:
- Jangan simpan state pushbutton ke SharedPreferences (stateless widget)
- Jangan auto-retry tap jika user belum tap lagi (tidak agresif)

## Implementation Notes

**File changes**:
1. `models/widget_config.dart`: tambah `pushbutton` ke enum `WidgetType`
2. `lib/widgets/control_widgets/pushbutton_widget.dart`: widget baru
3. `screens/home_screen.dart`: tambah case `WidgetType.pushbutton` di widget builder
4. `screens/widget_config_screen.dart`: tambah form fields untuk pushbutton (buttonLabel, payload JSON)
5. `services/wifi_service.dart`: method `sendCustomPayload(endpoint, json)`
6. `services/ble_service.dart`: method `writeCustomPayload(characteristic, json)`

**Animation sequence**:
```dart
// Pseudo-code
onTap() async {
  setState(() => _isPressed = true); // scale 0.95
  await Future.delayed(Duration(milliseconds: 100));
  setState(() => _isPressed = false, _isLoading = true);
  
  try {
    await service.sendCustomPayload(endpoint, payload);
    await Future.delayed(Duration(milliseconds: 300)); // min loading
    setState(() => _isLoading = false, _showSuccess = true);
    await Future.delayed(Duration(milliseconds: 500));
    setState(() => _showSuccess = false); // reset
  } catch (e) {
    setState(() => _isLoading = false, _showError = true);
    await Future.delayed(Duration(milliseconds: 500));
    setState(() => _showError = false); // reset
  }
}
```

## Open Questions

- Tidak ada (requirements jelas)
