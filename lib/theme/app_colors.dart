import 'package:material_ui/material_ui.dart';

/// App color palette - Dark theme, graphite + sky blue accent
class AppColors {
  AppColors._(); // Private constructor to prevent instantiation

  // Primary Colors
  static const Color accent = Color(0xFF5B9EFF);
  static const Color darkBackground = Color(0xFF0F1115);
  static const Color cardBackground = Color(0xFF171A21);
  static const Color cardBackgroundLight = Color(0xFF222633);

  // Text Colors
  static const Color textPrimary = Color(0xFFEDEFF2);
  static const Color textSecondary = Color(0xFFA7AEBA);
  static const Color textTertiary = Color(0xFF7B8394);

  // Accent Colors
  static const Color accentGold = Color(0xFFD9A84E);
  static const Color accentGreen = Color(0xFF4CC38A);
  static const Color accentRed = Color(0xFFE5484D);

  // Border & Shadow
  static const Color borderWhite = Color(0x14EDEFF2); // white with 8% opacity
  static const Color shadowBlack = Color(0x14000000); // black with 8% opacity

  /// Legacy name used across the app. Points to [accent].
  static const Color primaryPurple = accent;
}
