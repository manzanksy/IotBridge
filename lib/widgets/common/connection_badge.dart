import 'package:material_ui/material_ui.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_typography.dart';
import '../../models/connection_config.dart';

/// Connection status badge for header
class ConnectionBadge extends StatelessWidget {
  final bool isConnected;
  final ConnectionMode? connectionMode;
  final String? deviceName;
  final VoidCallback? onTap;

  const ConnectionBadge({
    super.key,
    required this.isConnected,
    this.connectionMode,
    this.deviceName,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: AppColors.cardBackground.withValues(alpha: 0.6),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: _getBorderColor(), width: 1),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(_getIcon(), size: 16, color: _getIconColor()),
            const SizedBox(width: 6),
            Text(
              _getStatusText(),
              style: AppTypography.bodySmall.copyWith(
                color: _getTextColor(),
                fontSize: 12,
              ),
            ),
          ],
        ),
      ),
    );
  }

  IconData _getIcon() {
    if (!isConnected) return Icons.signal_wifi_off;

    if (connectionMode == ConnectionMode.wifi) {
      return Icons.wifi;
    } else {
      return Icons.bluetooth_connected;
    }
  }

  Color _getIconColor() {
    return isConnected ? AppColors.accentGreen : AppColors.textSecondary;
  }

  Color _getTextColor() {
    return isConnected ? AppColors.textPrimary : AppColors.textSecondary;
  }

  Color _getBorderColor() {
    return isConnected
        ? AppColors.accentGreen.withValues(alpha: 0.3)
        : AppColors.borderWhite;
  }

  String _getStatusText() {
    if (!isConnected) return 'Not Connected';

    if (deviceName != null && deviceName!.isNotEmpty) {
      return deviceName!;
    }

    return connectionMode == ConnectionMode.wifi
        ? 'WiFi Connected'
        : 'BLE Connected';
  }
}
