import 'package:material_ui/material_ui.dart';
import 'package:fl_chart/fl_chart.dart';

import '../../models/widget_config.dart';
import '../../models/sensor_data.dart';
import '../../providers/data_provider.dart';
import '../../providers/connection_provider.dart';
import '../../services/database_service.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_typography.dart';
import '../common/glass_card.dart';

import 'package:provider/provider.dart';

/// Chart widget for displaying sensor data history
class ChartWidget extends StatefulWidget {
  final WidgetConfig config;

  const ChartWidget({super.key, required this.config});

  @override
  State<ChartWidget> createState() => _ChartWidgetState();
}

class _ChartWidgetState extends State<ChartWidget> {
  final DatabaseService _dbService = DatabaseService();
  List<SensorData> _dataPoints = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadHistoricalData();
    _startMonitoring();
  }

  @override
  void dispose() {
    _stopMonitoring();
    super.dispose();
  }

  Future<void> _loadHistoricalData() async {
    try {
      final data = await _dbService.queryDataByWidget(
        widget.config.id,
        limit: 50,
      );
      if (mounted) {
        setState(() {
          _dataPoints = data.reversed.toList(); // Oldest to newest
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  void _startMonitoring() {
    final dataProvider = context.read<DataProvider>();
    dataProvider.startMonitoring(widget.config);

    // Listen to new data
    dataProvider.getDataStream(widget.config.id).listen((data) {
      if (mounted) {
        setState(() {
          _dataPoints.add(data);
          // Keep only last 50 points
          if (_dataPoints.length > 50) {
            _dataPoints.removeAt(0);
          }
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
      height: 200,
      child: Column(
        children: [
          // Header with icon and name
          Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: !isConnected
                      ? AppColors.cardBackgroundLight.withValues(alpha: 0.5)
                      : AppColors.primaryPurple.withValues(alpha: 0.2),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.show_chart,
                  color: !isConnected ? AppColors.textTertiary : AppColors.primaryPurple,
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
          const SizedBox(height: 12),
          // Chart
          Expanded(
            child: !isConnected
                ? Center(
                    child: Text(
                      'Belum ada data',
                      style: AppTypography.bodySmall.copyWith(
                        color: AppColors.textTertiary,
                      ),
                    ),
                  )
                : _isLoading
                    ? const Center(
                        child: CircularProgressIndicator(
                          valueColor: AlwaysStoppedAnimation<Color>(
                            AppColors.primaryPurple,
                          ),
                        ),
                      )
                    : _dataPoints.isEmpty
                        ? Center(
                            child: Text(
                              'Belum ada data',
                              style: AppTypography.bodySmall,
                            ),
                          )
                        : _buildChart(),
          ),
        ],
      ),
    );
  }

  Widget _buildChart() {
    final spots = _dataPoints.asMap().entries.map((entry) {
      return FlSpot(entry.key.toDouble(), entry.value.value);
    }).toList();

    return Padding(
      padding: const EdgeInsets.only(right: 12, top: 10, bottom: 4),
      child: LineChart(
        LineChartData(
          gridData: FlGridData(
            show: true,
            drawVerticalLine: false,
            getDrawingHorizontalLine: (value) {
              return FlLine(
                color: AppColors.borderWhite.withValues(alpha: 0.2),
                strokeWidth: 0.8,
              );
            },
          ),
          titlesData: FlTitlesData(
            show: true,
            rightTitles: const AxisTitles(
              sideTitles: SideTitles(showTitles: false),
            ),
            topTitles: const AxisTitles(
              sideTitles: SideTitles(showTitles: false),
            ),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 28,
                interval: _dataPoints.length > 6 ? (_dataPoints.length / 3).ceilToDouble() : 1,
                getTitlesWidget: (value, meta) {
                  final index = value.toInt();
                  if (index < 0 || index >= _dataPoints.length) {
                    return const SizedBox.shrink();
                  }
                  final data = _dataPoints[index];
                  final time =
                      '${data.timestamp.hour.toString().padLeft(2, '0')}:${data.timestamp.minute.toString().padLeft(2, '0')}';
                  return Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      time,
                      style: AppTypography.caption.copyWith(fontSize: 8),
                    ),
                  );
                },
              ),
            ),
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 40,
                interval: _calculateYInterval(),
                getTitlesWidget: (value, meta) {
                  return Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: Text(
                      value.toInt().toString(),
                      style: AppTypography.caption.copyWith(fontSize: 8),
                      textAlign: TextAlign.right,
                    ),
                  );
                },
              ),
            ),
          ),
          borderData: FlBorderData(show: false),
          lineBarsData: [
            LineChartBarData(
              spots: spots,
              isCurved: true,
              color: AppColors.accentGreen,
              barWidth: 2,
              isStrokeCapRound: true,
              dotData: const FlDotData(show: false),
              belowBarData: BarAreaData(
                show: true,
                gradient: LinearGradient(
                  colors: [
                    AppColors.accentGreen.withValues(alpha: 0.15),
                    AppColors.primaryPurple.withValues(alpha: 0.0),
                  ],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                ),
              ),
            ),
          ],
          minY: _getMinY(),
          maxY: _getMaxY(),
        ),
      ),
    );
  }

  double _calculateYInterval() {
    if (_dataPoints.isEmpty) return 10;
    final range = _getMaxY() - _getMinY();
    if (range <= 20) return 5;
    if (range <= 50) return 10;
    if (range <= 100) return 20;
    return 50;
  }

  double _getMinY() {
    if (_dataPoints.isEmpty) return 0;
    final values = _dataPoints.map((d) => d.value).toList();
    final min = values.reduce((a, b) => a < b ? a : b);
    return (min - 5).floorToDouble();
  }

  double _getMaxY() {
    if (_dataPoints.isEmpty) return 100;
    final values = _dataPoints.map((d) => d.value).toList();
    final max = values.reduce((a, b) => a > b ? a : b);
    return (max + 5).ceilToDouble();
  }
}
