// Phase 1 — Design tokens (CLAUDE.md §13)
import 'package:flutter/material.dart';

/// 手機 App 深色主題 Design Tokens
class AppColors {
  AppColors._();

  // Backgrounds
  static const Color bg = Color(0xFF0F1117);
  static const Color surface = Color(0xFF1A1D27);
  static const Color surface2 = Color(0xFF232738);

  // Borders
  static const Color border = Color(0xFF2E3347);

  // Accent / brand
  static const Color accent = Color(0xFFF59E0B); // amber
  static const Color green = Color(0xFF22C55E);
  static const Color red = Color(0xFFEF4444);
  static const Color purple = Color(0xFF8B5CF6);
  static const Color blue = Color(0xFF3B82F6);

  // Text
  static const Color text = Color(0xFFE8EAF0);
  static const Color text2 = Color(0xFF8B91A8);
  static const Color text3 = Color(0xFF555C78);

  // Category tile accent colors (border / highlight)
  static const Color shenbColor = green;
  static const Color arColor = purple;
  static const Color stairColor = accent;
  static const Color defectColor = red;

  // Transparent helpers
  static Color accentAlpha(double opacity) => accent.withValues(alpha: opacity);
  static Color greenAlpha(double opacity) => green.withValues(alpha: opacity);
  static Color redAlpha(double opacity) => red.withValues(alpha: opacity);
  static Color purpleAlpha(double opacity) => purple.withValues(alpha: opacity);
  static Color blueAlpha(double opacity) => blue.withValues(alpha: opacity);

  // ── 辦公室網頁淺色主題 ──────────────────────────────────────
  static const Color webBg = Color(0xFFF5F4F0);
  static const Color webSurface = Color(0xFFFFFFFF);
  static const Color webAccent = Color(0xFFC8531A);
  static const Color webText = Color(0xFF1A1816);

  // Web secondary tokens
  static const Color webBorder   = Color(0xFFE2E0DA);
  static const Color webText2    = Color(0xFF6B6560);
  static const Color webText3    = Color(0xFF9C9690);
  static const Color webGreen    = Color(0xFF2A7A3B);
  static const Color webGreenBg  = Color(0xFFEEF6F0);
  static const Color webYellow   = Color(0xFFB07A10);
  static const Color webYellowBg = Color(0xFFFDF6E3);
  static const Color webRed      = Color(0xFFC0392B);
  static const Color webRedBg    = Color(0xFFFDF0EE);
  static const Color webBlue     = Color(0xFF1A5FA8);
  static const Color webBlueBg   = Color(0xFFEEF3FB);
  static Color webAccentAlpha(double a) => webAccent.withValues(alpha: a);

  // Web sidebar dark
  static const Color webSidebar = Color(0xFF1A1816);
}

/// ThemeData for the light web admin
ThemeData buildWebTheme() {
  return ThemeData(
    brightness: Brightness.light,
    scaffoldBackgroundColor: AppColors.webBg,
    colorScheme: const ColorScheme.light(
      primary: AppColors.webAccent,
      secondary: AppColors.webGreen,
      surface: AppColors.webSurface,
      error: AppColors.webRed,
    ),
    cardColor: AppColors.webSurface,
    dividerColor: AppColors.webBorder,
    fontFamily: 'Noto Sans TC',
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.webSurface,
      foregroundColor: AppColors.webText,
      elevation: 0,
    ),
    textTheme: const TextTheme(
      displayLarge: TextStyle(color: AppColors.webText, fontWeight: FontWeight.w900),
      bodyLarge: TextStyle(color: AppColors.webText),
      bodyMedium: TextStyle(color: AppColors.webText2),
      bodySmall: TextStyle(color: AppColors.webText3),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: AppColors.webAccent,
        foregroundColor: Colors.white,
        textStyle: const TextStyle(fontWeight: FontWeight.w700),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 20),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.webSurface,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: AppColors.webBorder),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: AppColors.webBorder),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: AppColors.webAccent, width: 1.5),
      ),
      labelStyle: const TextStyle(color: AppColors.webText2),
      hintStyle: const TextStyle(color: AppColors.webText3),
      contentPadding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
    ),
  );
}

/// ThemeData for the dark mobile app
ThemeData buildAppTheme() {
  return ThemeData(
    brightness: Brightness.dark,
    scaffoldBackgroundColor: AppColors.bg,
    colorScheme: const ColorScheme.dark(
      primary: AppColors.accent,
      secondary: AppColors.green,
      surface: AppColors.surface,
      error: AppColors.red,
    ),
    cardColor: AppColors.surface,
    dividerColor: AppColors.border,
    fontFamily: 'Noto Sans TC',
    textTheme: const TextTheme(
      displayLarge: TextStyle(color: AppColors.text, fontWeight: FontWeight.w900),
      displayMedium: TextStyle(color: AppColors.text, fontWeight: FontWeight.w900),
      bodyLarge: TextStyle(color: AppColors.text),
      bodyMedium: TextStyle(color: AppColors.text2),
      bodySmall: TextStyle(color: AppColors.text3),
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.bg,
      foregroundColor: AppColors.text,
      elevation: 0,
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: AppColors.accent,
        foregroundColor: Colors.black,
        textStyle: const TextStyle(fontWeight: FontWeight.w900),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        padding: const EdgeInsets.symmetric(vertical: 16),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.surface2,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.accent, width: 1.5),
      ),
      labelStyle: const TextStyle(color: AppColors.text2),
      hintStyle: const TextStyle(color: AppColors.text3),
    ),
  );
}
