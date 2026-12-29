import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/widget_config.dart';
import '../../providers/data_provider.dart';
import '../../providers/connection_provider.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_typography.dart';
import '../common/glass_card.dart';

/// Pushbutton widget - tombol tekan-tahan: press kirim payload, release kirim release payload
class PushbuttonWidget extends StatefulWidget {
  final WidgetConfig config;

  const PushbuttonWidget({super.key, required this.config});

  @override
  State<PushbuttonWidget> createState() => _PushbuttonWidgetState();
}

class _PushbuttonWidgetState extends State<PushbuttonWidget> {
  bool _isLoading = false;
  bool _showError = false;
  bool _isPressed = false;
  bool _pressHandled = false; // sudah kirim press payload
  String? _errorMessage;

  @override
  Widget build(BuildContext context) {
    final connectionProvider = context.watch<ConnectionProvider>();
    final isConnected = connectionProvider.isConnected;

    return GlassCard(
      height: 180,
      enableScaleAnimation: false,
      child: Column(
        children: [
          // Icon + nama di atas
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
                  Icons.touch_app_outlined,
                  color: !isConnected
                      ? AppColors.textTertiary
                      : AppColors.primaryPurple,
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
          const Spacer(),
          // Pushbutton di tengah — terasa tombol tekan
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: _buildPushButton(isConnected),
          ),
          const Spacer(),
          // Status error
          if (_errorMessage != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8, left: 8, right: 8),
              child: Text(
                _errorMessage!,
                style: AppTypography.caption.copyWith(
                  color: AppColors.accentRed,
                ),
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

  Widget _buildPushButton(bool isConnected) {
    final canPress = isConnected && !_isLoading && !_showError;

    return Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: canPress ? (_) => _onPress() : null,
      onPointerUp: _pressHandled ? (_) => _onRelease() : null,
      onPointerCancel: _pressHandled ? (_) => _onRelease() : null,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 80),
        curve: Curves.easeOut,
        margin: EdgeInsets.only(top: _isPressed ? 4 : 0, bottom: _isPressed ? 0 : 4),
        width: double.infinity,
        height: 54,
        decoration: BoxDecoration(
          gradient: !isConnected
              ? null
              : _showError
                  ? null
                  : LinearGradient(
                      colors: _isPressed
                          ? const [Color(0xFF3F78D4), Color(0xFF4E8AE6)]
                          : const [
                              Color(0xFF8AB8FF),
                              AppColors.primaryPurple,
                            ],
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                    ),
          color: !isConnected
              ? AppColors.cardBackgroundLight.withValues(alpha: 0.3)
              : _showError
                  ? AppColors.accentRed
                  : null,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: Colors.white.withValues(alpha: _isPressed ? 0.08 : 0.25),
            width: 1.5,
          ),
          boxShadow: canPress && !_isPressed
              ? [
                  // 3D Bottom Bevel / Base Shadow
                  BoxShadow(
                    color: const Color(0xFF2E5EA8),
                    offset: const Offset(0, 5),
                    blurRadius: 0,
                  ),
                  BoxShadow(
                    color: AppColors.primaryPurple.withValues(alpha: 0.4),
                    blurRadius: 12,
                    offset: const Offset(0, 6),
                  ),
                ]
              : [
                  // Subtle shadow when pressed down
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.3),
                    blurRadius: 2,
                    offset: const Offset(0, 1),
                  ),
                ],
        ),
        child: Center(
          child: _buildButtonContent(isConnected),
        ),
      ),
    );
  }

  Widget _buildButtonContent(bool isConnected) {
    if (_showError) {
      return const Icon(
        Icons.cancel,
        color: AppColors.textPrimary,
        size: 28,
      );
    }

    final buttonLabel = widget.config.buttonLabel ?? 'PUSH';
    return Text(
      buttonLabel.toUpperCase(),
      style: AppTypography.bodyLarge.copyWith(
        color: !isConnected ? AppColors.textTertiary : AppColors.textPrimary,
        fontWeight: FontWeight.w700,
        fontSize: 16,
        letterSpacing: 1.0,
      ),
    );
  }

  Future<void> _onPress() async {
    if (_pressHandled) return;

    setState(() {
      _isPressed = true;
      _pressHandled = true;
      _isLoading = true;
      _errorMessage = null;
    });

    final minLoadingTime = Future.delayed(const Duration(milliseconds: 150));

    try {
      final dataProvider = context.read<DataProvider>();
      await dataProvider.executePushbutton(widget.config);
      await minLoadingTime;

      if (!mounted) return;
      setState(() {
        _isLoading = false;
      });
    } catch (e) {
      await minLoadingTime;
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _showError = true;
        _errorMessage = 'Failed: ${e.toString()}';
      });
    }
  }

  Future<void> _onRelease() async {
    if (!_pressHandled) return;

    setState(() {
      _isPressed = false;
      _pressHandled = false;
      _showError = false;
    });

    try {
      final dataProvider = context.read<DataProvider>();
      await dataProvider.releasePushbutton(widget.config);
    } catch (e) {
      // Ignore release errors
    }
  }
}
