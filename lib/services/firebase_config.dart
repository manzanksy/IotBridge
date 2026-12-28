import 'package:firebase_core/firebase_core.dart';

/// Konfigurasi Firebase untuk IoTBridge.
///
/// Android memakai `android/app/google-services.json` (plugin Google Services
/// meng-generate resource Firebase otomatis), jadi `Firebase.initializeApp()`
/// tanpa argumen sudah cukup — tidak perlu `--dart-define`.
///
/// iOS butuh `ios/Runner/GoogleService-Info.plist`.
///
/// `--dart-define` tetap didukung sebagai fallback opsional (misalnya untuk
/// platform yang tidak punya file config native):
/// ```
/// flutter run \
///   --dart-define=FIREBASE_API_KEY=... \
///   --dart-define=FIREBASE_APP_ID=... \
///   --dart-define=FIREBASE_MESSAGING_SENDER_ID=... \
///   --dart-define=FIREBASE_PROJECT_ID=nama-project
/// ```
/// Nilai opsional: `FIREBASE_AUTH_DOMAIN`, `FIREBASE_STORAGE_BUCKET`.
class FirebaseConfig {
  FirebaseConfig._();

  static const String apiKey = String.fromEnvironment('FIREBASE_API_KEY');
  static const String appId = String.fromEnvironment('FIREBASE_APP_ID');
  static const String messagingSenderId =
      String.fromEnvironment('FIREBASE_MESSAGING_SENDER_ID');
  static const String projectId = String.fromEnvironment('FIREBASE_PROJECT_ID');
  static const String authDomain = String.fromEnvironment('FIREBASE_AUTH_DOMAIN');
  static const String storageBucket =
      String.fromEnvironment('FIREBASE_STORAGE_BUCKET');

  static bool get hasExplicitOptions =>
      apiKey.isNotEmpty &&
      appId.isNotEmpty &&
      messagingSenderId.isNotEmpty &&
      projectId.isNotEmpty;

  static FirebaseOptions get options => FirebaseOptions(
        apiKey: apiKey,
        appId: appId,
        messagingSenderId: messagingSenderId,
        projectId: projectId,
        authDomain: authDomain.isEmpty ? null : authDomain,
        storageBucket: storageBucket.isEmpty ? null : storageBucket,
      );
}
