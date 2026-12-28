import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'theme/app_theme.dart';
import 'providers/connection_provider.dart';
import 'providers/widget_provider.dart';
import 'providers/data_provider.dart';
import 'services/wifi_service.dart';
import 'services/ble_service.dart';
import 'services/classic_bt_service.dart';
import 'services/storage_service.dart';
import 'services/database_service.dart';
import 'services/firestore_service.dart';
import 'providers/esp32_sensor_provider.dart';
import 'screens/home_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize storage service
  final storageService = await StorageService.init();

  // Initialize Firebase secara aman (tidak crash kalau config belum ada)
  final firestoreService = FirestoreService();
  await firestoreService.ensureInitialized();

  runApp(IoTBridgeApp(
    storageService: storageService,
    firestoreService: firestoreService,
  ));
}

class IoTBridgeApp extends StatefulWidget {
  final StorageService storageService;
  final FirestoreService? firestoreService;

  const IoTBridgeApp({
    super.key,
    required this.storageService,
    this.firestoreService,
  });

  @override
  State<IoTBridgeApp> createState() => _IoTBridgeAppState();
}

class _IoTBridgeAppState extends State<IoTBridgeApp>
    with WidgetsBindingObserver {
  ConnectionProvider? _connectionProvider;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);

    if (state == AppLifecycleState.resumed) {
      // Auto-reconnect when app resumes
      if (_connectionProvider != null &&
          !_connectionProvider!.isConnected &&
          _connectionProvider!.lastConfig != null) {
        _connectionProvider!.autoReconnect();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        // Services
        Provider<WiFiService>(create: (_) => WiFiService()),
        Provider<BLEService>(create: (_) => BLEService()),
        Provider<ClassicBTService>(create: (_) => ClassicBTService()),
        Provider<StorageService>.value(value: widget.storageService),
        Provider<DatabaseService>(create: (_) => DatabaseService()),
        Provider<FirestoreService>.value(
          value: widget.firestoreService ?? FirestoreService(),
        ),

        // Providers
        ChangeNotifierProvider<ConnectionProvider>(
          create: (context) {
            final provider = ConnectionProvider(
              wifiService: context.read<WiFiService>(),
              bleService: context.read<BLEService>(),
              classicBTService: context.read<ClassicBTService>(),
              storageService: context.read<StorageService>(),
            );
            // Store reference for lifecycle observer
            _connectionProvider = provider;
            return provider;
          },
        ),
        ChangeNotifierProvider<WidgetProvider>(
          create: (context) =>
              WidgetProvider(storageService: context.read<StorageService>()),
        ),
        ChangeNotifierProvider<DataProvider>(
          create: (context) => DataProvider(
            wifiService: context.read<WiFiService>(),
            bleService: context.read<BLEService>(),
            classicBTService: context.read<ClassicBTService>(),
            databaseService: context.read<DatabaseService>(),
          ),
        ),
        ChangeNotifierProvider<Esp32SensorProvider>(
          create: (context) => Esp32SensorProvider(
            context.read<ClassicBTService>(),
            context.read<FirestoreService>(),
          ),
        ),
      ],
      child: MaterialApp(
        title: 'IoTBridge',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.darkTheme,
        home: const HomeScreen(),
      ),
    );
  }
}
