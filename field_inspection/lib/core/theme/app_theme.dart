import 'package:flutter/material.dart';

enum AppThemeMode { lightDashboard, darkField }

@immutable
class AppThemeTokens extends ThemeExtension<AppThemeTokens> {
  final Color canvas;
  final Color panel;
  final Color panelRaised;
  final Color stroke;
  final Color strokeStrong;
  final Color text;
  final Color textMuted;
  final Color textSubtle;
  final Color accent;
  final Color success;
  final Color warning;
  final Color danger;
  final Color info;
  final Color tableHeader;
  final Color tableCellIdle;
  final Color tableCellDone;
  final Color tableCellIssue;
  final Color tableCellActive;
  final Color actionPrimary;
  final Color actionSecondary;
  final Color actionGhost;

  const AppThemeTokens({
    required this.canvas,
    required this.panel,
    required this.panelRaised,
    required this.stroke,
    required this.strokeStrong,
    required this.text,
    required this.textMuted,
    required this.textSubtle,
    required this.accent,
    required this.success,
    required this.warning,
    required this.danger,
    required this.info,
    required this.tableHeader,
    required this.tableCellIdle,
    required this.tableCellDone,
    required this.tableCellIssue,
    required this.tableCellActive,
    required this.actionPrimary,
    required this.actionSecondary,
    required this.actionGhost,
  });

  static const light = AppThemeTokens(
    canvas: Color(0xFFF6F0E6),
    panel: Color(0xFFFFFCF7),
    panelRaised: Color(0xFFF3EBE0),
    stroke: Color(0xFFCEC3B5),
    strokeStrong: Color(0xFF5E564F),
    text: Color(0xFF1A1713),
    textMuted: Color(0xFF5F574E),
    textSubtle: Color(0xFF8F8578),
    accent: Color(0xFFC85A1E),
    success: Color(0xFF2E7D56),
    warning: Color(0xFFB97B17),
    danger: Color(0xFFB44432),
    info: Color(0xFF2F5E8A),
    tableHeader: Color(0xFFECE2D5),
    tableCellIdle: Color(0xFFFFFCF7),
    tableCellDone: Color(0xFFE6F1EA),
    tableCellIssue: Color(0xFFF8E3DE),
    tableCellActive: Color(0xFFFBE6D4),
    actionPrimary: Color(0xFFC85A1E),
    actionSecondary: Color(0xFFF3EBE0),
    actionGhost: Color(0x00000000),
  );

  static const dark = AppThemeTokens(
    canvas: Color(0xFF131517),
    panel: Color(0xFF1B1E21),
    panelRaised: Color(0xFF24292E),
    stroke: Color(0xFF3C4349),
    strokeStrong: Color(0xFFE3D7C7),
    text: Color(0xFFF4EEE6),
    textMuted: Color(0xFFC8BBAA),
    textSubtle: Color(0xFF8F8578),
    accent: Color(0xFFD97A36),
    success: Color(0xFF5CB287),
    warning: Color(0xFFDEB155),
    danger: Color(0xFFE27969),
    info: Color(0xFF73A6D6),
    tableHeader: Color(0xFF20252A),
    tableCellIdle: Color(0xFF1C2024),
    tableCellDone: Color(0xFF1E342B),
    tableCellIssue: Color(0xFF402826),
    tableCellActive: Color(0xFF463121),
    actionPrimary: Color(0xFFD97A36),
    actionSecondary: Color(0xFF24292E),
    actionGhost: Color(0x00000000),
  );

  bool get isLight => canvas.computeLuminance() > 0.5;
  Color get onAccent =>
      ThemeData.estimateBrightnessForColor(accent) == Brightness.dark
      ? Colors.white
      : Colors.black;

  @override
  AppThemeTokens copyWith({
    Color? canvas,
    Color? panel,
    Color? panelRaised,
    Color? stroke,
    Color? strokeStrong,
    Color? text,
    Color? textMuted,
    Color? textSubtle,
    Color? accent,
    Color? success,
    Color? warning,
    Color? danger,
    Color? info,
    Color? tableHeader,
    Color? tableCellIdle,
    Color? tableCellDone,
    Color? tableCellIssue,
    Color? tableCellActive,
    Color? actionPrimary,
    Color? actionSecondary,
    Color? actionGhost,
  }) {
    return AppThemeTokens(
      canvas: canvas ?? this.canvas,
      panel: panel ?? this.panel,
      panelRaised: panelRaised ?? this.panelRaised,
      stroke: stroke ?? this.stroke,
      strokeStrong: strokeStrong ?? this.strokeStrong,
      text: text ?? this.text,
      textMuted: textMuted ?? this.textMuted,
      textSubtle: textSubtle ?? this.textSubtle,
      accent: accent ?? this.accent,
      success: success ?? this.success,
      warning: warning ?? this.warning,
      danger: danger ?? this.danger,
      info: info ?? this.info,
      tableHeader: tableHeader ?? this.tableHeader,
      tableCellIdle: tableCellIdle ?? this.tableCellIdle,
      tableCellDone: tableCellDone ?? this.tableCellDone,
      tableCellIssue: tableCellIssue ?? this.tableCellIssue,
      tableCellActive: tableCellActive ?? this.tableCellActive,
      actionPrimary: actionPrimary ?? this.actionPrimary,
      actionSecondary: actionSecondary ?? this.actionSecondary,
      actionGhost: actionGhost ?? this.actionGhost,
    );
  }

  @override
  AppThemeTokens lerp(ThemeExtension<AppThemeTokens>? other, double t) {
    if (other is! AppThemeTokens) return this;
    return AppThemeTokens(
      canvas: Color.lerp(canvas, other.canvas, t)!,
      panel: Color.lerp(panel, other.panel, t)!,
      panelRaised: Color.lerp(panelRaised, other.panelRaised, t)!,
      stroke: Color.lerp(stroke, other.stroke, t)!,
      strokeStrong: Color.lerp(strokeStrong, other.strokeStrong, t)!,
      text: Color.lerp(text, other.text, t)!,
      textMuted: Color.lerp(textMuted, other.textMuted, t)!,
      textSubtle: Color.lerp(textSubtle, other.textSubtle, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      success: Color.lerp(success, other.success, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
      info: Color.lerp(info, other.info, t)!,
      tableHeader: Color.lerp(tableHeader, other.tableHeader, t)!,
      tableCellIdle: Color.lerp(tableCellIdle, other.tableCellIdle, t)!,
      tableCellDone: Color.lerp(tableCellDone, other.tableCellDone, t)!,
      tableCellIssue: Color.lerp(tableCellIssue, other.tableCellIssue, t)!,
      tableCellActive: Color.lerp(tableCellActive, other.tableCellActive, t)!,
      actionPrimary: Color.lerp(actionPrimary, other.actionPrimary, t)!,
      actionSecondary: Color.lerp(actionSecondary, other.actionSecondary, t)!,
      actionGhost: Color.lerp(actionGhost, other.actionGhost, t)!,
    );
  }
}

ThemeData buildMobileTheme(AppThemeMode mode) {
  final tokens = mode == AppThemeMode.lightDashboard
      ? AppThemeTokens.light
      : AppThemeTokens.dark;
  final brightness = mode == AppThemeMode.lightDashboard
      ? Brightness.light
      : Brightness.dark;

  final colorScheme = ColorScheme(
    brightness: brightness,
    primary: tokens.accent,
    onPrimary: tokens.onAccent,
    secondary: tokens.info,
    onSecondary: Colors.white,
    error: tokens.danger,
    onError: Colors.white,
    surface: tokens.panel,
    onSurface: tokens.text,
  );

  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    scaffoldBackgroundColor: tokens.canvas,
    canvasColor: tokens.canvas,
    colorScheme: colorScheme,
    dividerColor: tokens.stroke,
    fontFamily: 'Noto Sans TC',
    splashFactory: InkSparkle.splashFactory,
    extensions: const <ThemeExtension<dynamic>>[],
  ).copyWith(
    extensions: <ThemeExtension<dynamic>>[tokens],
    appBarTheme: AppBarTheme(
      backgroundColor: tokens.canvas,
      foregroundColor: tokens.text,
      elevation: 0,
      scrolledUnderElevation: 0,
      surfaceTintColor: Colors.transparent,
      centerTitle: false,
      titleTextStyle: TextStyle(
        color: tokens.text,
        fontSize: 18,
        fontWeight: FontWeight.w900,
      ),
      iconTheme: IconThemeData(color: tokens.text),
      actionsIconTheme: IconThemeData(color: tokens.textMuted),
    ),
    cardTheme: CardThemeData(
      color: tokens.panel,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: tokens.stroke),
      ),
      margin: EdgeInsets.zero,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: tokens.panel,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: tokens.stroke),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: tokens.panelRaised,
      isDense: true,
      labelStyle: TextStyle(color: tokens.textMuted),
      hintStyle: TextStyle(color: tokens.textSubtle),
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: tokens.stroke),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: tokens.stroke),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: tokens.accent, width: 1.2),
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        elevation: 0,
        shadowColor: Colors.transparent,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        backgroundColor: tokens.actionPrimary,
        foregroundColor: tokens.onAccent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(color: tokens.actionPrimary),
        ),
        textStyle: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        elevation: 0,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        foregroundColor: tokens.text,
        backgroundColor: tokens.actionGhost,
        side: BorderSide(color: tokens.stroke),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        textStyle: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: tokens.accent,
        textStyle: const TextStyle(fontWeight: FontWeight.w800),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: tokens.panel,
      side: BorderSide(color: tokens.stroke),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      labelStyle: TextStyle(
        color: tokens.textMuted,
        fontSize: 12,
        fontWeight: FontWeight.w700,
      ),
      selectedColor: tokens.tableCellActive,
      secondarySelectedColor: tokens.tableCellActive,
      secondaryLabelStyle: TextStyle(
        color: tokens.accent,
        fontSize: 12,
        fontWeight: FontWeight.w800,
      ),
      brightness: brightness,
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: tokens.strokeStrong,
      contentTextStyle: TextStyle(
        color: tokens.isLight ? tokens.panel : tokens.text,
        fontWeight: FontWeight.w700,
      ),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    ),
    listTileTheme: ListTileThemeData(
      iconColor: tokens.textMuted,
      textColor: tokens.text,
    ),
    textTheme: TextTheme(
      displayLarge: TextStyle(color: tokens.text, fontWeight: FontWeight.w900),
      displayMedium: TextStyle(color: tokens.text, fontWeight: FontWeight.w900),
      titleLarge: TextStyle(color: tokens.text, fontWeight: FontWeight.w900),
      titleMedium: TextStyle(color: tokens.text, fontWeight: FontWeight.w800),
      bodyLarge: TextStyle(color: tokens.text),
      bodyMedium: TextStyle(color: tokens.textMuted),
      bodySmall: TextStyle(color: tokens.textSubtle),
      labelLarge: TextStyle(color: tokens.text, fontWeight: FontWeight.w800),
      labelMedium: TextStyle(
        color: tokens.textMuted,
        fontWeight: FontWeight.w700,
      ),
      labelSmall: TextStyle(
        color: tokens.textSubtle,
        fontWeight: FontWeight.w700,
      ),
    ),
  );
}

extension AppThemeContextX on BuildContext {
  AppThemeTokens get appTheme =>
      Theme.of(this).extension<AppThemeTokens>() ?? AppThemeTokens.light;
}
