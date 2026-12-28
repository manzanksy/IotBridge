import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:permission_handler/permission_handler.dart';

import '../providers/connection_provider.dart' as cp;
import '../models/connection_config.dart';
import '../services/wifi_service.dart';
import '../services/ble_service.dart';
import '../services/classic_bt_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';
import '../widgets/common/glass_card.dart';
import '../widgets/common/custom_button.dart';

/// Connection setup screen for WiFi/BLE
class ConnectionScreen extends StatefulWidget {
  const ConnectionScreen({super.key});

  @override
  State<ConnectionScreen> createState() => _ConnectionScreenState();
}

class _ConnectionScreenState extends State<ConnectionScreen> {
  final TextEditingController _ipController = TextEditingController(text: '192.168.4.1');
  final TextEditingController _portController = TextEditingController(text: '80');

  @override
  void dispose() {
    _ipController.dispose();
    _portController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<cp.ConnectionProvider>(
      builder: (context, provider, child) {
        return Scaffold(
          backgroundColor: AppColors.darkBackground,
          appBar: AppBar(
            backgroundColor: AppColors.darkBackground,
            elevation: 0,
            scrolledUnderElevation: 0,
            surfaceTintColor: Colors.transparent,
            title: Text('Koneksi', style: AppTypography.headingMedium),
            centerTitle: false,
            actions: provider.isConnected
                ? [
                    Padding(
                      padding: const EdgeInsets.only(right: 5.0),
                      child: IconButton(
                        onPressed: () => _disconnect(),
                        icon: const Icon(
                          Icons.link_off,
                          color: AppColors.accentRed,
                          size: 24,
                        ),
                        tooltip: 'Disconnect',
                      ),
                    ),
                  ]
                : null,
          ),
          body: SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 20),
                  _buildModeToggle(),
                  const SizedBox(height: 24),
                  Expanded(
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 400),
                      switchInCurve: Curves.easeInOut,
                      switchOutCurve: Curves.easeInOut,
                      transitionBuilder: (Widget child, Animation<double> animation) {
                        return FadeTransition(
                          opacity: animation,
                          child: SlideTransition(
                            position: Tween<Offset>(
                              begin: const Offset(0.0, 0.1),
                              end: Offset.zero,
                            ).animate(animation),
                            child: child,
                          ),
                        );
                      },
                      child: _isWiFiMode()
                          ? _buildWiFiContent()
                          : _buildBluetoothContent(),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildModeToggle() {
    return Consumer<cp.ConnectionProvider>(
      builder: (context, provider, child) {
        final isWiFi = provider.mode == ConnectionMode.wifi;

        return GlassCard(
          padding: const EdgeInsets.all(4),
          child: Stack(
            children: [
              // Sliding indicator background
              AnimatedAlign(
                duration: const Duration(milliseconds: 300),
                curve: Curves.easeInOut,
                alignment: isWiFi ? Alignment.centerLeft : Alignment.centerRight,
                child: FractionallySizedBox(
                  widthFactor: 0.5,
                  child: Container(
                    height: 44,
                    decoration: BoxDecoration(
                      color: AppColors.primaryPurple,
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.2),
                          blurRadius: 4,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              // Buttons on top
              Row(
                children: [
                  Expanded(
                    child: _buildToggleLabel(
                      label: 'WiFi',
                      icon: Icons.wifi,
                      isSelected: isWiFi,
                      onTap: () => provider.setMode(ConnectionMode.wifi),
                    ),
                  ),
                  Expanded(
                    child: _buildToggleLabel(
                      label: 'Bluetooth',
                      icon: Icons.bluetooth,
                      isSelected: !isWiFi,
                      onTap: () {
                        if (provider.mode == ConnectionMode.wifi) {
                          provider.setMode(ConnectionMode.ble);
                        }
                      },
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildToggleLabel({
    required String label,
    required IconData icon,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 44,
        color: Colors.transparent,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 20,
              color: isSelected
                  ? AppColors.textPrimary
                  : AppColors.textSecondary,
            ),
            const SizedBox(width: 8),
            Text(
              label,
              style: AppTypography.bodyLarge.copyWith(
                color: isSelected
                    ? AppColors.textPrimary
                    : AppColors.textSecondary,
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _humanizeError(String error) {
    final lower = error.toLowerCase();
    if (lower.contains('bluetooth is turned off') || lower.contains('bluetooth is not enabled')) {
      return 'Bluetooth belum dinyalakan.\nNyalakan Bluetooth di pengaturan.';
    }
    if (lower.contains('bluetooth not available') || lower.contains('bluetooth not supported')) {
      return 'Perangkat ini tidak mendukung Bluetooth.';
    }
    if (lower.contains('connection test failed')) {
      return 'Gagal terhubung ke perangkat.\nPastikan IP dan port sudah benar.';
    }
    if (lower.contains('wifi') && (lower.contains('failed') || lower.contains('error'))) {
      return 'Gagal terhubung ke WiFi.\nPastikan WiFi menyala dan IP benar.';
    }
    if (lower.contains('ble connection failed') || lower.contains('classic bt connection failed')) {
      return 'Gagal terhubung ke perangkat Bluetooth.\nPastikan perangkat menyala dan dalam jangkauan.';
    }
    if (lower.contains('connection timeout') || lower.contains('timeout')) {
      return 'Koneksi timeout.\nPerangkat tidak merespon.';
    }
    if (lower.contains('scan failed')) {
      return 'Gagal mencari perangkat.\nCoba lakukan scan ulang.';
    }
    if (lower.contains('permission')) {
      return 'Izin Bluetooth diperlukan.\nBerikan izin di pengaturan aplikasi.';
    }
    return 'Terjadi kesalahan koneksi.\nCoba lagi.';
  }

  Widget _buildScanButton() {
    return Consumer<cp.ConnectionProvider>(
      builder: (context, provider, child) {
        return CustomButton.withGradient(
          label: provider.isScanning ? 'Mencari...' : 'Scan Perangkat',
          icon: Icons.search,
          isLoading: provider.isScanning,
          onPressed: provider.isScanning ? null : () => _scanDevices(),
        );
      },
    );
  }

  bool _isWiFiMode() {
    final provider = context.read<cp.ConnectionProvider>();
    return provider.mode == ConnectionMode.wifi;
  }

  Widget _buildWiFiContent() {
    return Column(
      key: const ValueKey('wifi_content'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildIPInputSection(),
        const Expanded(child: SizedBox()),
      ],
    );
  }

  Widget _buildBluetoothContent() {
    return Column(
      key: const ValueKey('bluetooth_content'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildScanButton(),
        const SizedBox(height: 24),
        Expanded(child: _buildDeviceList()),
      ],
    );
  }

  Widget _buildIPInputSection() {
    return Consumer<cp.ConnectionProvider>(
      builder: (context, provider, child) {
        final isConnecting = provider.state == cp.ConnectionState.connecting;

        return GlassCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Alamat IP Device',
                style: AppTypography.bodyLarge.copyWith(
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: TextField(
                      controller: _ipController,
                      enabled: !isConnecting,
                      keyboardType: TextInputType.numberWithOptions(decimal: true),
                      style: AppTypography.bodyLarge,
                      decoration: InputDecoration(
                        labelText: 'IP Address',
                        hintText: '192.168.4.1',
                        labelStyle: AppTypography.bodySmall.copyWith(
                          color: AppColors.textSecondary,
                        ),
                        filled: true,
                        fillColor: AppColors.cardBackgroundLight,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide.none,
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 1,
                    child: TextField(
                      controller: _portController,
                      enabled: !isConnecting,
                      keyboardType: TextInputType.number,
                      style: AppTypography.bodyLarge,
                      decoration: InputDecoration(
                        labelText: 'Port',
                        hintText: '80',
                        labelStyle: AppTypography.bodySmall.copyWith(
                          color: AppColors.textSecondary,
                        ),
                        filled: true,
                        fillColor: AppColors.cardBackgroundLight,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide.none,
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 12,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              // WiFi ESP instruction
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.primaryPurple.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: AppColors.primaryPurple.withValues(alpha: 0.3),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.info_outline,
                          size: 16,
                          color: AppColors.primaryPurple,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Cara Connect:',
                          style: AppTypography.bodySmall.copyWith(
                            color: AppColors.primaryPurple,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '1. Buka WiFi Settings HP\n'
                      '2. Connect ke WiFi ESP (misal: ESP32_IoTBridge)\n'
                      '3. Balik ke app → Tap Sambungkan',
                      style: AppTypography.bodySmall.copyWith(
                        color: AppColors.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              CustomButton.withGradient(
                label: 'Sambungkan',
                icon: Icons.link,
                isLoading: isConnecting,
                onPressed: isConnecting ? null : _connectToManualIP,
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildDeviceList() {
    return Consumer<cp.ConnectionProvider>(
      builder: (context, provider, child) {
        // Error state
        if (provider.errorMessage != null) {
          return _buildEmptyState(
            icon: Icons.error_outline,
            message: _humanizeError(provider.errorMessage!),
            color: AppColors.accentRed,
          );
        }

        // Empty state
        final deviceCount = provider.mode == ConnectionMode.wifi
            ? provider.wifiDevices.length
            : (provider.bleDevices.length + provider.classicBTDevices.length);

        if (deviceCount == 0) {
          return _buildEmptyState(
            icon: Icons.devices_other,
            message: 'Tidak ada perangkat.\nTap scan untuk mencari.',
            color: AppColors.textSecondary,
          );
        }

        // Device list (BLE + Classic BT combined)
        if (provider.mode == ConnectionMode.wifi) {
          return ListView.builder(
            itemCount: provider.wifiDevices.length,
            itemBuilder: (context, index) {
              return _buildWiFiDeviceCard(
                provider.wifiDevices[index],
                provider,
              );
            },
          );
        } else {
          // Combined list: BLE devices first, then Classic BT
          final totalDevices = provider.bleDevices.length + provider.classicBTDevices.length;
          return ListView.builder(
            itemCount: totalDevices,
            itemBuilder: (context, index) {
              if (index < provider.bleDevices.length) {
                // BLE device
                return _buildBLEDeviceCard(
                  provider.bleDevices[index],
                  provider,
                );
              } else {
                // Classic BT device
                final classicIndex = index - provider.bleDevices.length;
                return _buildClassicBTDeviceCard(
                  provider.classicBTDevices[classicIndex],
                  provider,
                );
              }
            },
          );
        }
      },
    );
  }

  Widget _buildWiFiDeviceCard(
    DeviceInfo device,
    cp.ConnectionProvider provider,
  ) {
    final isConnecting = provider.state == cp.ConnectionState.connecting;

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: GlassCard(
        onTap: isConnecting ? null : () => _connectToDevice(device),
        child: Row(
          children: [
            // Icon
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: AppColors.cardBackgroundLight,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(
                Icons.router,
                color: AppColors.primaryPurple,
                size: 24,
              ),
            ),
            const SizedBox(width: 16),
            // Device info
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    device.displayName,
                    style: AppTypography.bodyLarge,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Text(device.ip, style: AppTypography.caption),
                ],
              ),
            ),
            // Arrow icon
            const Icon(
              Icons.chevron_right,
              color: AppColors.textSecondary,
              size: 24,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBLEDeviceCard(
    BLEDeviceInfo device,
    cp.ConnectionProvider provider,
  ) {
    final isConnecting = provider.state == cp.ConnectionState.connecting;

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: GlassCard(
        onTap: isConnecting ? null : () => _connectToDevice(device),
        child: Row(
          children: [
            // Icon
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: AppColors.cardBackgroundLight,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(
                Icons.bluetooth,
                color: AppColors.primaryPurple,
                size: 24,
              ),
            ),
            const SizedBox(width: 16),
            // Device info
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    device.displayName,
                    style: AppTypography.bodyLarge,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Signal: ${device.rssi} dBm',
                    style: AppTypography.caption,
                  ),
                ],
              ),
            ),
            // Arrow icon
            const Icon(
              Icons.chevron_right,
              color: AppColors.textSecondary,
              size: 24,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildClassicBTDeviceCard(
    ClassicBTDeviceInfo device,
    cp.ConnectionProvider provider,
  ) {
    final isConnecting = provider.state == cp.ConnectionState.connecting;

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: GlassCard(
        onTap: isConnecting ? null : () => _connectToDevice(device),
        child: Row(
          children: [
            // Icon
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: AppColors.cardBackgroundLight,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                Icons.bluetooth,
                color: device.isBonded ? AppColors.accentGreen : AppColors.primaryPurple,
                size: 24,
              ),
            ),
            const SizedBox(width: 16),
            // Device info
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          device.displayName,
                          style: AppTypography.bodyLarge,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (device.isBonded)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.accentGreen.withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            'PAIRED',
                            style: AppTypography.caption.copyWith(
                              color: AppColors.accentGreen,
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Classic Bluetooth',
                    style: AppTypography.caption,
                  ),
                ],
              ),
            ),
            // Arrow icon
            const Icon(
              Icons.chevron_right,
              color: AppColors.textSecondary,
              size: 24,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState({
    required IconData icon,
    required String message,
    required Color color,
  }) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 64, color: color),
          const SizedBox(height: 16),
          Text(
            message,
            style: AppTypography.bodyLarge.copyWith(color: color),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  // Actions
  Future<void> _scanDevices() async {
    final provider = context.read<cp.ConnectionProvider>();

    // Request BLE permissions for Android 12+
    if (provider.mode != ConnectionMode.wifi) {
      final bluetoothScan = await Permission.bluetoothScan.request();
      final bluetoothConnect = await Permission.bluetoothConnect.request();
      final location = await Permission.locationWhenInUse.request();

      if (bluetoothScan.isDenied ||
          bluetoothConnect.isDenied ||
          location.isDenied) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Bluetooth and Location permissions required for BLE scan',
                style: AppTypography.bodyLarge,
              ),
              backgroundColor: AppColors.accentRed,
              behavior: SnackBarBehavior.floating,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              action: SnackBarAction(
                label: 'Settings',
                textColor: AppColors.textPrimary,
                onPressed: () => openAppSettings(),
              ),
            ),
          );
        }
        return;
      }
    }

    await provider.scanDevices();
  }

  Future<void> _connectToDevice(dynamic device) async {
    final provider = context.read<cp.ConnectionProvider>();

    // If already connected, disconnect first
    if (provider.isConnected) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Disconnecting current device...'),
            duration: Duration(seconds: 1),
          ),
        );
      }

      try {
        await provider.disconnect();
        // Wait longer for socket cleanup
        await Future.delayed(const Duration(seconds: 2));
      } catch (e) {
        // Ignore disconnect error, try connect anyway
      }
    }

    try {
      // Determine device type and connect accordingly
      String deviceName;

      if (device is DeviceInfo) {
        // WiFi device
        deviceName = device.displayName;
        await provider.connect(device);
      } else if (device is BLEDeviceInfo) {
        // BLE device
        deviceName = device.displayName;
        await provider.connect(device);
      } else if (device is ClassicBTDeviceInfo) {
        // Classic BT device - need to implement connectClassicBT
        deviceName = device.displayName;
        await provider.connectClassicBT(device.address, device.name);
      } else {
        throw Exception('Unknown device type');
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Connected to $deviceName',
              style: AppTypography.bodyLarge,
            ),
            backgroundColor: AppColors.accentGreen,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        );

        // Navigate back to home
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              _humanizeError(provider.errorMessage ?? e.toString()),
              style: AppTypography.bodyLarge,
            ),
            backgroundColor: AppColors.accentRed,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        );
      }
    }
  }

  Future<void> _disconnect() async {
    final provider = context.read<cp.ConnectionProvider>();

    try {
      await provider.disconnect();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Disconnected successfully',
              style: AppTypography.bodyLarge,
            ),
            backgroundColor: AppColors.accentGreen,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Disconnect failed: $e',
              style: AppTypography.bodyLarge,
            ),
            backgroundColor: AppColors.accentRed,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        );
      }
    }
  }

  Future<void> _connectToManualIP() async {
    final ip = _ipController.text.trim();
    final port = int.tryParse(_portController.text.trim()) ?? 80;

    if (ip.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('IP address tidak boleh kosong', style: AppTypography.bodyLarge),
          backgroundColor: AppColors.accentRed,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      );
      return;
    }

    final provider = context.read<cp.ConnectionProvider>();

    // If already connected, disconnect first
    if (provider.isConnected) {
      try {
        await provider.disconnect();
        await Future.delayed(const Duration(seconds: 1));
      } catch (e) {
        // Ignore
      }
    }

    try {
      await provider.connectWiFi(ip, port: port);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Connected to $ip:$port', style: AppTypography.bodyLarge),
            backgroundColor: AppColors.accentGreen,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
        );

        Navigator.of(context).pop();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              _humanizeError(provider.errorMessage ?? e.toString()),
              style: AppTypography.bodyLarge,
            ),
            backgroundColor: AppColors.accentRed,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
        );
      }
    }
  }
}
