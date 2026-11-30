import 'package:flutter/material.dart';

import 'explanation_language.dart';

/// The app's language mode. One control drives both the UI
/// language and the explanation/voice language, so they never
/// disagree:
///
/// - English: UI in English, explanations in English.
/// - اردو (Urdu): UI in Urdu (right-to-left), explanations in
///   Urdu script.
/// - Roman Urdu: UI stays in English (Latin script), explanations
///   and voice in Roman Urdu.
enum AppLanguage { english, urdu, romanUrdu }

extension AppLanguageInfo on AppLanguage {
  String get code {
    switch (this) {
      case AppLanguage.english:
        return 'en';
      case AppLanguage.urdu:
        return 'ur';
      case AppLanguage.romanUrdu:
        return 'ur-roman';
    }
  }

  String get label {
    switch (this) {
      case AppLanguage.english:
        return 'English';
      case AppLanguage.urdu:
        return 'اردو (Urdu)';
      case AppLanguage.romanUrdu:
        return 'Roman Urdu';
    }
  }

  /// The explanation/voice language that matches this mode.
  ExplanationLanguage get explanation {
    switch (this) {
      case AppLanguage.english:
        return ExplanationLanguage.english;
      case AppLanguage.urdu:
        return ExplanationLanguage.urdu;
      case AppLanguage.romanUrdu:
        return ExplanationLanguage.romanUrdu;
    }
  }

  /// True when the primary UI should lay out right-to-left.
  bool get isRtl => this == AppLanguage.urdu;

  TextDirection get textDirection =>
      isRtl ? TextDirection.rtl : TextDirection.ltr;
}

AppLanguage appLanguageFromCode(String? code) {
  switch (code) {
    case 'ur':
      return AppLanguage.urdu;
    case 'ur-roman':
      return AppLanguage.romanUrdu;
    case 'en':
    default:
      return AppLanguage.english;
  }
}

/// Global notifiers so Settings, the Home language switch, and
/// the assistant panel all change the same language and theme
/// without prop-drilling. [PrivacyLensApp] listens to both and
/// rebuilds the MaterialApp; the values are persisted in
/// SharedPreferences by the caller.
final ValueNotifier<AppLanguage> appLanguageNotifier =
    ValueNotifier<AppLanguage>(AppLanguage.english);

final ValueNotifier<ThemeMode> appThemeModeNotifier =
    ValueNotifier<ThemeMode>(ThemeMode.dark);
