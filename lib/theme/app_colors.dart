import 'package:material_ui/material_ui.dart';

/// App color palette - Dark theme with purple accent
class AppColors {
  AppColors._(); // Private constructor to prevent instantiation

  // Primary Colors
  static const Color primaryPurple = Color(0xFF7B61FF);
  static const Color darkBackground = Color(0xFF0D0D1E);
  static const Color cardBackground = Color(0xFF1A1A2E);
  static const Color cardBackgroundLight = Color(0xFF252538);

  // Text Colors
  static const Color textPrimary = Color(0xFFFFFFFF);
  static const Color textSecondary = Color(0xFF9E9EB0);
  static const Color textTertiary = Color(0xFF6B6B7E);

  // Accent Colors
  static const Color accentGold = Color(0xFFFFB84D);
  static const Color accentGreen = Color(0xFF4DFFB8);
  static const Color accentRed = Color(0xFFFF4D6D);

  // Border & Shadow
  static const Color borderWhite = Color(0x1AFFFFFF); // white with 10% opacity
  static const Color shadowBlack = Color(0x14000000); // black with 8% opacity
}
