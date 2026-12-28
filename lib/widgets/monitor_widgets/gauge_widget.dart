import 'package:material_ui/material_ui.dart';

import '../../models/widget_config.dart';
import '../../models/sensor_data.dart';
import '../../providers/data_provider.dart';
import '../../providers/connection_provider.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_typography.dart';
import '../common/glass_card.dart';

import 'package:provider/provider.dart';

/// Gauge widget for displaying sensor values
class GaugeWidget extends StatefulWidget {
  final WidgetConfig config;

  const GaugeWidget({super.key, required this.config});

  @override
  State<GaugeWidget> createState() => _GaugeWidgetState();
}

class _GaugeWidgetState extends State<GaugeWidget> {
  SensorData? _latestData;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _startMonitoring();
  }

  @override
  void dispose() {
    _stopMonitoring();
    super.dispose();
  }

  void _startMonitoring() {
    final dataProvider = context.read<DataProvider>();
    dataProvider.startMonitoring(widget.config);

    // Listen to data stream
    dataProvider.getDataStream(widget.config.id).listen((data) {
      if (mounted) {
        setState(() {
          _latestData = data;
          _isLoading = false;
        });
      }
    });
  }

  void _stopMonitoring() {
    try {
      if (mounted) {
        final dataProvider = context.read<DataProvider>();
        dataProvider.stopMonitoring(widget.config.id);
      }
    } catch (e) {
      // Context might be null during dispose, ignore
    }
  }

  @override
  Widget build(BuildContext context) {
    final connectionProvider = context.watch<ConnectionProvider>();
    final isConnected = connectionProvider.isConnected;

    return GlassCard(
      height: 140,
      child: Column(
        children: [
          // Header: icon + name
          Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: !isConnected
                      ? AppColors.cardBackgroundLight.withValues(alpha: 0.5)
                      : AppColors.accentGreen.withValues(alpha: 0.2),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.sensors,
                  color: !isConnected ? AppColors.textTertiary : AppColors.accentGreen,
                  size: 18,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  widget.config.name,
                  style: AppTypography.bodyLarge.copyWith(
                    fontSize: 14,
                    color: !isConnected ? AppColors.textTertiary : AppColors.textPrimary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const Spacer(),
          // Value display
          !isConnected
              ? Text(
                  'Belum ada data',
                  style: AppTypography.bodySmall.copyWith(
                    color: AppColors.textTertiary,
                  ),
                  textAlign: TextAlign.center,
                )
              : _isLoading
                  ? const SizedBox(
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          AppColors.accentGreen,
                        ),
                      ),
                    )
                  : Text(
                      _getDisplayValue(),
                      style: AppTypography.valueText.copyWith(
                        fontSize: 28,
                        color: AppColors.textPrimary,
                      ),
                      textAlign: TextAlign.center,
                    ),
          const Spacer(),
        ],
      ),
    );
  }

  String _getDisplayValue() {
    if (_latestData == null) return '--';

    final unit = _latestData!.unit ?? _getUnitFromConfig();
    if (unit != null && unit.isNotEmpty) {
      return '${_latestData!.value.toStringAsFixed(1)}$unit';
    }
    return _latestData!.value.toStringAsFixed(1);
  }

  String? _getUnitFromConfig() {
    final params = widget.config.params;
    if (params != null && params.containsKey('unit')) {
      return params['unit'] as String?;
    }
    return null;
  }
}
