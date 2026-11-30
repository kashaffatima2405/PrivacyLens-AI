import 'package:flutter/material.dart';

/// PrivacyLens AI — Premium Edition design system.
///
/// One source of truth for every colour, gradient, radius and
/// shadow in the app. Colours come from the Premium Edition
/// brief (midnight navy, neon cyan/turquoise, violet):
///
/// - Background #090E1B, deep surface #111827, card #151E30
/// - Neon turquoise #00F5D4, electric cyan #22A9EC
/// - Violet #9C4DFF, lavender #B69CFF
/// - Text #F8FAFC, secondary text #A5B4C8
///
/// Risk colours are never used for branding and branding
/// gradients are never used to show a risk level.
class AppTheme {
  AppTheme._();

  // ---- Premium tokens (brief §3) ----
  static const Color background = Color(0xFF090E1B);
  static const Color deepSurface = Color(0xFF111827);
  static const Color cardSurface = Color(0xFF151E30);
  static const Color cardSurfaceLight = Color(0xFF1B2740);
  static const Color neonTurquoise = Color(0xFF00F5D4);
  static const Color electricCyan = Color(0xFF22A9EC);
  static const Color violet = Color(0xFF9C4DFF);
  static const Color lavender = Color(0xFFB69CFF);
  static const Color textPrimary = Color(0xFFF8FAFC);
  static const Color textSecondary = Color(0xFFA5B4C8);
  static const Color border = Color(0xFF22304D);

  // ---- Legacy names kept for existing screens ----
  static const Color navyBackground = background;
  static const Color navySurface = cardSurface;
  static const Color navySurfaceLight = cardSurfaceLight;
  static const Color tealPrimary = electricCyan;
  static const Color tealBright = neonTurquoise;
  static const Color textMuted = textSecondary;
  static const Color textFaint = Color(0xFF7C8AA5);

  // ---- Risk colours (brief §3) ----
  static const Color riskLow = Color(0xFF22C55E);
  static const Color riskModerate = Color(0xFFFACC15);
  static const Color riskHigh = Color(0xFFF97316);
  static const Color riskCritical = Color(0xFFEF4444);
  static const Color riskUnknown = Color(0xFF94A3B8);

  static const Color danger = riskCritical;
  static const Color warning = riskModerate;
  static const Color success = riskLow;

  /// AI accent — violet marks "the AI is talking".
  static const Color aiViolet = violet;
  static const Color aiVioletSoft = Color(0xFF7C3AED);

  /// Brand gradient: electric cyan → violet. Branding only —
  /// never used to show a risk level.
  static const LinearGradient brandGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: <Color>[electricCyan, violet],
  );

  /// Soft vertical gradient for hero cards.
  static const LinearGradient heroGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: <Color>[Color(0xFF12263F), Color(0xFF0B1226)],
  );

  static const LinearGradient aiGradient = brandGradient;

  /// Glassmorphism card: restrained transparency, thin bright
  /// border, soft shadow. Used for hero cards and the floating
  /// navigation bar.
  static BoxDecoration glassDecoration({double radius = 20}) =>
      BoxDecoration(
        color: cardSurface.withValues(alpha: 0.82),
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: border.withValues(alpha: 0.7)),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.45),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      );

  static BoxDecoration cardDecoration({Color? borderColor}) =>
      BoxDecoration(
        color: cardSurface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: borderColor ?? border),
      );

  /// Gradient border wrapper: paint a gradient behind a card
  /// with a 1.5 px inset so the border itself is the gradient.
  static BoxDecoration gradientBorderDecoration({
    double radius = 18,
    double borderWidth = 1.5,
  }) => BoxDecoration(
    gradient: brandGradient,
    borderRadius: BorderRadius.circular(radius),
    boxShadow: <BoxShadow>[
      BoxShadow(
        color: violet.withValues(alpha: 0.25),
        blurRadius: 16,
        offset: const Offset(0, 6),
      ),
    ],
  );

  static Color colorForLevel(String level) {
    switch (level.toLowerCase()) {
      case 'low':
        return riskLow;
      case 'moderate':
        return riskModerate;
      case 'high':
        return riskHigh;
      case 'critical':
        return riskCritical;
      default:
        return riskUnknown;
    }
  }

  static ThemeData get darkTheme {
    const colorScheme = ColorScheme.dark(
      primary: electricCyan,
      secondary: neonTurquoise,
      tertiary: violet,
      surface: cardSurface,
      error: riskCritical,
    );
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: background,
      colorScheme: colorScheme,
      primaryColor: electricCyan,
      fontFamily: null,
      appBarTheme: const AppBarTheme(
        backgroundColor: background,
        foregroundColor: textPrimary,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: textPrimary,
          fontSize: 20,
          fontWeight: FontWeight.bold,
        ),
      ),
      cardTheme: CardThemeData(
        color: cardSurface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: border),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: cardSurface,
        hintStyle: const TextStyle(color: textFaint),
        prefixIconColor: textSecondary,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: electricCyan, width: 2),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: electricCyan,
          foregroundColor: Colors.white,
          minimumSize: const Size(0, 48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: neonTurquoise,
          minimumSize: const Size(0, 48),
          side: const BorderSide(color: electricCyan),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: neonTurquoise),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (states) =>
              states.contains(WidgetState.selected)
                  ? Colors.white
                  : textSecondary,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (states) =>
              states.contains(WidgetState.selected)
                  ? electricCyan
                  : cardSurfaceLight,
        ),
      ),
      bottomNavigationBarTheme: const BottomNavigationBarThemeData(
        backgroundColor: cardSurface,
        selectedItemColor: neonTurquoise,
        unselectedItemColor: textSecondary,
        selectedLabelStyle: TextStyle(fontWeight: FontWeight.w600),
        type: BottomNavigationBarType.fixed,
      ),
      chipTheme: const ChipThemeData(
        backgroundColor: cardSurfaceLight,
        labelStyle: TextStyle(color: textPrimary),
        side: BorderSide(color: border),
      ),
      dialogTheme: const DialogThemeData(
        backgroundColor: cardSurface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(20)),
        ),
      ),
      expansionTileTheme: const ExpansionTileThemeData(
        iconColor: neonTurquoise,
        textColor: textPrimary,
      ),
      dividerColor: border,
      textTheme: const TextTheme(
        headlineSmall: TextStyle(
          color: textPrimary,
          fontWeight: FontWeight.bold,
        ),
        titleLarge: TextStyle(color: textPrimary, fontWeight: FontWeight.bold),
        titleMedium: TextStyle(
          color: textPrimary,
          fontWeight: FontWeight.w600,
        ),
        bodyLarge: TextStyle(color: textPrimary, fontSize: 16),
        bodyMedium: TextStyle(color: textPrimary, fontSize: 15),
        bodySmall: TextStyle(color: textSecondary, fontSize: 13),
      ),
    );
  }

  /// Optional light theme (brief §1): light lavender surfaces,
  /// violet primary, cyan accent. Same tokens, light values.
  static ThemeData get lightTheme {
    const lightBackground = Color(0xFFF4F1FF);
    const lightSurface = Color(0xFFFFFFFF);
    const lightCard = Color(0xFFEDE8FF);
    const lightText = Color(0xFF1B1440);
    const lightSecondary = Color(0xFF5B5470);
    const lightBorder = Color(0xFFD9D0F5);
    const colorScheme = ColorScheme.light(
      primary: violet,
      secondary: electricCyan,
      tertiary: lavender,
      surface: lightSurface,
      error: riskCritical,
    );
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      scaffoldBackgroundColor: lightBackground,
      colorScheme: colorScheme,
      primaryColor: violet,
      appBarTheme: const AppBarTheme(
        backgroundColor: lightBackground,
        foregroundColor: lightText,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: lightText,
          fontSize: 20,
          fontWeight: FontWeight.bold,
        ),
      ),
      cardTheme: CardThemeData(
        color: lightSurface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: lightBorder),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: lightSurface,
        hintStyle: const TextStyle(color: lightSecondary),
        prefixIconColor: lightSecondary,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: lightBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: lightBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: violet, width: 2),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: violet,
          foregroundColor: Colors.white,
          minimumSize: const Size(0, 48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: violet,
          minimumSize: const Size(0, 48),
          side: const BorderSide(color: violet),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: violet),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (states) =>
              states.contains(WidgetState.selected)
                  ? Colors.white
                  : lightSecondary,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (states) =>
              states.contains(WidgetState.selected)
                  ? violet
                  : lightCard,
        ),
      ),
      chipTheme: const ChipThemeData(
        backgroundColor: lightCard,
        labelStyle: TextStyle(color: lightText),
        side: BorderSide(color: lightBorder),
      ),
      dialogTheme: const DialogThemeData(
        backgroundColor: lightSurface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(20)),
        ),
      ),
      expansionTileTheme: const ExpansionTileThemeData(
        iconColor: violet,
        textColor: lightText,
      ),
      dividerColor: lightBorder,
      textTheme: const TextTheme(
        headlineSmall: TextStyle(
          color: lightText,
          fontWeight: FontWeight.bold,
        ),
        titleLarge: TextStyle(color: lightText, fontWeight: FontWeight.bold),
        titleMedium: TextStyle(color: lightText, fontWeight: FontWeight.w600),
        bodyLarge: TextStyle(color: lightText, fontSize: 16),
        bodyMedium: TextStyle(color: lightText, fontSize: 15),
        bodySmall: TextStyle(color: lightSecondary, fontSize: 13),
      ),
    );
  }
}
