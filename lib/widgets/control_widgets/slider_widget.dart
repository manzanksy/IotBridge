import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../models/widget_config.dart';
import '../../providers/data_provider.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_typography.dart';
import '../common/glass_card.dart';
import '../common/custom_slider.dart';

import '../../providers/connection_provider.dart';
import 'package:provider/provider.dart';

/// Slider control widget for analog control
class SliderWidget extends StatefulWidget {
  final WidgetConfig config;

  const SliderWidget({super.key, required this.config});

  @override
  State<SliderWidget> createState() => _SliderWidgetState();
}

class _SliderWidgetState extends State<SliderWidget> {
  late double _value;
  Timer? _throttleTimer;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _value = _getInitialValue();
  }

  @override
  void dispose() {
    _throttleTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final connectionProvider = context.watch<ConnectionProvider>();
    final isConnected = connectionProvider.isConnected;
    final min = _getMin();
    final max = _getMax();

    return GlassCard(
      height: 180,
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
                      : AppColors.primaryPurple.withValues(alpha: 0.2),
                  shape: BoxShape.circle,
                ),
                child: _isLoading
                    ? const Center(
                        child: SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            valueColor: AlwaysStoppedAnimation<Color>(
                              AppColors.primaryPurple,
                            ),
                          ),
                        ),
                      )
                    : Icon(
                        Icons.tune,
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
          const Spacer(),
          // Current value
          Text(
            _value.toInt().toString(),
            style: AppTypography.valueText.copyWith(
              fontSize: 32,
              color: !isConnected ? AppColors.textTertiary : AppColors.textPrimary,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 16),
          // Slider
          AbsorbPointer(
            absorbing: !isConnected,
            child: Opacity(
              opacity: !isConnected ? 0.5 : 1.0,
              child: CustomSlider(
                value: _value,
                min: min,
                max: max,
                onChanged: _onSliderChanged,
                showRangeIndicators: false,
              ),
            ),
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }

  void _onSliderChanged(double value) {
    setState(() {
      _value = value;
    });

    // Throttle command sending (200ms delay)
    _throttleTimer?.cancel();
    _throttleTimer = Timer(const Duration(milliseconds: 200), () {
      _sendCommand(value);
    });
  }

  Future<void> _sendCommand(double value) async {
    setState(() {
      _isLoading = true;
    });

    try {
      final dataProvider = context.read<DataProvider>();
      await dataProvider.sendCommand(widget.config, value.toInt());
    } catch (e) {
      // Silently handle errors for slider (non-critical)
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  double _getInitialValue() {
    final params = widget.config.params;
    if (params != null && params.containsKey('initial')) {
      return (params['initial'] as num).toDouble();
    }
    return _getMin();
  }

  double _getMin() {
    final params = widget.config.params;
    if (params != null && params.containsKey('min')) {
      return (params['min'] as num).toDouble();
    }
    return 0;
  }

  double _getMax() {
    final params = widget.config.params;
    if (params != null && params.containsKey('max')) {
      return (params['max'] as num).toDouble();
    }
    return 100;
  }
}
