import 'package:flutter/material.dart';

/// Shared visual tokens used by the app shell and all primary social/business pages.
abstract final class GapinoPalette {
  static const Color gold = Color(0xFFD6AD55);
  static const Color brightGold = Color(0xFFFFD978);
  static const Color red = Color(0xFFC8102E);
  static const Color deepRed = Color(0xFF8B001B);
  static const Color background = Color(0xFF101012);
  static const Color panel = Color(0xFF1A1416);
  static const Color charcoal = Color(0xFF111214);
  static const Color particle = Color(0x33D6AD55);
  static const Color mutedText = Color(0xFFB7B0B2);
}

abstract final class GapinoThemeBuilder {
  static ThemeData build(Color accent) {
    final scheme = ColorScheme.fromSeed(
      seedColor: accent,
      brightness: Brightness.dark,
    ).copyWith(
      primary: accent,
      secondary: GapinoPalette.gold,
      surface: GapinoPalette.panel,
      error: const Color(0xFFE45B65),
    );
    return ThemeData(
      brightness: Brightness.dark,
      scaffoldBackgroundColor: GapinoPalette.background,
      colorScheme: scheme,
      useMaterial3: true,
      cardTheme: const CardThemeData(
        color: GapinoPalette.panel,
        elevation: 0,
        margin: EdgeInsets.zero,
      ),
      dividerTheme: const DividerThemeData(
        color: Color(0x33FFFFFF),
        thickness: 1,
        space: 1,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: GapinoPalette.charcoal,
        labelStyle: const TextStyle(color: GapinoPalette.mutedText),
        hintStyle: const TextStyle(color: GapinoPalette.mutedText),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0x33777777)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0x33777777)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: accent, width: 1.5),
        ),
      ),
      snackBarTheme: const SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: GapinoPalette.panel,
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: accent,
        selectionColor: accent.withValues(alpha: 0.28),
        selectionHandleColor: accent,
      ),
    );
  }
}
