import 'package:flutter/foundation.dart' show debugPrint;
import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter_bluetooth_serial/flutter_bluetooth_serial.dart';

import 'line_buffer.dart';

/// Classic Bluetooth device info
class ClassicBTDeviceInfo {
  final String address;
  final String name;
  final bool isBonded;

  ClassicBTDeviceInfo({
    required this.address,
    required this.name,
    required this.isBonded,
  });

  String get displayName => name.isNotEmpty ? name : 'Unknown Device';
}

/// Classic Bluetooth service for SPP communication
class ClassicBTService {
  BluetoothConnection? _connection;
  StreamSubscription<Uint8List>? _dataSubscription;
  final StreamController<String> _dataController =
      StreamController<String>.broadcast();
  final StreamController<bool> _connectionStateController =
      StreamController<bool>.broadcast();
  final StreamController<String> _lineController =
      StreamController<String>.broadcast();
  final LineBuffer _lineBuffer = LineBuffer();
  bool _manualDisconnect = false;

  static const Duration _connectTimeout = Duration(seconds: 10);

  /// Payload JSON terakhir yang diterima dari device. Stream broadcast tidak
  /// menyimpan history, jadi widget config perlu ini untuk probe tanpa
  /// menunggu siklus kirim ESP32 berikutnya.
  Map<String, dynamic>? _lastJsonPayload;
  Map<String, dynamic>? get lastJsonPayload => _lastJsonPayload;

  /// Check if connected
  bool get isConnected => _connection != null && _connection!.isConnected;

  /// Data stream
  Stream<String> get dataStream => _dataController.stream;

  /// Stream baris lengkap (dipisah newline `\n`) dari perangkat.
  /// Chunk yang terpotong diakumulasi dulu oleh line buffer.
  Stream<String> get lineStream => _lineController.stream;

  /// Connection state stream (true = connected, false = lost)
  Stream<bool> get connectionStateStream => _connectionStateController.stream;

  // ==================== Device Scan ====================

  /// Scan for Classic Bluetooth devices (bonded + discovery)
  Future<List<ClassicBTDeviceInfo>> scanDevices({
    Duration timeout = const Duration(seconds: 10),
  }) async {
    final List<ClassicBTDeviceInfo> devices = [];
    final Set<String> deviceAddresses = {};

    debugPrint('[Classic BT] Starting scan...');

    // Check if Bluetooth is available
    final isAvailable = await FlutterBluetoothSerial.instance.isAvailable;
    if (isAvailable == null || !isAvailable) {
      debugPrint('[Classic BT] ERROR: Bluetooth not available');
      throw Exception('Bluetooth not available on this device');
    }

    // Check if Bluetooth is enabled
    final isEnabled = await FlutterBluetoothSerial.instance.isEnabled;
    debugPrint('[Classic BT] Bluetooth enabled: $isEnabled');
    if (isEnabled == null || !isEnabled) {
      throw Exception('Bluetooth is turned off. Please turn it on.');
    }

    // Get bonded devices first
    debugPrint('[Classic BT] Getting bonded devices...');
    final bondedDevices =
        await FlutterBluetoothSerial.instance.getBondedDevices();

    for (var device in bondedDevices) {
      if (!deviceAddresses.contains(device.address)) {
        deviceAddresses.add(device.address);
        final deviceInfo = ClassicBTDeviceInfo(
          address: device.address,
          name: device.name ?? 'Unknown',
          isBonded: true,
        );
        devices.add(deviceInfo);
        debugPrint('[Classic BT] Bonded device: ${deviceInfo.name} (${deviceInfo.address})');
      }
    }

    // Start discovery for nearby devices
    debugPrint('[Classic BT] Starting discovery...');
    final completer = Completer<void>();

    final discoverySubscription =
        FlutterBluetoothSerial.instance.startDiscovery().listen(
      (result) {
        if (!deviceAddresses.contains(result.device.address)) {
          deviceAddresses.add(result.device.address);
          final deviceInfo = ClassicBTDeviceInfo(
            address: result.device.address,
            name: result.device.name ?? 'Unknown',
            isBonded: result.device.isBonded,
          );
          devices.add(deviceInfo);
          debugPrint('[Classic BT] Discovered device: ${deviceInfo.name} (${deviceInfo.address})');
        }
      },
      onDone: () {
        debugPrint('[Classic BT] Discovery completed');
        if (!completer.isCompleted) {
          completer.complete();
        }
      },
      onError: (error) {
        debugPrint('[Classic BT] Discovery error: $error');
        if (!completer.isCompleted) {
          completer.completeError(error);
        }
      },
    );

    // Wait for discovery to complete or timeout
    try {
      await completer.future.timeout(timeout);
    } catch (e) {
      debugPrint('[Classic BT] Discovery timeout or error: $e');
    }

    await discoverySubscription.cancel();
    debugPrint('[Classic BT] Scan complete. Found ${devices.length} devices');

    return devices;
  }

  // ==================== Connection ====================

  /// Connect to Classic Bluetooth device
  Future<void> connect(String address) async {
    debugPrint('[Classic BT] Connecting to $address...');

    try {
      _connection = await BluetoothConnection.toAddress(address)
          .timeout(_connectTimeout);

      debugPrint('[Classic BT] Connected successfully');
      _manualDisconnect = false;
      _connectionStateController.add(true);

      // Listen to incoming data
      _lineBuffer.clear();
      _dataSubscription = _connection!.input!.listen(
        (Uint8List data) {
          final message = utf8.decode(data, allowMalformed: true);
          debugPrint('[Classic BT] Received: $message');
          _dataController.add(message);
          for (final line in _lineBuffer.addChunk(message)) {
            _lineController.add(line);
            _lastJsonPayload = _tryDecodeJsonLine(line) ?? _lastJsonPayload;
          }
        },
        onDone: () {
          debugPrint('[Classic BT] Connection closed');
          _lineBuffer.clear();
          _handleUnexpectedClose();
        },
        onError: (error) {
          debugPrint('[Classic BT] Connection error: $error');
          _lineBuffer.clear();
          _handleUnexpectedClose();
        },
      );
    } catch (e) {
      debugPrint('[Classic BT] Connection failed: $e');
      rethrow;
    }
  }

  /// Handle connection closed/error unexpectedly
  void _handleUnexpectedClose() {
    _dataSubscription?.cancel();
    _dataSubscription = null;
    _connection?.close();
    _connection = null;

    if (!_manualDisconnect) {
      debugPrint('[Classic BT] Unexpected disconnect detected');
      _connectionStateController.add(false);
    }
  }

  /// Coba decode satu baris sebagai objek JSON; null kalau bukan JSON valid.
  Map<String, dynamic>? _tryDecodeJsonLine(String line) {
    final trimmed = line.trim();
    if (!trimmed.startsWith('{') || !trimmed.endsWith('}')) return null;
    try {
      final decoded = jsonDecode(trimmed);
      return decoded is Map ? Map<String, dynamic>.from(decoded) : null;
    } catch (_) {
      return null;
    }
  }

  /// Disconnect from device
  Future<void> disconnect() async {
    debugPrint('[Classic BT] Disconnecting...');
    _manualDisconnect = true;

    await _dataSubscription?.cancel();
    _dataSubscription = null;
    _lineBuffer.clear();

    await _connection?.close();
    _connection = null;

    debugPrint('[Classic BT] Disconnected');
  }

  // ==================== Communication ====================

  /// Send data to connected device
  Future<void> sendData(String data) async {
    if (!isConnected) {
      throw Exception('Not connected to any device');
    }

    try {
      debugPrint('[Classic BT] Sending: $data');
      final bytes = Uint8List.fromList(utf8.encode(data));
      _connection!.output.add(bytes);
      await _connection!.output.allSent; // Kembalikan await untuk stabilitas
      debugPrint('[Classic BT] Data sent');
    } catch (e) {
      debugPrint('[Classic BT] Send error: $e');
      rethrow;
    }
  }

  /// Send JSON command
  Future<void> sendCommand(Map<String, dynamic> command) async {
    final jsonString = jsonEncode(command);
    await sendData('$jsonString\n');
  }

  // ==================== Cleanup ====================

  void dispose() {
    _manualDisconnect = true;
    _dataSubscription?.cancel();
    _connection?.close();
    _dataController.close();
    _lineController.close();
    _connectionStateController.close();
  }
}
