import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../models/esp32_sensor_reading.dart';
import '../services/classic_bt_service.dart';
import '../services/firestore_service.dart';

/// Menerima payload sensor JSON dari ESP32 lewat Classic Bluetooth, menyimpan
/// state terbaru untuk UI real-time, dan mengunggahnya ke Firestore dengan
/// throttling supaya kuota tulis hemat.
class Esp32SensorProvider extends ChangeNotifier {
  final ClassicBTService _classicBTService;
  final FirestoreService _firestoreService;

  /// Interval minimal antar upload normal (default 15 detik).
  final Duration uploadInterval;

  StreamSubscription<String>? _lineSubscription;

  Esp32SensorReading? _latest;
  final List<Esp32SensorReading> _localHistory = [];
  static const int _maxLocalHistory = 100;

  DateTime? _lastUploadAt;
  String? _lastUploadedStatus;
  bool _isUploading = false;
  String? _lastUploadError;
  int _uploadCount = 0;
  int _ignoredLineCount = 0;

  Esp32SensorProvider(
    this._classicBTService,
    this._firestoreService, {
    this.uploadInterval = const Duration(seconds: 15),
  }) {
    _lineSubscription = _classicBTService.lineStream.listen(_onLine);
  }

  // ==================== Getters ====================

  Esp32SensorReading? get latest => _latest;
  List<Esp32SensorReading> get localHistory =>
      List.unmodifiable(_localHistory.reversed);
  bool get isUploading => _isUploading;
  String? get lastUploadError => _lastUploadError;
  int get uploadCount => _uploadCount;
  int get ignoredLineCount => _ignoredLineCount;
  DateTime? get lastUploadAt => _lastUploadAt;
  String? get firebaseInitError => _firestoreService.initError;

  // ==================== Stream Handling ====================

  void _onLine(String line) {
    final reading = Esp32SensorReading.tryParseLine(line);
    if (reading == null) {
      _ignoredLineCount++;
      debugPrint('[Esp32SensorProvider] Baris bukan JSON sensor valid, diabaikan: $line');
      return;
    }

    _latest = reading;
    _localHistory.add(reading);
    if (_localHistory.length > _maxLocalHistory) {
      _localHistory.removeAt(0);
    }
    notifyListeners();

    _maybeUpload(reading);
  }

  /// Upload jika sudah lewat interval throttle, atau status berubah ke
  /// Warning/Anomali (langsung kirim tanpa menunggu interval).
  bool _shouldUpload(Esp32SensorReading reading) {
    final now = DateTime.now();
    final last = _lastUploadAt;

    final statusChangedToAlert = reading.isAlert &&
        reading.status != _lastUploadedStatus;

    if (last == null) return true;
    if (statusChangedToAlert) return true;
    return now.difference(last) >= uploadInterval;
  }

  Future<void> _maybeUpload(Esp32SensorReading reading) async {
    if (_isUploading) return;
    if (!_shouldUpload(reading)) return;

    _isUploading = true;
    _lastUploadAt = DateTime.now(); // Set dulu supaya paket cepat berikutnya tidak spam
    notifyListeners();

    try {
      await _firestoreService.uploadReading(reading);
      _uploadCount++;
      _lastUploadedStatus = reading.status;
      _lastUploadError = null;
      debugPrint(
        '[Esp32SensorProvider] Upload Firestore OK: '
        '${reading.deviceId} suhu=${reading.suhu} '
        'kelembapan=${reading.kelembapan} status=${reading.status}',
      );
    } catch (e) {
      _lastUploadError = e.toString();
      debugPrint('[Esp32SensorProvider] Upload Firestore gagal: $e');
    } finally {
      _isUploading = false;
      notifyListeners();
    }
  }

  /// Paksa kirim pembacaan terakhir sekarang juga (tombol manual / uji cepat).
  Future<void> uploadLatestNow() async {
    final reading = _latest;
    if (reading == null || _isUploading) return;

    _isUploading = true;
    notifyListeners();
    try {
      await _firestoreService.uploadReading(reading);
      _uploadCount++;
      _lastUploadAt = DateTime.now();
      _lastUploadedStatus = reading.status;
      _lastUploadError = null;
    } catch (e) {
      _lastUploadError = e.toString();
      debugPrint('[Esp32SensorProvider] Upload manual gagal: $e');
    } finally {
      _isUploading = false;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _lineSubscription?.cancel();
    super.dispose();
  }
}
