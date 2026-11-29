import 'package:flutter/material.dart';

/// Cybersecurity-inspired dark theme: dark navy, teal, neutrals.
/// All colours are defined here once and reused by every screen.
class AppTheme {
  AppTheme._();

  static const Color navyBackground = Color(0xFF0A1628);
  static const Color navySurface = Color(0xFF12233D);
  static const Color navySurfaceLight = Color(0xFF1A304F);
  static const Color tealPrimary = Color(0xFF14B8A6);
  static const Color tealBright = Color(0xFF2DD4BF);
  static const Color textPrimary = Color(0xFFF1F5F9);
  static const Color textMuted = Color(0xFF94A3B8);
  static const Color danger = Color(0xFFF87171);
  static const Color warning = Color(0xFFFBBF24);
  static const Color success = Color(0xFF34D399);

  static ThemeData get darkTheme {
    const colorScheme = ColorScheme.dark(
      primary: tealPrimary,
      secondary: tealBright,
      surface: navySurface,
      error: danger,
    );
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: navyBackground,
      colorScheme: colorScheme,
      primaryColor: tealPrimary,
      appBarTheme: const AppBarTheme(
        backgroundColor: navyBackground,
        foregroundColor: textPrimary,
        elevation: 0,
        centerTitle: false,
      ),
      cardTheme: CardThemeData(
        color: navySurface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: Color(0xFF1E3A5F)),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: navySurface,
        hintStyle: const TextStyle(color: textMuted),
        prefixIconColor: textMuted,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFF1E3A5F)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFF1E3A5F)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: tealPrimary),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: tealPrimary,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: tealBright),
      ),
      chipTheme: const ChipThemeData(
        backgroundColor: navySurfaceLight,
        labelStyle: TextStyle(color: textPrimary),
        side: BorderSide(color: Color(0xFF1E3A5F)),
      ),
      dividerColor: const Color(0xFF1E3A5F),
      textTheme: const TextTheme(
        bodyMedium: TextStyle(color: textPrimary),
        bodySmall: TextStyle(color: textMuted),
      ),
    );
  }
}
