import 'package:flutter/foundation.dart' show debugPrint;
import 'dart:async';
import 'dart:convert';

import 'package:flutter_blue_plus/flutter_blue_plus.dart';

/// BLE device info
class BLEDeviceInfo {
  final String id;
  final String name;
  final int rssi;

  BLEDeviceInfo({required this.id, required this.name, required this.rssi});

  String get displayName => name.isNotEmpty ? name : 'Unknown Device';
}

/// BLE service for Bluetooth Low Energy communication
class BLEService {
  BluetoothDevice? _connectedDevice;
  final Map<String, BluetoothCharacteristic> _characteristics = {};

  static const int _maxRetries = 3;
  static const Duration _retryDelay = Duration(seconds: 1);
  static const Duration _connectTimeout = Duration(seconds: 10);

  /// Check if connected
  bool get isConnected => _connectedDevice != null;

  /// Get connected device
  BluetoothDevice? get connectedDevice => _connectedDevice;

  // ==================== Device Scan ====================

  /// Scan for BLE devices
  Future<List<BLEDeviceInfo>> scanDevices({
    Duration timeout = const Duration(seconds: 10), // Increased from 5s
  }) async {
    final List<BLEDeviceInfo> devices = [];
    final Set<String> deviceIds = {};

    debugPrint('[BLE] Starting scan...');

    // Check if Bluetooth is available
    if (!await FlutterBluePlus.isSupported) {
      debugPrint('[BLE] ERROR: Bluetooth not supported');
      throw Exception('Bluetooth not supported on this device');
    }

    // Check if Bluetooth is turned on
    final adapterState = await FlutterBluePlus.adapterState.first;
    debugPrint('[BLE] Adapter state: $adapterState');
    if (adapterState != BluetoothAdapterState.on) {
      throw Exception('Bluetooth is turned off. Please turn it on.');
    }

    // Start scan (no filter, include all devices)
    debugPrint('[BLE] Starting ${timeout.inSeconds}s scan...');
    await FlutterBluePlus.startScan(
      timeout: timeout,
      androidUsesFineLocation: true,
    );

    // Listen to scan results
    final subscription = FlutterBluePlus.scanResults.listen((results) {
      debugPrint('[BLE] Got ${results.length} scan results');

      for (ScanResult result in results) {
        final deviceId = result.device.remoteId.toString();

        // Avoid duplicates
        if (!deviceIds.contains(deviceId)) {
          deviceIds.add(deviceId);

          // Get name from platformName or advertisementName
          String deviceName = result.device.platformName;
          if (deviceName.isEmpty && result.advertisementData.advName.isNotEmpty) {
            deviceName = result.advertisementData.advName;
          }
          if (deviceName.isEmpty) {
            deviceName = 'Unknown Device';
          }

          debugPrint('[BLE] Device: $deviceName | ID: $deviceId | RSSI: ${result.rssi}');
          debugPrint('[BLE]   platformName: "${result.device.platformName}"');
          debugPrint('[BLE]   advName: "${result.advertisementData.advName}"');

          devices.add(
            BLEDeviceInfo(
              id: deviceId,
              name: deviceName,
              rssi: result.rssi,
            ),
          );
        }
      }
    });

    // Wait for scan to complete
    await Future.delayed(timeout);

    // Stop scan
    await FlutterBluePlus.stopScan();
    await subscription.cancel();

    debugPrint('[BLE] Scan complete. Found ${devices.length} unique devices');
    return devices;
  }

  /// Stop ongoing scan
  Future<void> stopScan() async {
    try {
      await FlutterBluePlus.stopScan();
    } catch (_) {
      // Ignore if already stopped
    }
  }

  // ==================== Connection ====================

  /// Connect to BLE device with retry logic
  Future<void> connect(String deviceId) async {
    int attempts = 0;
    Exception? lastException;

    while (attempts < _maxRetries) {
      try {
        // Find device
        final device = BluetoothDevice.fromId(deviceId);

        // Connect
        await device.connect(timeout: _connectTimeout);

        // Wait for connection to be established
        await device.connectionState
            .firstWhere((state) => state == BluetoothConnectionState.connected)
            .timeout(_connectTimeout);

        _connectedDevice = device;
        return;
      } on TimeoutException catch (e) {
        lastException = Exception('Connection timeout: ${e.message}');
        attempts++;
        if (attempts < _maxRetries) {
          await Future.delayed(_retryDelay);
        }
      } catch (e) {
        lastException = Exception('Connection failed: $e');
        attempts++;
        if (attempts < _maxRetries) {
          await Future.delayed(_retryDelay);
        }
      }
    }

    throw lastException ??
        Exception('Failed to connect after $_maxRetries attempts');
  }

  /// Disconnect from device
  Future<void> disconnect() async {
    if (_connectedDevice != null) {
      await _connectedDevice!.disconnect();
      _connectedDevice = null;
      _characteristics.clear();
    }
  }

  // ==================== Service Discovery ====================

  /// Discover services and characteristics
  Future<Map<String, List<String>>> discoverServices() async {
    if (_connectedDevice == null) {
      throw Exception('Not connected to any device');
    }

    final Map<String, List<String>> services = {};

    try {
      // Discover services
      final List<BluetoothService> discoveredServices = await _connectedDevice!
          .discoverServices();

      // Map services and characteristics
      for (BluetoothService service in discoveredServices) {
        final serviceUuid = service.uuid.toString();
        final List<String> characteristicUuids = [];

        for (BluetoothCharacteristic characteristic
            in service.characteristics) {
          final charUuid = characteristic.uuid.toString();
          characteristicUuids.add(charUuid);

          // Cache characteristic for later use
          _characteristics[charUuid] = characteristic;
        }

        services[serviceUuid] = characteristicUuids;
      }

      return services;
    } catch (e) {
      throw Exception('Failed to discover services: $e');
    }
  }

  // ==================== Characteristic Operations ====================

  /// Read characteristic
  Future<List<int>> readCharacteristic(String characteristicUuid) async {
    final characteristic = _getCharacteristic(characteristicUuid);

    try {
      return await characteristic.read();
    } catch (e) {
      throw Exception('Failed to read characteristic: $e');
    }
  }

  /// Write characteristic with retry logic
  Future<void> writeCharacteristic(
    String characteristicUuid,
    List<int> data, {
    bool withResponse = true,
  }) async {
    final characteristic = _getCharacteristic(characteristicUuid);

    int attempts = 0;
    Exception? lastException;

    while (attempts < _maxRetries) {
      try {
        await characteristic.write(data, withoutResponse: !withResponse);
        return;
      } catch (e) {
        lastException = Exception('Write failed: $e');
        attempts++;
        if (attempts < _maxRetries) {
          await Future.delayed(_retryDelay);
        }
      }
    }

    throw lastException ??
        Exception('Failed to write after $_maxRetries attempts');
  }

  /// Write JSON data to characteristic
  Future<void> writeJson(
    String characteristicUuid,
    Map<String, dynamic> data,
  ) async {
    final jsonString = jsonEncode(data);
    final bytes = utf8.encode(jsonString);
    await writeCharacteristic(characteristicUuid, bytes);
  }

  /// Write custom payload for pushbutton widget
  /// Similar to writeJson but explicit naming for pushbutton use case
  Future<void> writeCustomPayload(
    String characteristicUuid,
    Map<String, dynamic> payload,
  ) async {
    final jsonString = jsonEncode(payload);
    final bytes = utf8.encode(jsonString);
    await writeCharacteristic(characteristicUuid, bytes);
  }

  /// Subscribe to characteristic notifications
  Stream<List<int>> subscribeCharacteristic(String characteristicUuid) {
    final characteristic = _getCharacteristic(characteristicUuid);

    // Enable notifications
    characteristic.setNotifyValue(true);

    return characteristic.lastValueStream;
  }

  /// Subscribe and decode as JSON
  Stream<Map<String, dynamic>> subscribeJson(String characteristicUuid) {
    return subscribeCharacteristic(characteristicUuid).map((bytes) {
      final jsonString = utf8.decode(bytes);
      return jsonDecode(jsonString) as Map<String, dynamic>;
    });
  }

  // ==================== Helper Methods ====================

  /// Get cached characteristic or throw error
  BluetoothCharacteristic _getCharacteristic(String uuid) {
    if (_connectedDevice == null) {
      throw Exception('Not connected to any device');
    }

    final characteristic = _characteristics[uuid];
    if (characteristic == null) {
      throw Exception(
        'Characteristic $uuid not found. Call discoverServices first.',
      );
    }

    return characteristic;
  }

  // ==================== Cleanup ====================

  /// Dispose resources
  Future<void> dispose() async {
    await disconnect();
    _characteristics.clear();
  }
}
