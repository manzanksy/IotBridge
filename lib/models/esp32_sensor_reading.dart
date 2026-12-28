import 'dart:convert';

/// Data sensor yang dikirim ESP32 lewat Classic Bluetooth (JSON per baris).
///
/// Contoh payload:
/// `{"device_id":"esp32_01","suhu":30.5,"kelembapan":65.2,"status":"Normal"}`
class Esp32SensorReading {
  final String deviceId;
  final double suhu;
  final double kelembapan;
  final String status;
  final DateTime? timestamp;

  static const String defaultDeviceId = 'esp32_01';
  static const String defaultStatus = 'Normal';

  /// Status yang dianggap valid sesuai skema Firestore.
  static const Set<String> validStatuses = {'Normal', 'Warning', 'Anomali'};

  /// Status yang memicu upload segera (di luar throttle).
  static const Set<String> alertStatuses = {'Warning', 'Anomali'};

  Esp32SensorReading({
    required this.deviceId,
    required this.suhu,
    required this.kelembapan,
    required this.status,
    this.timestamp,
  });

  bool get isAlert => alertStatuses.contains(status);

  /// Parse satu baris teks menjadi [Esp32SensorReading].
  ///
  /// Mengembalikan `null` kalau baris bukan JSON valid, bukan objek `{...}`,
  /// atau field `suhu`/`kelembapan` tidak ada/tidak numerik. Tidak pernah
  /// melempar exception.
  static Esp32SensorReading? tryParseLine(
    String line, {
    DateTime? receivedAt,
  }) {
    final trimmed = line.trim();
    if (trimmed.isEmpty) return null;
    if (!trimmed.startsWith('{') || !trimmed.endsWith('}')) return null;

    try {
      final decoded = jsonDecode(trimmed);
      if (decoded is! Map) return null;
      return tryFromMap(
        Map<String, dynamic>.from(decoded),
        receivedAt: receivedAt,
      );
    } catch (_) {
      return null;
    }
  }

  /// Bangun model dari map JSON (dipakai juga saat membaca dokumen Firestore).
  static Esp32SensorReading? tryFromMap(
    Map<String, dynamic> json, {
    DateTime? receivedAt,
  }) {
    final suhu = _toDouble(json['suhu']);
    final kelembapan = _toDouble(json['kelembapan']);
    if (suhu == null || kelembapan == null) return null;

    final deviceRaw = json['device_id'];
    final deviceId = (deviceRaw is String && deviceRaw.trim().isNotEmpty)
        ? deviceRaw.trim()
        : defaultDeviceId;

    final statusRaw = json['status'];
    final status =
        (statusRaw is String && validStatuses.contains(statusRaw.trim()))
            ? statusRaw.trim()
            : defaultStatus;

    return Esp32SensorReading(
      deviceId: deviceId,
      suhu: suhu,
      kelembapan: kelembapan,
      status: status,
      timestamp: receivedAt ?? DateTime.now(),
    );
  }

  static double? _toDouble(dynamic value) {
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value.trim());
    return null;
  }

  /// Map untuk ditulis ke Firestore. `timestamp` diisi server timestamp oleh
  /// pemanggil (dipisah supaya model ini tidak bergantung pada plugin).
  Map<String, dynamic> toFirestoreFields() {
    return {
      'device_id': deviceId,
      'suhu': suhu,
      'kelembapan': kelembapan,
      'status': status,
    };
  }
}
