# Changelog

## 2024-12-21

### Features

#### Widget Config Screen Animations
**Objective:** Tambah animasi smooth untuk widget type selector dan form transitions di halaman tambah/edit widget.

**Implementasi:**

1. **Card Type Selector Animation**
   - Scale feedback 0.9 saat tap (100ms)
   - Independent animation per card (button/slider/monitor)
   - StatefulWidget dengan state `_isPressed`
   - File: `lib/screens/widget_config_screen.dart` - `_AnimatedTypeCard` widget

2. **Form Fields Transition**
   - AnimatedSwitcher wrap seluruh GlassCard
   - Fade + slide up dari bawah (offset 0.3)
   - Duration 400ms, curve easeInOut
   - Trigger: ganti widget type (button/slider/monitor)
   - Semua fields (Nama, Pin, Connection Mode, Endpoint, Method, Params) animasi bersamaan

3. **Test Koneksi Button Conditional Animation**
   - AnimatedSwitcher dengan fade + slide + size transition
   - Slide down dari atas (offset -0.3) saat muncul
   - Hanya muncul di Monitor widget type
   - Duration 400ms synchronized dengan form

4. **Button Tap Animation**
   - Wrapper widget `AnimatedButton` reusable
   - Scale 0.95 saat tap (100ms)
   - Applied to: "Test Koneksi & Deteksi Sensor" dan "Tambah Widget"
   - File: `lib/widgets/common/animated_button.dart`

5. **Button Position Shift Animation**
   - Tombol "Tambah Widget" otomatis geser smooth
   - Geser ke bawah saat tombol Test muncul (Monitor type)
   - Geser ke atas saat tombol Test hilang (Button/Slider type)
   - SizeTransition dalam AnimatedSwitcher

**Animation Constants:**
- File: `lib/theme/app_animations.dart`
- Added: `widgetTypeTap` (100ms), `widgetTypeSwitch` (200ms), `formFieldTransition` (200ms)

**Files Modified:**
- `lib/screens/widget_config_screen.dart` - main implementation
- `lib/widgets/common/animated_button.dart` - new wrapper widget
- `lib/theme/app_animations.dart` - animation constants

**Testing:**
- Build success, no warnings
- All animations 60fps smooth
- Consistent timing (100ms tap, 400ms transitions)

---

### Bug Fixes

#### 1. Widget Duplikasi Saat Tambah Widget Kedua
**Root Cause:** Pairing logic di `home_screen.dart` render widget control ganjil 2x (sekali di pair, sekali solo) karena skip condition hanya cek `nextIsControl` tanpa cek `prevIsControl`.

**Fix:**
- File: `lib/screens/home_screen.dart` line 164-167
- Ganti logic skip dari `if (nextIsControl && index % 2 == 1)` jadi `if (index % 2 == 1 && prevIsControl)`
- Tambah double-tap protection di `widget_config_screen.dart` dengan flag `_isSaving`
- Tambah unique ID generation: `timestamp_hash` untuk mencegah collision

**Files Modified:**
- `lib/screens/home_screen.dart`
- `lib/screens/widget_config_screen.dart`
- `lib/providers/widget_provider.dart`

---

#### 2. Test Koneksi Classic Bluetooth Gagal
**Root Cause:** Method `_testConnection()` di `widget_config_screen.dart` line 913 paksa characteristic UUID wajib diisi untuk semua mode Bluetooth, padahal Classic BT tidak butuh UUID.

**Fix:**
- File: `lib/screens/widget_config_screen.dart` line 913-920
- Skip characteristic check untuk `ConnectionMode.classicBT`
- Hanya BLE yang wajib UUID characteristic

**Files Modified:**
- `lib/screens/widget_config_screen.dart`

---

#### 3. Smart Pairing untuk Control Widgets
**Problem:** Widget control (button/slider) tidak auto-pair saat dipisah oleh monitor widget. Urutan [button, monitor, slider] render sebagai 3 baris terpisah, bukan [button+slider] pair dan [monitor] full width.

**Solution:** Implementasi smart pairing logic yang scan ahead untuk cari control widget berikutnya (skip monitor di antara).

**Fix:**
- File: `lib/screens/home_screen.dart` line 111-218
- Ganti `ReorderableListView.builder` jadi `ReorderableListView` dengan pre-rendered list
- Implementasi scan ahead logic: loop semua widget, control widget scan ke depan cari pasangan control lain
- Track rendered widgets dengan `Set<String>` untuk prevent double render
- Monitor widget tetap render full width

**Logic:**
1. Loop semua widget dari `orderedWidgets`
2. Jika monitor → render full width
3. Jika control → scan ke depan cari control lain yang belum dipair
4. Pair 2 control side-by-side, atau solo jika tidak ada pasangan
5. Skip widget yang sudah dirender

**Result:**
- Order [button, monitor, slider] → Layout [button+slider] baris 1, [monitor] baris 2
- Control widgets selalu pair otomatis walaupun dipisah monitor
- Drag-drop order tetap respect user arrangement

**Files Modified:**
- `lib/screens/home_screen.dart`

---

### Technical Details

**Debug Process:**
- Tambah logging di `addWidget()` untuk track save calls
- Log proof storage correct (1 save = 1 widget), bug di rendering bukan storage
- Pairing logic sequential gagal saat ada monitor di antara control widgets

**Testing:**
- Test dengan urutan: [button] → [button+empty]
- Test dengan urutan: [button, button] → [button+button]
- Test dengan urutan: [button, monitor, slider] → [button+slider], [monitor]
- Test dengan urutan: [button, slider, monitor] → [button+slider], [monitor]

**Code Quality:**
- Remove debug logs after fix
- Fix null safety warnings (`!` operator)
- Fix unused variable warnings
- Clean analysis: `flutter analyze` no issues
