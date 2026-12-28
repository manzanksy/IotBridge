# Spec: IoT Controller & Monitor App — V1

## Objective

Membangun aplikasi mobile Flutter untuk mengontrol dan memonitor microcontroller (ESP32, Arduino, dll) via WiFi atau Bluetooth BLE.

**User**: Hobbyist IoT, mahasiswa, engineer yang butuh interface mobile untuk project IoT mereka.

**User Stories**:
1. User pilih mode koneksi (WiFi atau Bluetooth), connect ke device
2. User tap tombol "+", pilih widget type (Button, Slider, Gauge, Chart)
3. User konfigurasi widget (nama, endpoint/characteristic, parameter)
4. Control widget kirim command ke microcontroller via WiFi/BLE
5. Monitoring widget terima dan tampilkan data sensor real-time

**Acceptance Criteria**:
- App switch antara WiFi dan BLE tanpa restart app
- Support HTTP REST API untuk WiFi (GET/POST JSON)
- Support BLE GATT characteristics untuk Bluetooth
- 4 widget types: Button (ON/OFF), Slider (0-100), Gauge (angka), Chart (grafik)
- Widget config tersimpan local, reload saat app restart
- Connect ke 1 device pada satu waktu
- Data format JSON dari/ke microcontroller

## Tech Stack

- **Framework**: Flutter 3.24+ (Dart 3.5+)
- **State Management**: Provider 6.1+
- **HTTP Client**: http 1.2+
- **Bluetooth**: flutter_blue_plus 1.32+
- **WiFi Discovery**: multicast_dns 0.3+ atau nsd 2.4+ (mDNS/Bonjour)
- **Charts**: fl_chart 0.68+
- **Local Storage**: 
  - shared_preferences 2.2+ (widget config)
  - sqflite 2.3+ (chart data persistence)
- **Drag & Drop**: reorderable_grid_view 2.2+ atau flutter_reorderable_grid_view
- **UI Components**:
  - google_fonts 6.1+ (Poppins typography)
- **JSON**: dart:convert (built-in)

**Target Platform**: Android 6.0+ (API 23), iOS 12+

## Commands

```bash
# Setup dependencies
flutter pub get

# Run dev mode (hot reload aktif)
flutter run

# Build APK (Android)
flutter build apk --release

# Build iOS
flutter build ios --release

# Run tests
flutter test

# Run tests dengan coverage
flutter test --coverage

# Analyze code
flutter analyze

# Format code
dart format lib/ test/
```

## Project Structure

```
lib/
├── main.dart                     → Entry point, setup Provider & Theme
├── theme/                        → Design system
│   ├── app_colors.dart           → Color palette constants
│   ├── app_typography.dart       → Text styles with Google Fonts
│   ├── app_theme.dart            → ThemeData configuration
│   └── app_animations.dart       → Animation constants & curves
├── models/                       → Data models
│   ├── widget_config.dart        → Widget configuration (Button, Slider, dll)
│   ├── connection_config.dart    → WiFi/BLE connection settings
│   └── sensor_data.dart          → Data dari microcontroller
├── providers/                    → State management
│   ├── connection_provider.dart  → Manage WiFi/BLE connection state
│   ├── widget_provider.dart      → Manage widget list & data
│   └── data_provider.dart        → Real-time sensor data stream
├── services/                     → Communication layer
│   ├── wifi_service.dart         → HTTP REST API client
│   ├── ble_service.dart          → Bluetooth BLE GATT client
│   └── storage_service.dart      → SharedPreferences wrapper
├── screens/                      → UI pages
│   ├── home_screen.dart          → Main dashboard dengan widget grid
│   ├── connection_screen.dart    → WiFi/BLE connection setup
│   └── widget_config_screen.dart → Form tambah/edit widget
└── widgets/                      → Reusable UI components
    ├── common/
    │   ├── glass_card.dart       → Glassmorphism card container
    │   ├── custom_button.dart    → Primary/secondary button styles
    │   └── custom_slider.dart    → Styled slider dengan range indicators
    ├── control_widgets/
    │   ├── button_widget.dart    → ON/OFF button
    │   └── slider_widget.dart    → Analog slider
    └── monitor_widgets/
        ├── gauge_widget.dart     → Display angka sensor
        └── chart_widget.dart     → Line chart histori

test/
├── unit/                         → Unit tests (models, services)
├── widget/                       → Widget tests (UI components)
└── integration/                  → Integration tests (flow lengkap)

docs/
├── API_SPEC.md                   → HTTP REST API format untuk microcontroller
└── BLE_SPEC.md                   → BLE GATT characteristics spec

assets/
├── icons/                        → Custom SVG icons
└── fonts/                        → Custom fonts (jika tidak pakai Google Fonts)
```

## UI/UX Design

**Design Reference**: Smart home app dengan dark theme dan glassmorphism (lihat: `G:\My Drive\foto debug apk\800802a1f79abcf3f034bc15cbb47c9f.jpg`)

### Color Palette

```dart
// Theme colors
const primaryPurple = Color(0xFF7B61FF);      // Accent, buttons, indicators
const darkBackground = Color(0xFF0D0D1E);     // Main background
const cardBackground = Color(0xFF1A1A2E);     // Card background
const cardBackgroundLight = Color(0xFF252538); // Lighter card variant

const textPrimary = Color(0xFFFFFFFF);        // Primary text
const textSecondary = Color(0xFF9E9EB0);      // Secondary text, subtitles
const textTertiary = Color(0xFF6B6B7E);       // Disabled, placeholders

const accentGold = Color(0xFFFFB84D);         // Warning, lighting widgets
const accentGreen = Color(0xFF4DFFB8);        // Success indicators
const accentRed = Color(0xFFFF4D6D);          // Error, critical alerts

// Gradients
const purpleGradient = LinearGradient(
  colors: [Color(0xFF7B61FF), Color(0xFFB47BFF)],
  begin: Alignment.centerLeft,
  end: Alignment.centerRight,
);
```

### Typography

```dart
// Using Google Fonts - Poppins or Inter
final headingLarge = GoogleFonts.poppins(
  fontSize: 32,
  fontWeight: FontWeight.w600,
  color: textPrimary,
  letterSpacing: -0.5,
);

final headingMedium = GoogleFonts.poppins(
  fontSize: 20,
  fontWeight: FontWeight.w600,
  color: textPrimary,
);

final bodyLarge = GoogleFonts.poppins(
  fontSize: 16,
  fontWeight: FontWeight.w400,
  color: textPrimary,
);

final bodySmall = GoogleFonts.poppins(
  fontSize: 14,
  fontWeight: FontWeight.w400,
  color: textSecondary,
);

final caption = GoogleFonts.poppins(
  fontSize: 12,
  fontWeight: FontWeight.w400,
  color: textTertiary,
);
```

### Component Styles

**Cards (Glassmorphism)**:
- Background: `cardBackground` dengan opacity 0.6
- Border radius: 24px
- Border: 1px solid white dengan opacity 0.1
- Backdrop blur: 10px
- Shadow: subtle elevation (blur 20, opacity 0.1)
- Padding: 20-24px

**Buttons**:
- Primary: Purple gradient, rounded 16px, height 56px
- Secondary: Transparent dengan border purple, rounded 16px
- Icon buttons: Circular 48px, background `cardBackground`

**Sliders**:
- Track height: 8px
- Active color: Purple gradient
- Inactive color: `cardBackgroundLight`
- Thumb: Circle 24px, white dengan shadow
- Range indicators dibawah slider (16°, 20°, 24°, dll)

**Toggles**:
- Width: 60px, height: 32px, rounded full
- Active: Gold/purple gradient
- Inactive: `cardBackgroundLight`
- Thumb: Circle 28px, white

**Icons**:
- Size: 24px untuk icons normal, 32px untuk widget icons
- Style: Outlined/line icons (bukan filled)
- Color: `textSecondary` untuk inactive, `primaryPurple` untuk active

### Layout Patterns

**Home Screen Structure**:
1. **Header** (tidak scroll):
   - App name "IoTBridge" + subtitle "IoT Controller" (top-left, heading large)
   - Connection status badge (top-right): WiFi/BLE icon + device name atau "Not Connected"
   - Empty state message ketika no widgets: "Tap + to add your first widget"

2. **Widget Grid** (scrollable):
   - Draggable glassmorphism cards dengan varying heights
   - 2 kolom portrait, 3 kolom landscape
   - 16px spacing antar cards
   - 20px horizontal padding
   - Long-press untuk drag reorder
   - Tap card untuk quick action (button tap, slider adjust)

3. **Bottom Navigation**:
   - 3 items: Home, Connection, Settings
   - FAB tengah (+) elevated dengan purple gradient untuk add widget
   - Icon size 24px, active state dengan primary purple color
   - Inactive icons: textSecondary color

**Widget Card Layouts** (Adaptasi untuk IoT Generic):

*Button Widget (Control ON/OFF)*:
```
┌─────────────────────────────────┐
│ [Icon] Widget Name       [•OFF] │
│                                 │
│    [  TAP TO TOGGLE ON  ]      │
│         (Button)                │
└─────────────────────────────────┘
```
- Icon circle (48px) kiri atas, background sesuai state (gold ON, gray OFF)
- Widget name (bodyLarge) + endpoint/characteristic (caption) dibawahnya
- Toggle indicator kanan atas (dot + label)
- Large button tengah untuk tap action
- Height: ~140px

*Slider Widget (Analog Control)*:
```
┌─────────────────────────────────┐
│ ⚫ Widget Name                   │
│                                 │
│              75                 │
│                                 │
│  ━━━━━━━━━━━○────────          │
└─────────────────────────────────┘
```
- Icon circle (32px) kiri atas + nama horizontal (14px)
- Current value (28px bold) centered
- Slider full-width tanpa range indicators
- Height: ~140px

*Gauge Widget (Display Sensor)*:
```
┌─────────────────────────────────┐
│ ⚫ Temperature                    │
│                                  │
│           23.5°C                 │
│                                  │
└─────────────────────────────────┘
```
- Icon circle (32px) kiri atas + nama horizontal (14px)
- Big value centered (28px bold) + unit
- Loading state: spinner kecil (24px) di tengah
- Height: ~140px

*Chart Widget (History Graph)*:
```
┌─────────────────────────────────┐
│ ⚫ Humidity Chart                │
│                                  │
│    ╱╲   ╱╲                      │
│   ╱  ╲ ╱  ╲    ╱╲               │
│  ╱    ╲    ╲  ╱  ╲              │
│                                  │
│  12:00  12:30  13:00            │
└─────────────────────────────────┘
```
- Icon circle (32px) + nama horizontal (14px), no menu button
- fl_chart line chart dengan purple gradient fill
- X-axis: time labels
- Height: ~200px (taller untuk chart readability)

### Animations

- Page transitions: Slide + fade (300ms, ease-out)
- Card tap: Scale 0.98 (100ms)
- Slider drag: Haptic feedback, smooth follow
- Toggle switch: Spring animation (200ms)
- FAB tap: Scale + rotate (150ms)
- Loading states: Shimmer effect pada skeleton cards
- Widget reorder: Smooth drag dengan elevation increase

### Responsive Behavior

- Portrait: 2 kolom grid, full-width untuk large widgets (chart, temperature)
- Landscape: 3-4 kolom grid
- Min card width: 160px
- Max card width: 400px
- Safe area padding: respected untuk notch/home indicator

## Code Style

**Example: Widget Config Model**

```dart
// models/widget_config.dart
import 'package:json_annotation/json_annotation.dart';

part 'widget_config.g.dart';

enum WidgetType { button, slider, gauge, chart }
enum ConnectionMode { wifi, ble }

@JsonSerializable()
class WidgetConfig {
  final String id;
  final String name;
  final WidgetType type;
  final ConnectionMode mode;
  
  // WiFi-specific
  final String? httpEndpoint;  // e.g., "/api/led"
  final String? httpMethod;    // "GET" or "POST"
  
  // BLE-specific
  final String? bleCharacteristic; // UUID
  
  // Widget-specific params
  final Map<String, dynamic>? params; // { "min": 0, "max": 100, "unit": "°C" }
  
  WidgetConfig({
    required this.id,
    required this.name,
    required this.type,
    required this.mode,
    this.httpEndpoint,
    this.httpMethod,
    this.bleCharacteristic,
    this.params,
  });
  
  factory WidgetConfig.fromJson(Map<String, dynamic> json) => 
      _$WidgetConfigFromJson(json);
  Map<String, dynamic> toJson() => _$WidgetConfigToJson(this);
}
```

**Conventions**:
- **Naming**: `snake_case` untuk file, `camelCase` untuk variable/function, `PascalCase` untuk class
- **Null safety**: Aktif, semua variable non-nullable kecuali explicitly `?`
- **Imports**: dart → flutter → package → relative, dipisah blank line
- **Async**: Pakai `async/await`, bukan `.then()`
- **Error handling**: Try-catch di service layer, return `Result<T, Error>` atau throw custom exception

## Testing Strategy

**Framework**: Built-in Flutter test + mockito 5.4+ untuk mocking

**Test Levels**:
1. **Unit tests** (`test/unit/`):
   - Models: JSON serialization/deserialization
   - Services: WiFi/BLE communication (mock http & BLE)
   - Providers: State changes
   - Target coverage: >80%

2. **Widget tests** (`test/widget/`):
   - UI components render correctly
   - User interaction (tap, slide) trigger callbacks
   - Target coverage: >70%

3. **Integration tests** (`test/integration/`):
   - Full flow: connect → add widget → send control → receive data
   - Mock WiFi/BLE responses
   - Minimal, focus pada critical paths

**Coverage expectations**: Overall >75%, critical paths (connection, control, monitoring) >90%

**Test naming**: `test('should [expected behavior] when [condition]', ...)`

**Example**:
```dart
// test/unit/services/wifi_service_test.dart
test('should send POST request when calling sendCommand', () async {
  final mockClient = MockClient();
  when(mockClient.post(any, body: anyNamed('body')))
      .thenAnswer((_) async => Response('{"status":"ok"}', 200));
  
  final service = WiFiService(client: mockClient);
  final result = await service.sendCommand('/api/led', {'state': 'on'});
  
  expect(result.isSuccess, true);
  verify(mockClient.post(Uri.parse('http://192.168.4.1/api/led'), 
      body: '{"state":"on"}'));
});
```

## Boundaries

**Always do**:
- Run `flutter analyze` sebelum commit
- Format code dengan `dart format`
- Handle connection errors gracefully (timeout, disconnect)
- Validate user input (IP address, UUID, endpoint)
- Save widget config ke local storage setiap perubahan
- Dispose stream subscriptions & controllers
- Request permissions (Bluetooth, Location untuk BLE) sebelum scan

**Ask first**:
- Tambah dependency baru ke `pubspec.yaml`
- Ubah data model structure (breaking change untuk saved configs)
- Implementasi authentication/security layer
- Tambah platform-specific code (Android/iOS native)
- Simpan data ke cloud/remote server

**Never do**:
- Hardcode IP address atau BLE UUID
- Skip error handling di network layer
- Block UI thread dengan synchronous operations
- Commit `pubspec.lock` conflicts tanpa resolve
- Expose sensitive data (WiFi password) di logs

## Success Criteria

**V1 dianggap selesai ketika**:

1. ✅ **Connection**:
   - User toggle WiFi/BLE mode dari UI
   - **WiFi**: App scan devices di local network (mDNS), tampilkan list IP + hostname, user pilih dan connect
   - **BLE**: App scan BLE devices, tampilkan list, user pilih device, app auto-discover services/characteristics
   - Connection status visible (connected, disconnected, reconnecting, error)
   - Auto-reconnect ketika app resume dari background (3x retry, 1s delay)

2. ✅ **Widget Management**:
   - Tombol "+" di home screen buka dialog pilih widget type (Button, Slider, Gauge, Chart)
   - Form config widget dengan field sesuai type & mode
   - **BLE widget**: User pilih characteristic dari list yang sudah di-discover
   - Widget tersimpan, tampil di draggable grid (2 kolom) di home screen
   - Long-press & drag untuk reorder widget, position disimpan
   - Long-press untuk show menu edit/delete

3. ✅ **Control Widgets**:
   - Button: tap kirim JSON `{"state": "on/off"}` via HTTP POST atau BLE write
   - Slider: drag kirim JSON `{"value": 0-100}` real-time (throttled 200ms)
   - Response dari microcontroller ditampilkan (success/error)
   - Retry 3x otomatis jika gagal, baru show error

4. ✅ **Monitoring Widgets**:
   - Gauge: polling HTTP GET atau subscribe BLE notification, tampilkan angka + unit
   - Chart: simpan data points ke sqflite, tampilkan line chart dengan data persisted
   - Update interval configurable (default 1s untuk HTTP polling, BLE notification langsung update)

5. ✅ **Persistence**:
   - Widget configs & connection settings → SharedPreferences
   - Chart data points → sqflite database
   - Widget reorder positions → SharedPreferences
   - App restart restore semua widget, positions, dan chart data terakhir

6. ✅ **Testing**:
   - Unit tests pass >80% coverage
   - Manual test dengan ESP32 real hardware: WiFi & BLE mode works, reconnect works, widget persist

7. ✅ **Build**:
   - APK build sukses, install di Android device
   - Tidak ada critical warning dari `flutter analyze`

## Out of Scope (Deferred)

V2 backlog:
- **Multiple devices**: Connect ke >1 microcontroller sekaligus — V1 cukup 1 device
- **Cloud sync**: Backup widget config ke server — V1 local only
- **User accounts**: Login/register — V1 no authentication
- **Advanced charts**: Bar, pie, scatter plot — V1 hanya line chart
- **Automation**: IF-THEN rules (jika suhu >30, nyalakan kipas) — kompleks, V2
- **History export**: Download data sensor ke CSV — V1 tidak perlu
- **iOS build & test**: V1 fokus Android dulu
- **Custom widget builder**: User bikin widget custom dengan scripting — over-engineering untuk V1
- **WiFi provisioning**: Setup WiFi microcontroller dari app (SmartConfig/BLE provisioning) — V1 assume microcontroller sudah connect ke WiFi

## Implementation Details (Resolved)

1. **WiFi Discovery**: HP user sudah connect ke WiFi (manual via Settings). App scan devices di local network menggunakan mDNS/Bonjour untuk menemukan microcontroller. Tampilkan list dengan IP + hostname.

2. **BLE Discovery**: App scan BLE devices, tampilkan list dengan nama device. User pilih device dari list, app connect dan auto-discover services/characteristics. User pilih characteristic mana yang mau dipakai di widget config.

3. **Auto-reconnect**: App di-background lalu di-resume → auto-reconnect ke last connected device. Show loading indicator saat reconnecting. Gagal reconnect → tampilkan error, user bisa manual retry.

4. **Retry Policy**: HTTP request atau BLE write gagal → retry 3x dengan delay 1 second antar retry. Setelah 3x tetap gagal → show error message ke user.

5. **Data Persistence**: 
   - Widget config (nama, endpoint, params) → persist ke SharedPreferences
   - Chart data (sensor readings) → persist ke local storage (sqflite atau Hive)
   - App restart → restore widget config dan chart data terakhir

6. **Widget Layout**: Draggable grid (2 kolom di portrait, 3-4 di landscape). User long-press & drag untuk reorder. Position order disimpan di config.
