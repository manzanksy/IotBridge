import 'package:flutter_test/flutter_test.dart';
import 'package:iotbridge/models/esp32_sensor_reading.dart';

void main() {
  test('parse JSON valid lengkap', () {
    final reading = Esp32SensorReading.tryParseLine(
      '{"device_id":"esp32_02","suhu":29,"kelembapan":65.5,"status":"Warning"}',
    );

    expect(reading, isNotNull);
    expect(reading!.deviceId, 'esp32_02');
    expect(reading.suhu, 29.0);
    expect(reading.kelembapan, 65.5);
    expect(reading.status, 'Warning');
    expect(reading.isAlert, isTrue);
  });

  test('fallback device_id dan status', () {
    final reading = Esp32SensorReading.tryParseLine(
      '{"suhu":30.1,"kelembapan":60}',
    );

    expect(reading!.deviceId, 'esp32_01');
    expect(reading.status, 'Normal');
  });

  test('status tidak dikenal fallback ke Normal', () {
    final reading = Esp32SensorReading.tryParseLine(
      '{"suhu":30,"kelembapan":60,"status":"Rusak"}',
    );
    expect(reading!.status, 'Normal');
  });

  test('baris bukan JSON / kosong / bukan objek diabaikan', () {
    expect(Esp32SensorReading.tryParseLine(''), isNull);
    expect(Esp32SensorReading.tryParseLine('   '), isNull);
    expect(Esp32SensorReading.tryParseLine('hello'), isNull);
    expect(Esp32SensorReading.tryParseLine('[1,2,3]'), isNull);
    expect(Esp32SensorReading.tryParseLine('{rusak'), isNull);
    expect(Esp32SensorReading.tryParseLine('{"suhu":30}'), isNull);
    expect(Esp32SensorReading.tryParseLine('{"suhu":"abc","kelembapan":1}'), isNull);
  });

  test('toFirestoreFields sesuai skema', () {
    final reading = Esp32SensorReading(
      deviceId: 'esp32_01',
      suhu: 30.0,
      kelembapan: 55.5,
      status: 'Anomali',
    );

    expect(reading.toFirestoreFields(), {
      'device_id': 'esp32_01',
      'suhu': 30.0,
      'kelembapan': 55.5,
      'status': 'Anomali',
    });
  });
}
