import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../models/connection_config.dart';
import '../services/wifi_service.dart';
import '../services/ble_service.dart';
import '../services/classic_bt_service.dart';
import '../services/storage_service.dart';

/// Connection state enum
enum ConnectionState {
  disconnected,
  connecting,
  connected,
  reconnecting,
  error,
}

/// Connection provider manages WiFi/BLE/Classic BT connection state
class ConnectionProvider extends ChangeNotifier {
  final WiFiService _wifiService;
  final BLEService _bleService;
  final ClassicBTService _classicBTService;
  final StorageService _storageService;

  ConnectionMode _mode = ConnectionMode.ble;
  ConnectionState _state = ConnectionState.disconnected;
  String? _errorMessage;
  ConnectionConfig? _lastConfig;

  // Auto-detected endpoints
  String _controlEndpoint = '/control'; // Default
  String _sensorEndpoint = '/sensor';   // Default

  // Device lists
  List<DeviceInfo> _wifiDevices = [];
  List<BLEDeviceInfo> _bleDevices = [];
  List<ClassicBTDeviceInfo> _classicBTDevices = [];
  bool _isScanning = false;
  bool _manualDisconnect = false;
  StreamSubscription<bool>? _classicConnSub;

  ConnectionProvider({
    required this._wifiService,
    required this._bleService,
    required this._classicBTService,
    required this._storageService,
  }) {
    _classicConnSub = _classicBTService.connectionStateStream.listen(
      _onClassicConnectionChanged,
    );
    _loadModePreference();
    _loadLastConnection(); // Load last connection config too
  }

  /// Handle Classic BT unexpected disconnect
  void _onClassicConnectionChanged(bool connected) {
    if (connected) return;
    if (_manualDisconnect) return;
    if (_mode != ConnectionMode.classicBT) return;
    if (_state != ConnectionState.connected) return;

    debugPrint('[ConnectionProvider] Classic BT terputus, mencoba reconnect...');
    autoReconnect();
  }

  // Load saved mode preference
  Future<void> _loadModePreference() async {
    final savedMode = await _storageService.getModePreference();
    if (savedMode != null) {
      _mode = savedMode;
      notifyListeners();
    }
  }

  // ==================== Getters ====================

  ConnectionMode get mode => _mode;
  ConnectionState get state => _state;
  String? get errorMessage => _errorMessage;
  ConnectionConfig? get lastConfig => _lastConfig;

  /// Status koneksi akurat: untuk Classic BT cek socket-nya juga, bukan hanya
  /// flag state (socket bisa putus tanpa sempat mengubah state).
  bool get isConnected =>
      _state == ConnectionState.connected &&
      (_mode != ConnectionMode.classicBT || _classicBTService.isConnected);

  List<DeviceInfo> get wifiDevices => _wifiDevices;
  List<BLEDeviceInfo> get bleDevices => _bleDevices;
  List<ClassicBTDeviceInfo> get classicBTDevices => _classicBTDevices;
  bool get isScanning => _isScanning;
  String? get connectedDeviceName {
    if (!isConnected || _lastConfig == null) return null;
    return _lastConfig!.getDisplayName();
  }

  // Auto-detected endpoints
  String get controlEndpoint => _controlEndpoint;
  String get sensorEndpoint => _sensorEndpoint;

  /// Raw data stream dari Classic BT (satu pesan per event)
  Stream<String> get classicBTDataStream => _classicBTService.dataStream;

  /// Stream baris lengkap dari Classic BT (dipisah newline, aman dari chunk pecah)
  Stream<String> get classicBTLineStream => _classicBTService.lineStream;

  /// Payload JSON terakhir yang diterima dari Classic BT (tanpa menunggu stream)
  Map<String, dynamic>? get classicBTLastJsonPayload =>
      _classicBTService.lastJsonPayload;

  /// Stream JSON dari characteristic BLE
  Stream<Map<String, dynamic>> bleJsonStream(String characteristicUuid) =>
      _bleService.subscribeJson(characteristicUuid);

  /// Ambil data sensor WiFi sekali dari endpoint
  Future<Map<String, dynamic>> fetchSensorOnce(String endpoint) =>
      _wifiService.sendGet(endpoint);

  // ==================== Mode Toggle ====================

  /// Toggle between WiFi and BLE mode
  void toggleMode() {
    if (_state == ConnectionState.connected) {
      disconnect();
    }
    _mode = _mode == ConnectionMode.wifi
        ? ConnectionMode.ble
        : ConnectionMode.wifi;
    _clearDeviceList();
    notifyListeners();
  }

  /// Set connection mode explicitly
  void setMode(ConnectionMode mode) {
    if (_mode != mode) {
      if (_state == ConnectionState.connected) {
        disconnect();
      }
      _mode = mode;
      _clearDeviceList();
      // Save mode preference
      _storageService.saveModePreference(mode);
      notifyListeners();
    }
  }

  // ==================== Device Scanning ====================

  /// Scan for devices based on current mode
  Future<void> scanDevices() async {
    if (_isScanning) return;

    _isScanning = true;
    _errorMessage = null;
    notifyListeners();

    try {
      if (_mode == ConnectionMode.wifi) {
        // Scan WiFi networks first (current network info)
        final wifiNetworks = await _wifiService.scanWiFiNetworks();

        // Convert WiFi network info to DeviceInfo
        _wifiDevices = wifiNetworks.map((network) {
          return DeviceInfo(
            ip: network['ip'] as String,
            hostname: network['ssid'] as String,
            isAP: true,
          );
        }).toList();

        // Notify immediately with WiFi network info
        _isScanning = false;
        notifyListeners();

        // Then scan mDNS devices in background (tidak block UI, ignore error)
        _wifiService.scanDevices().then((mdnsDevices) {
          _wifiDevices.addAll(mdnsDevices);
          notifyListeners();
        }).catchError((e) {
          debugPrint('[ConnectionProvider] mDNS scan error (ignored): $e');
          // Don't set error message - WiFi network info already available
        });

        return; // Exit early, mDNS runs in background
      } else {
        // Scan both BLE and Classic BT in parallel
        debugPrint('[ConnectionProvider] Scanning BLE + Classic BT...');
        final results = await Future.wait([
          _bleService.scanDevices(),
          _classicBTService.scanDevices(),
        ]);
        _bleDevices = results[0] as List<BLEDeviceInfo>;
        _classicBTDevices = results[1] as List<ClassicBTDeviceInfo>;
        debugPrint('[ConnectionProvider] BLE: ${_bleDevices.length}, Classic: ${_classicBTDevices.length}');
      }
    } catch (e) {
      _errorMessage = 'Scan failed: $e';
      debugPrint('[ConnectionProvider] Scan error: $e');
    } finally {
      _isScanning = false;
      notifyListeners();
    }
  }

  // ==================== Connection ====================

  /// Connect to WiFi device
  Future<void> connectWiFi(String ip, {String? hostname, int port = 80}) async {
    _setState(ConnectionState.connecting);
    _errorMessage = null;

    try {
      _wifiService.setBaseUrl(ip, port: port);

      // Test connection
      final success = await _wifiService.testConnection();
      if (!success) {
        throw Exception('Connection test failed');
      }

      _lastConfig = ConnectionConfig(
        mode: ConnectionMode.wifi,
        wifiIP: ip,
        wifiHostname: hostname,
      );

      await _storageService.saveConnectionConfig(_lastConfig!);
      _setState(ConnectionState.connected);

      // Auto-detect endpoints after successful connection
      await _detectEndpoints();
    } catch (e) {
      _errorMessage = 'WiFi connection failed: $e';
      _setState(ConnectionState.error);
      _wifiService.disconnect();
      rethrow;
    }
  }

  /// Connect to BLE device
  Future<void> connectBLE(String deviceId, String deviceName) async {
    _setState(ConnectionState.connecting);
    _errorMessage = null;

    try {
      await _bleService.connect(deviceId);

      // Discover services
      await _bleService.discoverServices();

      _lastConfig = ConnectionConfig(
        mode: ConnectionMode.ble,
        bleDeviceId: deviceId,
        bleDeviceName: deviceName,
      );

      await _storageService.saveConnectionConfig(_lastConfig!);
      _setState(ConnectionState.connected);
    } catch (e) {
      _errorMessage = 'BLE connection failed: $e';
      _setState(ConnectionState.error);
      await _bleService.disconnect();
      rethrow;
    }
  }

  /// Connect to Classic Bluetooth device
  Future<void> connectClassicBT(String address, String deviceName) async {
    // Berhentikan scan sebelum koneksi
    if (_isScanning) {
      _isScanning = false;
      await _bleService.stopScan();
      notifyListeners();
    }

    _setState(ConnectionState.connecting);
    _errorMessage = null;
    _mode = ConnectionMode.classicBT; // Fix: Ensure mode is updated

    try {
      await _classicBTService.connect(address);

      // Socket bisa tertutup sesaat setelah connect (sebelum state di-set
      // connected, sehingga event disconnect diabaikan). Cek di sini.
      if (!_classicBTService.isConnected) {
        throw Exception('Koneksi Classic BT langsung terputus setelah tersambung');
      }

      _lastConfig = ConnectionConfig(
        mode: ConnectionMode.classicBT,
        bleDeviceId: address,
        bleDeviceName: deviceName,
      );

      await _storageService.saveConnectionConfig(_lastConfig!);
      _setState(ConnectionState.connected);
    } catch (e) {
      _errorMessage = 'Classic BT connection failed: $e';
      _setState(ConnectionState.error);
      await _classicBTService.disconnect();
      rethrow;
    }
  }

  /// Connect to device (generic)
  Future<void> connect(dynamic device) async {
    if (_mode == ConnectionMode.wifi) {
      final wifiDevice = device as DeviceInfo;
      await connectWiFi(
        wifiDevice.ip,
        hostname: wifiDevice.hostname,
        port: wifiDevice.port ?? 80,
      );
    } else {
      final bleDevice = device as BLEDeviceInfo;
      await connectBLE(bleDevice.id, bleDevice.name);
    }
  }

  /// Disconnect from device
  Future<void> disconnect() async {
    debugPrint('[DEBUG] Disconnect called, mode: $_mode');

    // Set manual disconnect flag first
    _manualDisconnect = true;

    if (_mode == ConnectionMode.wifi) {
      debugPrint('[DEBUG] Calling WiFi disconnect');
      _wifiService.disconnect();
    } else if (_mode == ConnectionMode.ble) {
      debugPrint('[DEBUG] Calling BLE disconnect');
      await _bleService.disconnect();
    } else if (_mode == ConnectionMode.classicBT) {
      debugPrint('[DEBUG] Calling Classic BT disconnect');
      await _classicBTService.disconnect();
    }

    // Clear last config to prevent auto-reconnect
    _lastConfig = null;
    await _storageService.clearConnectionConfig();

    _setState(ConnectionState.disconnected);
    _errorMessage = null;
    debugPrint('[DEBUG] Disconnect state updated, lastConfig cleared');

    // Reset manual disconnect flag after a delay to avoid race condition
    Future.delayed(const Duration(seconds: 2), () {
      _manualDisconnect = false;
    });
  }

  // ==================== Auto-reconnect ====================

  /// Auto-reconnect to last connected device
  Future<void> autoReconnect() async {
    if (_lastConfig == null) return;

    _setState(ConnectionState.reconnecting);
    _errorMessage = null;

    int attempts = 0;
    const maxAttempts = 3;

    while (attempts < maxAttempts) {
      try {
        if (_lastConfig!.mode == ConnectionMode.wifi) {
          await connectWiFi(
            _lastConfig!.wifiIP!,
            hostname: _lastConfig!.wifiHostname,
          );
          return;
        } else if (_lastConfig!.mode == ConnectionMode.ble) {
          await connectBLE(
            _lastConfig!.bleDeviceId!,
            _lastConfig!.bleDeviceName ?? 'Unknown',
          );
          return;
        } else if (_lastConfig!.mode == ConnectionMode.classicBT) {
          await connectClassicBT(
            _lastConfig!.bleDeviceId!,
            _lastConfig!.bleDeviceName ?? 'Unknown',
          );
          return;
        } else {
          return;
        }
      } catch (e) {
        attempts++;
        if (attempts < maxAttempts) {
          await Future.delayed(const Duration(seconds: 1));
        } else {
          // Reset lastConfig if auto-reconnect fails after multiple attempts
          _lastConfig = null;
          await _storageService.clearConnectionConfig(); // Clear from storage too
          _errorMessage = 'Auto-reconnect failed: $e';
          _setState(ConnectionState.error);
        }
      }
    }
  }

  // ==================== Helper Methods ====================

  /// Auto-detect control and sensor endpoints
  Future<void> _detectEndpoints() async {
    debugPrint('[ConnectionProvider] Auto-detecting endpoints...');

    // List of common control endpoints to try
    final controlEndpoints = ['/control', '/api/control', '/led', '/device', '/cmd'];
    // List of common sensor endpoints to try
    final sensorEndpoints = ['/sensor', '/api/sensor', '/data', '/read', '/status'];

    // Detect control endpoint
    for (final endpoint in controlEndpoints) {
      try {
        final response = await _wifiService.sendPost(endpoint, {'test': true});
        if (response['status'] == 'ok' || response.containsKey('error') == false) {
          _controlEndpoint = endpoint;
          debugPrint('[ConnectionProvider] Control endpoint detected: $endpoint');
          break;
        }
      } catch (e) {
        // Try next endpoint
      }
    }

    // Detect sensor endpoint
    for (final endpoint in sensorEndpoints) {
      try {
        final response = await _wifiService.sendGet(endpoint);
        if (response.containsKey('value') || response['status'] == 'ok') {
          _sensorEndpoint = endpoint;
          debugPrint('[ConnectionProvider] Sensor endpoint detected: $endpoint');
          break;
        }
      } catch (e) {
        // Try next endpoint
      }
    }

    debugPrint('[ConnectionProvider] Final endpoints - Control: $_controlEndpoint, Sensor: $_sensorEndpoint');
    notifyListeners();
  }

  /// Load last connection from storage
  // Load last connection from storage
  Future<void> _loadLastConnection() async {
    _lastConfig = await _storageService.loadConnectionConfig();
    if (_lastConfig != null) {
      // Don't override _mode here, let _loadModePreference handle it
      notifyListeners();
    }
  }

  /// Set connection state
  void _setState(ConnectionState state) {
    _state = state;
    notifyListeners();
  }

  /// Clear device list
  void _clearDeviceList() {
    _wifiDevices = [];
    _bleDevices = [];
  }

  // ==================== Cleanup ====================

  @override
  void dispose() {
    _classicConnSub?.cancel();
    _wifiService.dispose();
    _bleService.dispose();
    super.dispose();
  }
}
