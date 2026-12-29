import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:iotbridge/models/connection_config.dart';
import 'package:iotbridge/models/dual_sensor_data.dart';
import 'package:iotbridge/models/sensor_data.dart';
import 'package:iotbridge/models/widget_config.dart';
import 'package:iotbridge/providers/data_provider.dart';
import 'package:iotbridge/services/ble_service.dart';
import 'package:iotbridge/services/classic_bt_service.dart';
import 'package:iotbridge/services/database_service.dart';
import 'package:iotbridge/services/wifi_service.dart';

/// ClassicBTService palsu yang memancarkan chunk mentah lewat dataStream.
class _FakeClassicBTService extends ClassicBTService {
  final StreamController<String> controller =
      StreamController<String>.broadcast();

  @override
  Stream<String> get dataStream => controller.stream;

  @override
  Stream<String> get lineStream => controller.stream;

  void emit(String message) => controller.add(message);

  @override
  void dispose() {
    controller.close();
  }
}

/// DatabaseService palsu: tidak menyentuh sqflite.
class _FakeDatabaseService extends DatabaseService {
  @override
  Future<int> insertData(SensorData data) async => 0;
}

void main() {
  late _FakeClassicBTService bt;
  late DataProvider provider;

  setUp(() {
    bt = _FakeClassicBTService();
    provider = DataProvider(
      wifiService: WiFiService(),
      bleService: BLEService(),
      classicBTService: bt,
      databaseService: _FakeDatabaseService(),
    );
  });

  tearDown(() {
    provider.dispose();
    bt.dispose();
  });

  test('widget dual menerima payload ESP32 suhu/kelembapan', () async {
    final config = WidgetConfig(
      id: 'w1',
      name: 'Sensor',
      type: WidgetType.gauge,
      mode: ConnectionMode.classicBT,
      params: {
        'isDualValue': true,
        'metric1': 'temperature',
        'metric2': 'humidity',
      },
    );

    final received = <DualSensorData>[];
    final sub = provider.getDualDataStream('w1').listen(received.add);

    provider.startMonitoring(config);
    bt.emit('{"device_id":"esp32_01","suhu":31.9,"kelembapan":78.8,"status":"Normal"}');
    await Future<void>.delayed(Duration.zero);

    expect(received, hasLength(1));
    expect(received.first.value1, 31.9);
    expect(received.first.value2, 78.8);

    await sub.cancel();
  });

  test('isDualPayload mengenali key Indonesia dan Inggris', () {
    expect(
      DataProvider.isDualPayload({'suhu': 30.1, 'kelembapan': 65.0}),
      isTrue,
    );
    expect(
      DataProvider.isDualPayload({'temperature': 30.1, 'humidity': 65.0}),
      isTrue,
    );
    expect(DataProvider.isDualPayload({'value': 25.5}), isFalse);
    expect(DataProvider.isDualPayload({'suhu': 30.1}), isFalse);
  });

  test('widget single yang tersimpan isDualValue=false tetap dapat data suhu', () async {
    final config = WidgetConfig(
      id: 'w2',
      name: 'Sensor',
      type: WidgetType.gauge,
      mode: ConnectionMode.classicBT,
      params: {'isDualValue': false, 'unit': '°C'},
    );

    final received = <SensorData>[];
    final sub = provider.getDataStream('w2').listen(received.add);

    provider.startMonitoring(config);
    bt.emit('{"device_id":"esp32_01","suhu":31.9,"kelembapan":78.8,"status":"Normal"}');
    await Future<void>.delayed(Duration.zero);

    expect(received, hasLength(1));
    expect(received.first.value, 31.9);

    await sub.cancel();
  });
}
