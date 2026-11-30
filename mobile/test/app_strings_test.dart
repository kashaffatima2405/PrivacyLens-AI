import 'package:flutter_test/flutter_test.dart';
import 'package:privacylens/core/l10n/app_strings.dart';
import 'package:privacylens/core/l10n/explanation_language.dart';

/// Every localized key must exist in all three languages and be
/// non-empty. A missing translation fails the build instead of
/// showing English silently in a Urdu summary.
void main() {
  test('every key has English, Urdu, and Roman Urdu', () {
    for (final key in AppStrings.keys) {
      for (final language in ExplanationLanguage.values) {
        final value = AppStrings.get(key, language);
        expect(
          value,
          isNotEmpty,
          reason: 'key "$key" is empty for $language',
        );
        expect(
          value,
          isNot(key),
          reason: 'key "$key" has no translation for $language',
        );
      }
    }
  });

  test('unknown keys fall back to the key itself, never crash', () {
    expect(
      AppStrings.get('no_such_key', ExplanationLanguage.urdu),
      'no_such_key',
    );
  });

  test('risk levels differ across languages', () {
    expect(
      AppStrings.get('riskHigh', ExplanationLanguage.english),
      'High',
    );
    expect(
      AppStrings.get('riskHigh', ExplanationLanguage.urdu),
      'زیادہ',
    );
    expect(
      AppStrings.get('riskHigh', ExplanationLanguage.romanUrdu),
      'Zyada',
    );
  });
}
