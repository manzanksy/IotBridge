import 'package:material_ui/material_ui.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:provider/provider.dart';

import '../../models/widget_config.dart';
import '../../models/dual_sensor_data.dart';
import '../../providers/data_provider.dart';
import '../../providers/connection_provider.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_typography.dart';
import '../common/glass_card.dart';

/// Dual monitor widget for sensors with 2 values (e.g. DHT: temperature + humidity)
class DualMonitorWidget extends StatefulWidget {
  final WidgetConfig config;

  const DualMonitorWidget({super.key, required this.config});

  @override
  State<DualMonitorWidget> createState() => _DualMonitorWidgetState();
}

class _DualMonitorWidgetState extends State<DualMonitorWidget> {
  static const Color _humidityColor = Color(0xFF00D9FF);

  final List<DualSensorData> _dataPoints = [];
  DualSensorData? _latest;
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

    dataProvider.getDualDataStream(widget.config.id).listen((data) {
      if (mounted) {
        setState(() {
          _latest = data;
          _dataPoints.add(data);

          // Keep max 50 points
          if (_dataPoints.length > 50) {
            _dataPoints.removeAt(0);
          }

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
      // Context might be null during dispose
    }
  }

  @override
  Widget build(BuildContext context) {
    final connectionProvider = context.watch<ConnectionProvider>();
    final isConnected = connectionProvider.isConnected;

    return GlassCard(
      height: 250,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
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
                  Icons.thermostat,
                  color: !isConnected
                      ? AppColors.textTertiary
                      : AppColors.accentGreen,
                  size: 18,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  widget.config.name,
                  style: AppTypography.bodyLarge.copyWith(
                    fontSize: 14,
                    color: !isConnected
                        ? AppColors.textTertiary
                        : AppColors.textPrimary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          if (!isConnected)
            Expanded(
              child: Center(
                child: Text(
                  'Belum ada data',
                  style: AppTypography.bodySmall.copyWith(
                    color: AppColors.textTertiary,
                  ),
                ),
              ),
            )
          else ...[
            // Metric tiles side by side
            Row(
              children: [
                Expanded(
                  child: _buildMetricTile(
                    label: _latest?.label1 ?? 'Suhu',
                    value: _latest?.value1,
                    unit: _latest?.unit1 ?? '°C',
                    color: AppColors.primaryPurple,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _buildMetricTile(
                    label: _latest?.label2 ?? 'Kelembapan',
                    value: _latest?.value2,
                    unit: _latest?.unit2 ?? '%',
                    color: _humidityColor,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Sparklines: one per metric, own scale
            Expanded(
              child: _isLoading
                  ? const Center(
                      child: SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          valueColor: AlwaysStoppedAnimation<Color>(
                            AppColors.primaryPurple,
                          ),
                        ),
                      ),
                    )
                  : _dataPoints.isEmpty
                      ? Center(
                          child: Text(
                            'Belum ada data',
                            style: AppTypography.bodySmall.copyWith(
                              color: AppColors.textTertiary,
                            ),
                          ),
                        )
                      : Column(
                          children: [
                            Expanded(
                              child: _buildSparkline(
                                values: _dataPoints.map((d) => d.value1).toList(),
                                color: AppColors.primaryPurple,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Expanded(
                              child: _buildSparkline(
                                values: _dataPoints.map((d) => d.value2).toList(),
                                color: _humidityColor,
                              ),
                            ),
                          ],
                        ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildMetricTile({
    required String label,
    required double? value,
    required String unit,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  label,
                  style: AppTypography.bodySmall.copyWith(
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                    color: color,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(
                  value != null ? value.toStringAsFixed(1) : '--',
                  style: AppTypography.valueText.copyWith(
                    fontSize: 26,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(width: 3),
                Text(
                  unit,
                  style: AppTypography.bodySmall.copyWith(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: color,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSparkline({required List<double> values, required Color color}) {
    final spots = values
        .asMap()
        .entries
        .map((e) => FlSpot(e.key.toDouble(), e.value))
        .toList();

    final min = values.reduce((a, b) => a < b ? a : b);
    final max = values.reduce((a, b) => a > b ? a : b);
    final span = (max - min).abs();
    final pad = span < 1 ? 1.0 : span * 0.15;

    return LineChart(
      LineChartData(
        minY: min - pad,
        maxY: max + pad,
        gridData: const FlGridData(show: false),
        titlesData: FlTitlesData(
          show: true,
          topTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
          rightTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
          leftTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 14,
              interval: _dataPoints.length > 4
                  ? (_dataPoints.length / 2).ceilToDouble()
                  : 1,
              getTitlesWidget: (value, meta) {
                final index = value.toInt();
                if (index < 0 || index >= _dataPoints.length) {
                  return const SizedBox.shrink();
                }
                final data = _dataPoints[index];
                final time =
                    '${data.timestamp.hour.toString().padLeft(2, '0')}:${data.timestamp.minute.toString().padLeft(2, '0')}';
                return Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(
                    time,
                    style: AppTypography.caption.copyWith(
                      fontSize: 7,
                      color: AppColors.textTertiary,
                    ),
                  ),
                );
              },
            ),
          ),
        ),
        borderData: FlBorderData(show: false),
        lineTouchData: const LineTouchData(enabled: false),
        lineBarsData: [
          LineChartBarData(
            spots: spots,
            isCurved: true,
            preventCurveOverShooting: true,
            color: color,
            barWidth: 2,
            isStrokeCapRound: true,
            dotData: FlDotData(show: spots.length < 2),
            belowBarData: BarAreaData(
              show: true,
              gradient: LinearGradient(
                colors: [
                  color.withValues(alpha: 0.22),
                  color.withValues(alpha: 0.0),
                ],
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
