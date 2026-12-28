import 'package:flutter_test/flutter_test.dart';
import 'package:iotbridge/main.dart';
import 'package:iotbridge/services/storage_service.dart';

void main() {
  testWidgets('App launches', (WidgetTester tester) async {
    // Initialize storage service
    final storageService = await StorageService.init();

    // Build our app and trigger a frame.
    await tester.pumpWidget(IoTBridgeApp(storageService: storageService));

    // Verify that app launches
    expect(find.text('IoTBridge'), findsOneWidget);
  });
}
