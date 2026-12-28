# Spec Delta: Widget Type Selector Animation — V1

Status: implemented

## Objective

Tambahkan animasi saat user pilih widget type (button/slider/monitor) di widget config screen untuk kasih visual feedback yang smooth dan tactile:

- **Scale feedback** saat tap card widget type
- **Smooth transition** untuk form fields yang berubah sesuai widget type
- **Button position shift** untuk tombol conditional (Test Koneksi)

**User experience:** Perpindahan antar widget type terasa fluid, bukan langsung "jump". User dapat feedback immediate saat tap card.

## Implementation Result

### 1. Card Tap Animation
- Scale 0.9 saat tap (100ms)
- Delay 100ms untuk animasi keliatan
- Independent controller per card via `_AnimatedTypeCard` StatefulWidget
- **Result:** Smooth tap feedback, tidak ada flicker/kedip

### 2. Form Fields Transition
- AnimatedSwitcher wrap SELURUH GlassCard (bukan cuma params)
- Fade + slide up dari bawah (offset 0.3 = 30%)
- Duration 400ms, curve easeInOut
- **Result:** Semua fields (Nama Widget, Pin, Connection Mode, Endpoint, Method, Params) slide bersamaan

### 3. Test Koneksi Button Animation
- AnimatedSwitcher + SizeTransition
- Slide down dari atas (offset -0.3) + fade
- Muncul hanya di Monitor type
- **Result:** Button muncul/hilang smooth, tombol Simpan otomatis geser

### 4. Button Tap Feedback
- Wrapper widget `AnimatedButton` reusable
- Scale 0.95 saat tap (100ms)
- Applied to: Test Koneksi & Tambah Widget buttons
- **Result:** Consistent tap feedback untuk semua primary buttons

## Files Modified

1. **lib/screens/widget_config_screen.dart**
   - Removed shared AnimationController
   - Created `_AnimatedTypeCard` StatefulWidget dengan independent animation
   - Wrapped GlassCard dengan AnimatedSwitcher (line 188-208)
   - Wrapped Test button dengan AnimatedSwitcher + SizeTransition (line 293-359)
   - Applied `AnimatedButton` wrapper untuk buttons (line 314, 362)

2. **lib/widgets/common/animated_button.dart** (NEW)
   - Reusable scale animation wrapper
   - State management: `_isPressed` boolean
   - Tap sequence: scale down → delay 100ms → scale up → callback

3. **lib/theme/app_animations.dart**
   - Added `widgetTypeTap` (100ms)
   - Added `widgetTypeSwitch` (200ms)
   - Added `formFieldTransition` (200ms)
   - **Note:** Constants defined tapi tidak semua terpakai (hardcode duration di widget untuk flexibility)

## Success Criteria

- [x] Tap widget type card → scale feedback (90% → 100%)
- [x] Switch card → form fields fade + slide smooth (400ms)
- [x] Rapid tap → animasi tidak stuck atau glitch
- [x] No performance regression (60fps maintained)
- [x] No memory leak (AnimationController per-instance)
- [x] Visual appearance final state identical to original
- [x] Test button muncul/hilang smooth di Monitor type
- [x] Tombol Simpan geser smooth saat Test button muncul/hilang

## Deviations from Original Spec

**Original plan:**
- Scale bounce animation (95% → 100% with elasticOut curve)
- AnimatedContainer for card state transition
- Form fields slide from top (offset -0.05)

**Actual implementation:**
- Scale 0.9 (lebih terlihat) dengan delay untuk feedback jelas
- Removed AnimatedContainer gradient transition (user request: "jangan kedip")
- Form fields slide from bottom (offset 0.3) - matching connection screen style
- Added SizeTransition untuk button collapse smooth

**Reason:** User feedback during development - scale animation dengan color transition bersamaan bikin "kedip", lebih prefer simple scale feedback saja.

## Lessons Learned

1. **Shared AnimationController = Bad for multiple widgets**
   - Tap 1 card → semua card kena animation
   - Fix: Independent controller per StatefulWidget instance

2. **AnimatedSwitcher scope matters**
   - Wrap terlalu kecil → cuma sebagian animasi
   - Wrap seluruh container → semua children animasi bersamaan

3. **SizeTransition crucial for layout shift**
   - AnimatedSwitcher fade/slide saja → tombol di bawah "jump"
   - Tambah SizeTransition → height animated smooth, layout shift natural

4. **User preference > spec**
   - Spec: complex animation (scale + gradient + bounce)
   - User: simple scale feedback, no flicker
   - Result: Simpler = better UX

## Testing Completed

- [x] Build success (no warnings)
- [x] Button → Slider: form slide, no Test button
- [x] Slider → Monitor: form slide, Test button muncul slide down, Simpan geser bawah
- [x] Monitor → Button: form slide, Test button hilang, Simpan geser atas
- [x] Rapid switching: no animation glitch
- [x] Memory leak check: no AnimationController leak warning

**Performance:** All animations 60fps on debug build.

## Deployment Date

2024-12-21
