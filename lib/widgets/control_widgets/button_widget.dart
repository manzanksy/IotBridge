import 'package:material_ui/material_ui.dart';

import '../../models/widget_config.dart';
import '../../providers/data_provider.dart';
import '../../providers/connection_provider.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_typography.dart';
import '../common/glass_card.dart';

import 'package:provider/provider.dart';

/// Button control widget for ON/OFF commands
class ButtonWidget extends StatefulWidget {
  final WidgetConfig config;

  const ButtonWidget({super.key, required this.config});

  @override
  State<ButtonWidget> createState() => _ButtonWidgetState();
}

class _ButtonWidgetState extends State<ButtonWidget> {
  bool _isOn = false;
  bool _isLoading = false;
  String? _errorMessage;

  @override
  Widget build(BuildContext context) {
    final connectionProvider = context.watch<ConnectionProvider>();
    final isConnected = connectionProvider.isConnected;

    return GlassCard(
      height: 180,
      child: Column(
        children: [
          // Icon + nama di atas (sama persis dengan widget lain)
          Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: !isConnected
                      ? AppColors.cardBackgroundLight.withValues(alpha: 0.5)
                      : _isOn
                          ? AppColors.accentGold.withValues(alpha: 0.2)
                          : AppColors.cardBackgroundLight,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.lightbulb_outline,
                  color: !isConnected
                      ? AppColors.textTertiary
                      : _isOn
                          ? AppColors.accentGold
                          : AppColors.textSecondary,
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
          // Tombol ON/OFF di tengah
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: GestureDetector(
              onTap: (!isConnected || _isLoading) ? null : _toggleState,
              child: Container(
                width: double.infinity,
                height: 56,
                decoration: BoxDecoration(
                  color: !isConnected
                      ? AppColors.cardBackgroundLight.withValues(alpha: 0.3)
                      : _isOn
                          ? AppColors.accentGold
                          : AppColors.cardBackgroundLight,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: _isOn && isConnected
                      ? [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.2),
                            blurRadius: 4,
                            offset: const Offset(0, 2),
                          ),
                        ]
                      : null,
                ),
                child: Center(
                  child: _isLoading
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            valueColor: AlwaysStoppedAnimation<Color>(
                              AppColors.textSecondary,
                            ),
                          ),
                        )
                      : Text(
                          _isOn ? 'ON' : 'OFF',
                          style: AppTypography.bodyLarge.copyWith(
                            color: !isConnected
                                ? AppColors.textTertiary
                                : _isOn
                                    ? AppColors.darkBackground
                                    : AppColors.textSecondary,
                            fontWeight: FontWeight.w700,
                            fontSize: 20,
                          ),
                        ),
                ),
              ),
            ),
          ),
          const Spacer(),
          // Status error saja yang muncul (jika ada)
          if (_errorMessage != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8, left: 8, right: 8),
              child: Text(
                _errorMessage!,
                style: AppTypography.caption.copyWith(color: AppColors.accentRed),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
              ),
            )
          else
            const SizedBox(height: 8),
        ],
      ),
    );
  }

  Future<void> _toggleState() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    final newState = !_isOn;

    try {
      final dataProvider = context.read<DataProvider>();
      await dataProvider.sendCommand(widget.config, newState);

      setState(() {
        _isOn = newState;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _errorMessage = 'Failed: ${e.toString()}';
        _isLoading = false;
      });
    }
  }
}
