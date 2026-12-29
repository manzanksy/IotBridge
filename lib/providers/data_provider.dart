import 'dart:async';
import 'dart:convert';

import 'package:material_ui/material_ui.dart';

import '../models/widget_config.dart';
import '../models/sensor_data.dart';
import '../models/dual_sensor_data.dart';
import '../models/connection_config.dart';
import '../services/wifi_service.dart';
import '../services/ble_service.dart';
import '../services/classic_bt_service.dart';
import '../services/database_service.dart';

/// Data provider manages real-time sensor data and control commands
class DataProvider extends ChangeNotifier {
  final WiFiService _wifiService;
  final BLEService _bleService;
  final ClassicBTService _classicBTService;
  final DatabaseService _databaseService;

  // Stream controllers for each widget
  final Map<String, StreamController<SensorData>> _dataControllers = {};

  // Stream controllers for dual-value sensors (DHT)
  final Map<String, StreamController<DualSensorData>> _dualDataControllers = {};

  // Polling timers for HTTP GET monitoring widgets
  final Map<String, Timer> _pollingTimers = {};

  // BLE notification subscriptions
  final Map<String, StreamSubscription> _bleSubscriptions = {};

  static const Duration _defaultPollingInterval = Duration(seconds: 1);
  static const Duration _throttleDelay = Duration(milliseconds: 200);

  // Throttle state for control widgets
  final Map<String, DateTime> _lastCommandTime = {};

  DataProvider({
    required this._wifiService,
    required this._bleService,
    required this._classicBTService,
    required this._databaseService,
  });

  // ==================== Stream Management ====================

  /// Get data stream for a widget
  Stream<SensorData> getDataStream(String widgetId) {
    if (!_dataControllers.containsKey(widgetId)) {
      _dataControllers[widgetId] = StreamController<SensorData>.broadcast();
    }
    return _dataControllers[widgetId]!.stream;
  }

  /// Get dual data stream for DHT-like sensors
  Stream<DualSensorData> getDualDataStream(String widgetId) {
    if (!_dualDataControllers.containsKey(widgetId)) {
      _dualDataControllers[widgetId] = StreamController<DualSensorData>.broadcast();
    }
    return _dualDataControllers[widgetId]!.stream;
  }

  /// Start monitoring for a widget
  Future<void> startMonitoring(WidgetConfig config) async {
    final widgetId = config.id;

    // Stop existing monitoring if any
    stopMonitoring(widgetId);

    if (config.mode == ConnectionMode.wifi) {
      _startWiFiMonitoring(config);
    } else if (config.mode == ConnectionMode.ble) {
      await _startBLEMonitoring(config);
    } else if (config.mode == ConnectionMode.classicBT) {
      _startClassicBTMonitoring(config);
    }
  }

  /// Stop monitoring for a widget
  void stopMonitoring(String widgetId) {
    // Cancel polling timer
    _pollingTimers[widgetId]?.cancel();
    _pollingTimers.remove(widgetId);

    // Cancel BLE subscription
    _bleSubscriptions[widgetId]?.cancel();
    _bleSubscriptions.remove(widgetId);
  }

  // ==================== WiFi Monitoring ====================

  void _startWiFiMonitoring(WidgetConfig config) {
    if (config.httpMethod?.toUpperCase() != 'GET') return;
    if (config.httpEndpoint == null) return;

    final interval = _getPollingInterval(config);

    _pollingTimers[config.id] = Timer.periodic(interval, (timer) async {
      try {
        final response = await _wifiService.sendGet(config.httpEndpoint!);

        // DIAGNOSTIC LOG
        debugPrint('[DataProvider] Raw response from ${config.httpEndpoint}: $response');

        // Try parse dual sensor first (DHT) kalau widget dikonfigurasi dual
        if (_isDualConfig(config)) {
          final dualData = _parseDualSensorData(config.id, response, config.params);
          if (dualData != null) {
            _emitDualData(dualData);
            debugPrint('[DataProvider] [OK] Dual data emitted: ${dualData.value1} ${dualData.unit1}, ${dualData.value2} ${dualData.unit2}');
            return;
          }
        }

        // Fallback to single sensor
        final data = _parseSensorData(config.id, response, config.params);

        if (data != null) {
          _emitData(data);
          await _databaseService.insertData(data);
          debugPrint('[DataProvider] [OK] Data emitted: ${data.value} ${data.unit}');
        } else {
          debugPrint('[DataProvider] [X] Parsing returned null');
        }
      } catch (e) {
        debugPrint('[DataProvider] [X] Polling error: $e');
      }
    });
  }

  // ==================== BLE Monitoring ====================

  Future<void> _startBLEMonitoring(WidgetConfig config) async {
    if (config.bleCharacteristic == null) return;

    try {
      final subscription = _bleService
          .subscribeJson(config.bleCharacteristic!)
          .listen((json) async {
            // Try parse dual sensor first (DHT) kalau widget dikonfigurasi dual
            if (_isDualConfig(config)) {
              final dualData = _parseDualSensorData(config.id, json, config.params);
              if (dualData != null) {
                _emitDualData(dualData);
                debugPrint('[DataProvider] [OK] BLE Dual data: ${dualData.value1} ${dualData.unit1}, ${dualData.value2} ${dualData.unit2}');
                return;
              }
            }

            // Fallback to single sensor
            final data = _parseSensorData(config.id, json, config.params);

            if (data != null) {
              _emitData(data);
              await _databaseService.insertData(data);
            }
          });

      _bleSubscriptions[config.id] = subscription;
    } catch (e) {
      // Handle subscription error
    }
  }

  // ==================== Classic BT Monitoring ====================

  void _startClassicBTMonitoring(WidgetConfig config) {
    try {
      // Pakai lineStream (baris lengkap hasil LineBuffer) supaya chunk JSON
      // yang terpotong di tengah tidak membuat jsonDecode gagal.
      final subscription = _classicBTService.lineStream.listen((message) async {
        // Parse JSON dari string yang diterima
        try {
          final json = jsonDecode(message) as Map<String, dynamic>;

          // Try parse dual sensor first (DHT) kalau widget dikonfigurasi dual
          if (_isDualConfig(config)) {
            final dualData = _parseDualSensorData(config.id, json, config.params);
            if (dualData != null) {
              _emitDualData(dualData);
              debugPrint('[DataProvider] [OK] Classic BT Dual data: ${dualData.value1} ${dualData.unit1}, ${dualData.value2} ${dualData.unit2}');
              return;
            }
          }

          // Fallback to single sensor
          final data = _parseSensorData(config.id, json, config.params);

          if (data != null) {
            _emitData(data);
            await _databaseService.insertData(data);
          }
        } catch (e) {
          // Bukan JSON, skip
        }
      });

      _bleSubscriptions[config.id] = subscription;
    } catch (e) {
      // Handle subscription error
    }
  }

  // ==================== Control Commands ====================

  /// Execute pushbutton command (press) - send custom payload
  Future<void> executePushbutton(WidgetConfig config) async {
    if (config.type != WidgetType.pushbutton) {
      throw Exception('Not a pushbutton widget');
    }

    // Payload opsional - default {"state": "on"} kalau user tidak isi
    final payload = config.customPayload ?? const <String, dynamic>{'state': 'on'};
    await _sendPushbuttonPayload(config, payload);
  }

  /// Release pushbutton - kirim release payload (dari config, atau diturunkan dari press payload)
  Future<void> releasePushbutton(WidgetConfig config) async {
    if (config.type != WidgetType.pushbutton) {
      throw Exception('Not a pushbutton widget');
    }

    final releaseRaw = config.params?['releasePayload'];
    Map<String, dynamic>? releasePayload;
    if (releaseRaw is Map) {
      releasePayload = Map<String, dynamic>.from(releaseRaw);
    } else {
      releasePayload = _deriveReleasePayload(config.customPayload);
    }

    if (releasePayload == null) return;

    try {
      await _sendPushbuttonPayload(config, releasePayload);
    } catch (e) {
      debugPrint('[DataProvider] Release payload gagal: $e');
    }
  }

  /// Turunkan release payload dari press payload kalau user tidak mengisi release payload
  Map<String, dynamic>? _deriveReleasePayload(Map<String, dynamic>? pressPayload) {
    final base = pressPayload ?? const <String, dynamic>{'state': 'on'};
    if (base.containsKey('value')) {
      return {...base, 'value': 0};
    }
    if (base.containsKey('state')) {
      return {...base, 'state': 'off'};
    }
    return null;
  }

  Future<void> _sendPushbuttonPayload(
    WidgetConfig config,
    Map<String, dynamic> payload,
  ) async {
    // Add pin to payload if set
    final commandData = Map<String, dynamic>.from(payload);
    if (config.pinNumber != null) {
      commandData['pin'] = config.pinNumber;
    }

    if (config.mode == ConnectionMode.wifi) {
      await _sendPushbuttonWiFi(config, commandData);
    } else if (config.mode == ConnectionMode.ble) {
      await _sendPushbuttonBLE(config, commandData);
    } else if (config.mode == ConnectionMode.classicBT) {
      await _sendPushbuttonClassicBT(config, commandData);
    } else {
      throw Exception('Unknown connection mode');
    }
  }

  Future<void> _sendPushbuttonWiFi(
    WidgetConfig config,
    Map<String, dynamic> payload,
  ) async {
    if (config.httpEndpoint == null) {
      throw Exception('HTTP endpoint not configured');
    }
    await _wifiService.sendCustomPayload(config.httpEndpoint!, payload);
  }

  Future<void> _sendPushbuttonBLE(
    WidgetConfig config,
    Map<String, dynamic> payload,
  ) async {
    if (config.bleCharacteristic == null) {
      throw Exception('BLE characteristic not configured');
    }
    await _bleService.writeCustomPayload(config.bleCharacteristic!, payload);
  }

  Future<void> _sendPushbuttonClassicBT(
    WidgetConfig config,
    Map<String, dynamic> payload,
  ) async {
    // Send pin prefix if pin number is set
    if (config.pinNumber != null) {
      await _classicBTService.sendData('P${config.pinNumber}\n');
      // Beri jeda sangat singkat agar ESP tidak bingung bacanya
      await Future.delayed(const Duration(milliseconds: 50));
    }

    // Send JSON payload
    final message = jsonEncode(payload);
    await _classicBTService.sendData('$message\n');
  }

  /// Send control command
  Future<void> sendCommand(WidgetConfig config, dynamic value) async {
    // Throttle commands
    if (_shouldThrottle(config.id)) {
      return;
    }

    final commandData = _buildCommandData(config, value);

    if (config.mode == ConnectionMode.wifi) {
      await _sendWiFiCommand(config, commandData);
    } else if (config.mode == ConnectionMode.ble) {
      await _sendBLECommand(config, commandData);
    } else if (config.mode == ConnectionMode.classicBT) {
      await _sendClassicBTCommand(config, value);
    } else {
      throw Exception('Unknown connection mode');
    }

    _lastCommandTime[config.id] = DateTime.now();
  }

  Future<void> _sendClassicBTCommand(WidgetConfig config, dynamic value) async {
    // Send pin prefix if pin number is set
    if (config.pinNumber != null) {
      await _classicBTService.sendData('P${config.pinNumber}\n');
    }

    // For Classic BT, we often want raw strings like "1" or "0"
    String message;

    if (config.type == WidgetType.button) {
      // Get custom command if defined, otherwise use default
      final onCmd = config.params?['onCommand']?.toString() ?? '1';
      final offCmd = config.params?['offCommand']?.toString() ?? '0';
      message = (value as bool) ? onCmd : offCmd;
    } else if (config.type == WidgetType.slider) {
      message = value.toString();
    } else {
      message = jsonEncode(_buildCommandData(config, value));
    }

    await _classicBTService.sendData('$message\n');
  }

  Future<void> _sendWiFiCommand(
    WidgetConfig config,
    Map<String, dynamic> data,
  ) async {
    if (config.httpEndpoint == null) {
      throw Exception('HTTP endpoint not configured');
    }

    // Add pin to data if set
    if (config.pinNumber != null) {
      data['pin'] = config.pinNumber;
    }

    final method = config.httpMethod?.toUpperCase() ?? 'POST';

    if (method == 'POST') {
      await _wifiService.sendPost(config.httpEndpoint!, data);
    } else {
      await _wifiService.sendGet(config.httpEndpoint!);
    }
  }

  Future<void> _sendBLECommand(
    WidgetConfig config,
    Map<String, dynamic> data,
  ) async {
    if (config.bleCharacteristic == null) {
      throw Exception('BLE characteristic not configured');
    }

    // Add pin to data if set
    if (config.pinNumber != null) {
      data['pin'] = config.pinNumber;
    }

    await _bleService.writeJson(config.bleCharacteristic!, data);
  }

  // ==================== Helper Methods ====================

  bool _isDualConfig(WidgetConfig config) {
    return config.params?['isDualValue'] == true;
  }

  /// Cek apakah payload JSON berisi pasangan nilai sensor dual (DHT).
  /// Mendukung key Inggris (`temperature`/`humidity`) dan Indonesia
  /// (`suhu`/`kelembapan`).
  static bool isDualPayload(Map<String, dynamic> json) {
    final hasEn = json.containsKey('temperature') && json.containsKey('humidity');
    final hasId = json.containsKey('suhu') && json.containsKey('kelembapan');
    return hasEn || hasId;
  }

  /// Parse dual sensor data (DHT: temperature + humidity atau suhu + kelembapan)
  DualSensorData? _parseDualSensorData(
    String widgetId,
    Map<String, dynamic> json,
    Map<String, dynamic>? params,
  ) {
    try {
      final hasEn = json.containsKey('temperature') && json.containsKey('humidity');
      if (!isDualPayload(json)) {
        return null;
      }

      final dynamic tempRaw = hasEn ? json['temperature'] : json['suhu'];
      final dynamic humidRaw = hasEn ? json['humidity'] : json['kelembapan'];

      if (tempRaw == null || humidRaw == null) {
        return null;
      }

      final double temperature = (tempRaw is num)
          ? tempRaw.toDouble()
          : double.parse(tempRaw.toString());

      final double humidity = (humidRaw is num)
          ? humidRaw.toDouble()
          : double.parse(humidRaw.toString());

      return DualSensorData(
        widgetId: widgetId,
        timestamp: DateTime.now(),
        value1: temperature,
        value2: humidity,
        unit1: '°C',
        unit2: '%',
        label1: 'Suhu',
        label2: 'Kelembapan',
      );
    } catch (e) {
      debugPrint('[DataProvider] ❌ Dual parse error: $e');
      return null;
    }
  }

  /// Parse sensor data from response
  SensorData? _parseSensorData(
    String widgetId,
    Map<String, dynamic> json,
    Map<String, dynamic>? params,
  ) {
    try {
      // DIAGNOSTIC LOG
      debugPrint('[DataProvider] Parsing JSON: $json');
      debugPrint('[DataProvider] Available keys: ${json.keys.toList()}');

      // Extract value from JSON (coba key "value", lalu "suhu" / "temperature")
      final dynamic valueRaw = json['value'] ?? json['suhu'] ?? json['temperature'];
      if (valueRaw == null) {
        debugPrint('[DataProvider] [X] Key "value" not found');
        return null;
      }

      final double value = (valueRaw is num)
          ? valueRaw.toDouble()
          : double.parse(valueRaw.toString());
      final String? unit = params?['unit'] as String?;

      return SensorData(
        widgetId: widgetId,
        timestamp: DateTime.now(),
        value: value,
        unit: unit,
      );
    } catch (e) {
      debugPrint('[DataProvider] [X] Parse error: $e');
      return null;
    }
  }

  /// Build command data
  Map<String, dynamic> _buildCommandData(WidgetConfig config, dynamic value) {
    switch (config.type) {
      case WidgetType.button:
        return {'state': value ? 'on' : 'off'};
      case WidgetType.slider:
        return {'value': value};
      default:
        return {'data': value};
    }
  }

  /// Get polling interval from config params
  Duration _getPollingInterval(WidgetConfig config) {
    final params = config.params;
    if (params != null && params.containsKey('interval')) {
      final seconds = params['interval'] as int?;
      if (seconds != null && seconds > 0) {
        return Duration(seconds: seconds);
      }
    }
    return _defaultPollingInterval;
  }

  /// Check if command should be throttled
  bool _shouldThrottle(String widgetId) {
    final lastTime = _lastCommandTime[widgetId];
    if (lastTime == null) return false;

    final elapsed = DateTime.now().difference(lastTime);
    return elapsed < _throttleDelay;
  }

  /// Emit data to stream
  void _emitData(SensorData data) {
    if (_dataControllers.containsKey(data.widgetId)) {
      _dataControllers[data.widgetId]!.add(data);
    }
  }

  /// Emit dual data to stream
  void _emitDualData(DualSensorData data) {
    if (_dualDataControllers.containsKey(data.widgetId)) {
      _dualDataControllers[data.widgetId]!.add(data);
    }
  }

  // ==================== Cleanup ====================

  /// Stop all monitoring
  void stopAll() {
    for (final widgetId in _dataControllers.keys.toList()) {
      stopMonitoring(widgetId);
    }
  }

  @override
  void dispose() {
    stopAll();

    for (final controller in _dataControllers.values) {
      controller.close();
    }
    _dataControllers.clear();

    for (final controller in _dualDataControllers.values) {
      controller.close();
    }
    _dualDataControllers.clear();

    super.dispose();
  }
}
