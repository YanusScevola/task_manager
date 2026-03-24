import 'package:flutter/material.dart';

class AppTheme {
  static const Color background = Color(0xFF090A0C);
  static const Color panel = Color(0xFF12151A);
  static const Color panelRaised = Color(0xFF171B21);
  static const Color panelMuted = Color(0xFF0D1014);
  static const Color border = Color(0xFF21262E);
  static const Color grid = Color(0xFF1A1F27);
  static const Color textPrimary = Color(0xFFF3F4F6);
  static const Color textSecondary = Color(0xFF9FA6B2);
  static const Color accentRed = Color(0xFFE24B4B);
  static const Color accentYellow = Color(0xFFE6B655);
  static const Color accentBlue = Color(0xFF6EA8FF);
  static const Color neutralTask = Color(0xFF232A33);

  static ThemeData get darkTheme {
    final base = ThemeData.dark(useMaterial3: true);
    return base.copyWith(
      scaffoldBackgroundColor: background,
      colorScheme: base.colorScheme.copyWith(
        surface: panel,
        primary: accentBlue,
        secondary: accentYellow,
        error: accentRed,
      ),
      dialogTheme: const DialogThemeData(backgroundColor: panelRaised),
      canvasColor: background,
      cardColor: panelRaised,
      dividerColor: border,
      textTheme: base.textTheme.apply(
        bodyColor: textPrimary,
        displayColor: textPrimary,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: background,
        foregroundColor: textPrimary,
        elevation: 0,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: panelMuted,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: accentBlue),
        ),
        labelStyle: const TextStyle(color: textSecondary),
      ),
      chipTheme: base.chipTheme.copyWith(
        color: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return panelRaised;
          }
          return panelMuted;
        }),
        side: const BorderSide(color: border),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        labelStyle: const TextStyle(color: textPrimary),
      ),
    );
  }
}
