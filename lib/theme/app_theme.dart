import 'package:flutter/material.dart';

/// Brand palette supplied by the user: 0D2B52 / 1B3644 / 6EA900 / A10B2B.
class BA {
  static const navy = Color(0xFF0D2B52);
  static const slate = Color(0xFF1B3644);
  static const green = Color(0xFF6EA900);
  static const crimson = Color(0xFFA10B2B);

  // Derived tints (same hues, used for glass highlights & text on dark)
  static const greenSoft = Color(0xFFA6E04A);
  static const crimsonSoft = Color(0xFFE5566F);
  static const ink = Color(0xFF07182E);
  static const mist = Color(0xFFE8F3F6);

  static Color glassFill([double o = 0.10]) => Colors.white.withValues(alpha: o);
  static Color glassBorder([double o = 0.22]) => Colors.white.withValues(alpha: o);
  static Color textDim([double o = 0.70]) => Colors.white.withValues(alpha: o);
}

ThemeData buildTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: BA.green,
    brightness: Brightness.dark,
  ).copyWith(
    primary: BA.green,
    onPrimary: Colors.white,
    secondary: BA.greenSoft,
    error: BA.crimson,
    surface: BA.slate,
    onSurface: Colors.white,
  );

  const base = TextStyle(color: Colors.white, letterSpacing: 0.1);
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: Colors.transparent,
    canvasColor: BA.navy,
    splashFactory: InkSparkle.splashFactory,
    textTheme: const TextTheme(
      displayLarge: TextStyle(fontSize: 64, fontWeight: FontWeight.w200, color: Colors.white, height: 1.0),
      displayMedium: TextStyle(fontSize: 44, fontWeight: FontWeight.w300, color: Colors.white),
      headlineMedium: TextStyle(fontSize: 28, fontWeight: FontWeight.w600, color: Colors.white),
      titleLarge: TextStyle(fontSize: 22, fontWeight: FontWeight.w600, color: Colors.white),
      titleMedium: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: Colors.white),
      bodyLarge: TextStyle(fontSize: 16, height: 1.45, color: Colors.white),
      bodyMedium: TextStyle(fontSize: 14, height: 1.45, color: Color(0xDDFFFFFF)),
      bodySmall: TextStyle(fontSize: 12, height: 1.35, color: Color(0xAAFFFFFF)),
      labelLarge: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: Colors.white),
    ).apply(bodyColor: base.color, displayColor: base.color),
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      foregroundColor: Colors.white,
    ),
    sliderTheme: SliderThemeData(
      activeTrackColor: BA.green,
      inactiveTrackColor: Colors.white.withValues(alpha: 0.18),
      thumbColor: BA.greenSoft,
      overlayColor: BA.green.withValues(alpha: 0.18),
      trackHeight: 3,
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? BA.greenSoft : Colors.white70),
      trackColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? BA.green.withValues(alpha: 0.55) : Colors.white.withValues(alpha: 0.15)),
      trackOutlineColor: WidgetStateProperty.all(Colors.white.withValues(alpha: 0.2)),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white.withValues(alpha: 0.08),
      hintStyle: const TextStyle(color: Colors.white54),
      labelStyle: const TextStyle(color: Colors.white70),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.2)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.2)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: BA.greenSoft, width: 1.4),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: BA.navy.withValues(alpha: 0.96),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(28),
        side: BorderSide(color: Colors.white.withValues(alpha: 0.18)),
      ),
    ),
    bottomSheetTheme: const BottomSheetThemeData(backgroundColor: Colors.transparent),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: BA.slate,
      contentTextStyle: const TextStyle(color: Colors.white),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
    dividerColor: Colors.white.withValues(alpha: 0.12),
  );
}
