import 'package:flutter/material.dart';

/// Central color palette shared by [AppTheme] and any widget that needs a
/// color outside what `Theme.of(context)` exposes.
class AppColors {
  const AppColors._();

  static const Color primary = Color(0xFF635BFF);
  static const Color primaryDark = Color(0xFF4B44CC);
  static const Color secondary = Color(0xFF0A2540);

  static const Color success = Color(0xFF12B76A);
  static const Color warning = Color(0xFFF79009);
  static const Color error = Color(0xFFD92D20);
  static const Color info = Color(0xFF2E90FA);

  static const Color background = Color(0xFFF6F8FA);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color surfaceVariant = Color(0xFFF0F2F5);

  static const Color textPrimary = Color(0xFF0A0E17);
  static const Color textSecondary = Color(0xFF5B6472);
  static const Color textTertiary = Color(0xFF9AA2AF);

  static const Color border = Color(0xFFE1E4E9);

  static const Color darkBackground = Color(0xFF0A0E17);
  static const Color darkSurface = Color(0xFF141926);
  static const Color darkSurfaceVariant = Color(0xFF1E2433);

  static const Color darkTextPrimary = Color(0xFFF5F6F8);
  static const Color darkTextSecondary = Color(0xFFA4ABB8);

  static const Color darkBorder = Color(0xFF2A3040);
}
