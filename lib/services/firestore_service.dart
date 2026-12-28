import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:material_ui/material_ui.dart';

import '../models/esp32_sensor_reading.dart';
import 'firebase_config.dart';

/// Service untuk inisialisasi Firebase dan operasi Firestore data sensor ESP32.
class FirestoreService {
  /// Koleksi Firestore untuk dokumen sensor (skema: device_id, suhu,
  /// kelembapan, status, timestamp).
  static const String sensorCollection = 'devices';

  Future<bool>? _initFuture;
  String? _initError;

  /// Pesan error inisialisasi terakhir (null kalau berhasil).
  String? get initError => _initError;

  /// Pastikan Firebase sudah terinisialisasi sebelum menulis/membaca Firestore.
  /// Aman dipanggil berkali-kali; kegagalan tidak melempar exception.
  Future<bool> ensureInitialized() {
    return _initFuture ??= _initialize();
  }

  Future<bool> _initialize() async {
    try {
      if (Firebase.apps.isEmpty) {
        // Android/iOS tanpa argumen: opsi dibaca dari google-services.json /
        // GoogleService-Info.plist (native config). Kalau tidak ada file
        // native, pakai options dari --dart-define bila tersedia.
        if (FirebaseConfig.hasExplicitOptions) {
          await Firebase.initializeApp(options: FirebaseConfig.options);
        } else {
          await Firebase.initializeApp();
        }
      }
      _initError = null;
      debugPrint('[FirestoreService] Firebase siap');
      return true;
    } catch (e) {
      _initError = e.toString();
      debugPrint('[FirestoreService] Firebase.initializeApp gagal: $e');
      return false;
    }
  }

  /// Tulis satu pembacaan sensor ke koleksi [sensorCollection] dengan
  /// `timestamp` berupa server timestamp.
  Future<void> uploadReading(Esp32SensorReading reading) async {
    final ready = await ensureInitialized();
    if (!ready) {
      throw Exception(
        'Firebase belum terinisialisasi: ${_initError ?? 'konfigurasi tidak ditemukan'}',
      );
    }

    await FirebaseFirestore.instance.collection(sensorCollection).add({
      ...reading.toFirestoreFields(),
      'timestamp': FieldValue.serverTimestamp(),
    });
  }

  /// Stream dokumen sensor terurut `timestamp` descending (terbaru dulu).
  Stream<List<Esp32SensorReading>> watchReadings({int limit = 50}) async* {
    final ready = await ensureInitialized();
    if (!ready) {
      throw Exception(
        'Firebase belum terinisialisasi: ${_initError ?? 'konfigurasi tidak ditemukan'}',
      );
    }

    final query = FirebaseFirestore.instance
        .collection(sensorCollection)
        .orderBy('timestamp', descending: true)
        .limit(limit);

    yield* query.snapshots().map((snapshot) {
      final readings = snapshot.docs
          .map(_fromSnapshot)
          .whereType<Esp32SensorReading>()
          .toList();
      readings.sort((a, b) {
        final ta = a.timestamp;
        final tb = b.timestamp;
        if (ta == null && tb == null) return 0;
        if (ta == null) return 1;
        if (tb == null) return -1;
        return tb.compareTo(ta);
      });
      return readings;
    });
  }

  Esp32SensorReading? _fromSnapshot(
    QueryDocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data();
    final rawTimestamp = data['timestamp'];
    final timestamp =
        rawTimestamp is Timestamp ? rawTimestamp.toDate() : null;
    return Esp32SensorReading.tryFromMap(data, receivedAt: timestamp);
  }
}
