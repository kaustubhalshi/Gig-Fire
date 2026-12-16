import 'package:flutter/material.dart';

abstract final class AppTheme {
  static const _coral = Color(0xFFFF7F5C);
  static const _darkModeCoral = Color(0xFFFFA48C);
  static const _deepCoral = Color(0xFFA43B25);
  static const _paleCoral = Color(0xFFFFDDD4);

  static final light = _build(
    ColorScheme.fromSeed(seedColor: const Color(0xFF006B57)).copyWith(
      primary: _coral,
      onPrimary: const Color(0xFF35120A),
      primaryContainer: _paleCoral,
      onPrimaryContainer: const Color(0xFF542117),
      inversePrimary: _darkModeCoral,
      surface: const Color(0xFFF3FAF7),
      onSurface: const Color(0xFF162821),
      onSurfaceVariant: const Color(0xFF425A50),
      surfaceContainerLowest: Colors.white,
      surfaceContainerLow: const Color(0xFFEDF6F2),
      surfaceContainer: const Color(0xFFE6F1EC),
      surfaceContainerHigh: const Color(0xFFDDEBE4),
      surfaceContainerHighest: const Color(0xFFD4E4DC),
    ),
    actionForeground: _deepCoral,
  );

  static final dark = _build(
    ColorScheme.fromSeed(
      seedColor: const Color(0xFF006B57),
      brightness: Brightness.dark,
    ).copyWith(
      primary: _darkModeCoral,
      onPrimary: const Color(0xFF3B150D),
      primaryContainer: const Color(0xFF623226),
      onPrimaryContainer: const Color(0xFFFFDAD0),
      inversePrimary: _deepCoral,
      surface: const Color(0xFF111C18),
      onSurface: const Color(0xFFE5F5ED),
      onSurfaceVariant: const Color(0xFFAAC3B8),
      surfaceContainerLowest: const Color(0xFF0B1511),
      surfaceContainerLow: const Color(0xFF17241E),
      surfaceContainer: const Color(0xFF1B2B25),
      surfaceContainerHigh: const Color(0xFF24372F),
      surfaceContainerHighest: const Color(0xFF2C4238),
    ),
    actionForeground: _darkModeCoral,
  );

  static ThemeData _build(
    ColorScheme colors, {
    required Color actionForeground,
  }) {
    return ThemeData(
      useMaterial3: true,
      fontFamily: 'DM Sans',
      colorScheme: colors.copyWith(
        primaryFixed: _paleCoral,
        primaryFixedDim: _darkModeCoral,
        onPrimaryFixed: const Color(0xFF35120A),
        onPrimaryFixedVariant: const Color(0xFF623226),
      ),
      scaffoldBackgroundColor: colors.surface,
      datePickerTheme: DatePickerThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        backgroundColor: colors.surfaceContainerLowest,
      ),
      timePickerTheme: TimePickerThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        backgroundColor: colors.surfaceContainerLowest,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: colors.surface,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      cardTheme: const CardThemeData(margin: EdgeInsets.zero),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: actionForeground),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(foregroundColor: actionForeground),
      ),
      radioTheme: RadioThemeData(
        fillColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.disabled)) return null;
          return states.contains(WidgetState.selected)
              ? actionForeground
              : null;
        }),
      ),
    );
  }
}
