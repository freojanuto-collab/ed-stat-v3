import 'package:flutter/material.dart';

class ClinicalColors {
  // Minimalist, Eye-Friendly Clinical Palette (Soft Paper & Slate + Muted Semantic Accents)
  static const Color emergencyRed = Color(0xFFB91C1C); // Muted clinical crimson
  static const Color normalGreen = Color(0xFF15803D);  // Muted clinical forest green

  static const Color inkPrimary = Color(0xFF1E293B);   // Soft charcoal ink
  static const Color inkSecondary = Color(0xFF64748B); // Muted slate secondary text

  static const Color paperBg = Color(0xFFF7F7F5);      // Warm off-white paper canvas
  static const Color cardWhite = Color(0xFFFFFFFF);    // Clean surface card
  static const Color subtleBorder = Color(0xFFE2E8F0); // Hairline border

  // Night-Shift Dark Mode (Low-glare warm charcoal)
  static const Color nightBg = Color(0xFF121417);
  static const Color nightCard = Color(0xFF1B1E23);
  static const Color nightBorder = Color(0xFF2C313A);
}

class AppTheme {
  static ThemeData lightTheme = ThemeData(
    useMaterial3: true,
    brightness: Brightness.light,
    scaffoldBackgroundColor: ClinicalColors.paperBg,
    colorScheme: const ColorScheme.light(
      primary: ClinicalColors.inkPrimary,
      secondary: ClinicalColors.normalGreen,
      error: ClinicalColors.emergencyRed,
      surface: ClinicalColors.cardWhite,
      onSurface: ClinicalColors.inkPrimary,
      onPrimary: Colors.white,
    ),
    textTheme: const TextTheme(
      titleLarge: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, letterSpacing: -0.2, color: ClinicalColors.inkPrimary),
      titleMedium: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: ClinicalColors.inkPrimary),
      bodyMedium: TextStyle(fontSize: 13.5, height: 1.45, color: ClinicalColors.inkPrimary),
      bodySmall: TextStyle(fontSize: 12, height: 1.4, color: ClinicalColors.inkSecondary),
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: ClinicalColors.cardWhite,
      foregroundColor: ClinicalColors.inkPrimary,
      elevation: 0,
      scrolledUnderElevation: 1,
      surfaceTintColor: Colors.transparent,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: ClinicalColors.paperBg,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: ClinicalColors.subtleBorder),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: ClinicalColors.subtleBorder),
      ),
    ),
    cardTheme: CardThemeData(
      color: ClinicalColors.cardWhite,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: ClinicalColors.subtleBorder, width: 1),
      ),
    ),
  );

  static ThemeData darkTheme = ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    scaffoldBackgroundColor: ClinicalColors.nightBg,
    colorScheme: const ColorScheme.dark(
      primary: Color(0xFFE2E8F0),
      secondary: Color(0xFF4ADE80),
      error: Color(0xFFF87171),
      surface: ClinicalColors.nightCard,
      onSurface: Color(0xFFF1F5F9),
      onPrimary: ClinicalColors.nightBg,
    ),
    textTheme: const TextTheme(
      titleLarge: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, letterSpacing: -0.2, color: Color(0xFFF1F5F9)),
      titleMedium: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: Color(0xFFF1F5F9)),
      bodyMedium: TextStyle(fontSize: 13.5, height: 1.45, color: Color(0xFFE2E8F0)),
      bodySmall: TextStyle(fontSize: 12, height: 1.4, color: Color(0xFF94A3B8)),
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: ClinicalColors.nightCard,
      foregroundColor: Color(0xFFF1F5F9),
      elevation: 0,
      surfaceTintColor: Colors.transparent,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: ClinicalColors.nightBg,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: ClinicalColors.nightBorder),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: ClinicalColors.nightBorder),
      ),
    ),
    cardTheme: CardThemeData(
      color: ClinicalColors.nightCard,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: ClinicalColors.nightBorder, width: 1),
      ),
    ),
  );
}
