import 'package:material_ui/material_ui.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_typography.dart';

/// Custom styled slider with range indicators
class CustomSlider extends StatelessWidget {
  final double value;
  final double min;
  final double max;
  final int? divisions;
  final ValueChanged<double>? onChanged;
  final bool showRangeIndicators;
  final List<String>? customLabels;

  const CustomSlider({
    super.key,
    required this.value,
    this.min = 0,
    this.max = 100,
    this.divisions,
    this.onChanged,
    this.showRangeIndicators = true,
    this.customLabels,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        SliderTheme(
          data: SliderThemeData(
            trackHeight: 8,
            activeTrackColor: AppColors.primaryPurple,
            inactiveTrackColor: AppColors.cardBackgroundLight,
            thumbColor: AppColors.textPrimary,
            thumbShape: const RoundSliderThumbShape(
              enabledThumbRadius: 12,
              elevation: 4,
            ),
            overlayColor: AppColors.primaryPurple.withValues(alpha: 0.2),
            overlayShape: const RoundSliderOverlayShape(overlayRadius: 20),
            trackShape: const RoundedRectSliderTrackShape(),
          ),
          child: Slider(
            value: value.clamp(min, max),
            min: min,
            max: max,
            divisions: divisions,
            onChanged: onChanged,
          ),
        ),
        if (showRangeIndicators) ...[
          const SizedBox(height: 8),
          _buildRangeIndicators(),
        ],
      ],
    );
  }

  Widget _buildRangeIndicators() {
    final labels = _generateLabels();

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: labels.map((label) {
          return Text(
            label,
            style: AppTypography.caption.copyWith(
              color: AppColors.textTertiary,
            ),
          );
        }).toList(),
      ),
    );
  }

  List<String> _generateLabels() {
    if (customLabels != null && customLabels!.isNotEmpty) {
      return customLabels!;
    }

    // Generate 5 evenly spaced labels
    final step = (max - min) / 4;
    return List.generate(5, (index) {
      final value = min + (step * index);
      return value % 1 == 0
          ? value.toInt().toString()
          : value.toStringAsFixed(1);
    });
  }
}
