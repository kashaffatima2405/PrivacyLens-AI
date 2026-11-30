/// The language used for explanations, summaries, and voice output.
///
/// The app UI itself stays in English (full UI localization is a
/// much larger job), but every summary, verdict, and spoken
/// explanation is available in all three modes:
/// - English
/// - Urdu (Urdu script — easy, everyday Urdu)
/// - Roman Urdu (Urdu written in Latin letters, for users who
///   cannot read Urdu script, and for text-to-speech on phones
///   without an installed Urdu voice)
enum ExplanationLanguage { english, urdu, romanUrdu }

extension ExplanationLanguageInfo on ExplanationLanguage {
  /// Stored value (SharedPreferences, via the voice channel).
  String get code {
    switch (this) {
      case ExplanationLanguage.english:
        return 'en';
      case ExplanationLanguage.urdu:
        return 'ur';
      case ExplanationLanguage.romanUrdu:
        return 'ur-roman';
    }
  }

  /// Short label shown in Settings.
  String get label {
    switch (this) {
      case ExplanationLanguage.english:
        return 'English';
      case ExplanationLanguage.urdu:
        return 'اردو (Urdu)';
      case ExplanationLanguage.romanUrdu:
        return 'Roman Urdu';
    }
  }

  /// Android TTS locale for this language. Roman Urdu is spoken
  /// with the English voice (there is no Roman-Urdu TTS locale);
  /// the text itself is Roman Urdu, so it still sounds right.
  String get ttsLocale {
    switch (this) {
      case ExplanationLanguage.english:
        return 'en-US';
      case ExplanationLanguage.urdu:
        return 'ur-PK';
      case ExplanationLanguage.romanUrdu:
        return 'en-US';
    }
  }

  /// Language code sent to the backend so Gemini can answer in
  /// the same language. 'en' is the default when nothing is set.
  String get apiCode => code;
}

ExplanationLanguage explanationLanguageFromCode(String? code) {
  switch (code) {
    case 'ur':
      return ExplanationLanguage.urdu;
    case 'ur-roman':
      return ExplanationLanguage.romanUrdu;
    case 'en':
    default:
      return ExplanationLanguage.english;
  }
}
