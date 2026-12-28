import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:iotbridge/models/esp32_sensor_reading.dart';
import 'package:iotbridge/providers/esp32_sensor_provider.dart';
import 'package:iotbridge/services/classic_bt_service.dart';
import 'package:iotbridge/services/firestore_service.dart';

/// FirestoreService palsu: catat semua upload tanpa menyentuh Firebase.
class _FakeFirestoreService extends FirestoreService {
  final List<Esp32SensorReading> uploaded = [];
  bool shouldFail = false;

  @override
  Future<bool> ensureInitialized() async => true;

  @override
  Future<void> uploadReading(Esp32SensorReading reading) async {
    if (shouldFail) throw Exception('offline');
    uploaded.add(reading);
  }
}

/// ClassicBTService palsu yang memancarkan baris lewat lineStream.
class _FakeClassicBTService extends ClassicBTService {
  final StreamController<String> controller =
      StreamController<String>.broadcast();

  @override
  Stream<String> get lineStream => controller.stream;

  void emit(String line) => controller.add(line);

  @override
  void dispose() {
    controller.close();
  }
}

void main() {
  test('provider menerima JSON valid dan mengabaikan baris rusak', () async {
    final bt = _FakeClassicBTService();
    final firestore = _FakeFirestoreService();
    final provider =
        Esp32SensorProvider(bt, firestore, uploadInterval: Duration.zero);

    bt.emit('bukan json');
    bt.emit('{"suhu":31.2,"kelembapan":55.4}');
    await Future<void>.delayed(Duration.zero);

    expect(provider.ignoredLineCount, 1);
    expect(provider.latest, isNotNull);
    expect(provider.latest!.suhu, 31.2);
    expect(provider.latest!.deviceId, 'esp32_01');
    expect(firestore.uploaded.length, 1);

    provider.dispose();
    bt.dispose();
  });

  test('throttle: upload normal tiap interval, alert langsung kirim', () async {
    final bt = _FakeClassicBTService();
    final firestore = _FakeFirestoreService();
    final provider = Esp32SensorProvider(
      bt,
      firestore,
      uploadInterval: const Duration(milliseconds: 150),
    );

    // Paket pertama selalu dikirim
    bt.emit('{"suhu":29.0,"kelembapan":60.0,"status":"Normal"}');
    await Future<void>.delayed(Duration.zero);
    expect(firestore.uploaded.length, 1);

    // Masih dalam throttle: Normal berikutnya tidak dikirim
    bt.emit('{"suhu":29.5,"kelembapan":61.0,"status":"Normal"}');
    await Future<void>.delayed(Duration.zero);
    expect(firestore.uploaded.length, 1);

    // Status berubah ke Warning: langsung dikirim meski masih throttle
    bt.emit('{"suhu":36.0,"kelembapan":61.0,"status":"Warning"}');
    await Future<void>.delayed(Duration.zero);
    expect(firestore.uploaded.length, 2);
    expect(firestore.uploaded.last.status, 'Warning');

    // Lewat interval: Normal dikirim lagi
    await Future<void>.delayed(const Duration(milliseconds: 200));
    bt.emit('{"suhu":29.0,"kelembapan":60.0,"status":"Normal"}');
    await Future<void>.delayed(Duration.zero);
    expect(firestore.uploaded.length, 3);

    provider.dispose();
    bt.dispose();
  });

  test('error upload tidak melempar dan dicatat di state', () async {
    final bt = _FakeClassicBTService();
    final firestore = _FakeFirestoreService()..shouldFail = true;
    final provider =
        Esp32SensorProvider(bt, firestore, uploadInterval: Duration.zero);

    bt.emit('{"suhu":29.0,"kelembapan":60.0}');
    await Future<void>.delayed(Duration.zero);

    expect(provider.lastUploadError, contains('offline'));
    expect(provider.latest, isNotNull);

    provider.dispose();
    bt.dispose();
  });
}
