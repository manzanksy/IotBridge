import 'package:material_ui/material_ui.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_typography.dart';

/// Custom button with primary, secondary, and icon button variants
class CustomButton extends StatelessWidget {
  final String? label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final bool isLoading;
  final ButtonVariant variant;
  final double? width;
  final double height;

  const CustomButton({
    super.key,
    this.label,
    this.icon,
    this.onPressed,
    this.isLoading = false,
    this.variant = ButtonVariant.primary,
    this.width,
    this.height = 56,
  });

  const CustomButton.icon({
    super.key,
    required this.icon,
    required this.onPressed,
    this.isLoading = false,
  }) : label = null,
       variant = ButtonVariant.icon,
       width = 48,
       height = 48;

  @override
  Widget build(BuildContext context) {
    debugPrint('[CustomButton] Building button: label=$label, onPressed=${onPressed != null ? "SET" : "NULL"}, isLoading=$isLoading');

    if (variant == ButtonVariant.icon) {
      return _buildIconButton();
    }

    return SizedBox(
      width: width,
      height: height,
      child: ElevatedButton(
        onPressed: isLoading ? null : onPressed,
        style: _getButtonStyle(),
        child: isLoading
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  valueColor: AlwaysStoppedAnimation<Color>(
                    AppColors.textPrimary,
                  ),
                ),
              )
            : _buildButtonContent(),
      ),
    );
  }

  Widget _buildIconButton() {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        shape: BoxShape.circle,
        border: Border.all(color: AppColors.borderWhite, width: 1),
      ),
      child: IconButton(
        icon: isLoading
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  valueColor: AlwaysStoppedAnimation<Color>(
                    AppColors.textPrimary,
                  ),
                ),
              )
            : Icon(icon, color: AppColors.textPrimary, size: 24),
        onPressed: isLoading ? null : onPressed,
      ),
    );
  }

  Widget _buildButtonContent() {
    if (icon != null && label != null) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 20),
          const SizedBox(width: 8),
          Text(label!, style: AppTypography.buttonText),
        ],
      );
    } else if (icon != null) {
      return Icon(icon, size: 24);
    } else {
      return Text(label ?? '', style: AppTypography.buttonText);
    }
  }

  ButtonStyle _getButtonStyle() {
    switch (variant) {
      case ButtonVariant.primary:
        return ElevatedButton.styleFrom(
          backgroundColor: Colors.transparent,
          foregroundColor: AppColors.textPrimary,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 24),
        ).copyWith(
          backgroundColor: WidgetStateProperty.all(Colors.transparent),
        );

      case ButtonVariant.secondary:
        return ElevatedButton.styleFrom(
          backgroundColor: Colors.transparent,
          foregroundColor: AppColors.primaryPurple,
          elevation: 0,
          side: const BorderSide(color: AppColors.primaryPurple, width: 2),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 24),
        );

      case ButtonVariant.icon:
        return ElevatedButton.styleFrom(); // Not used for icon variant
    }
  }

  // Wrap primary button with gradient container
  static Widget withGradient({
    required String label,
    IconData? icon,
    required VoidCallback? onPressed,
    bool isLoading = false,
    double? width,
  }) {
    return Container(
      width: width,
      height: 56,
      decoration: BoxDecoration(
        color: AppColors.primaryPurple,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.2),
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: CustomButton(
        label: label,
        icon: icon,
        onPressed: onPressed,
        isLoading: isLoading,
        variant: ButtonVariant.primary,
        width: width,
      ),
    );
  }
}

enum ButtonVariant { primary, secondary, icon }
