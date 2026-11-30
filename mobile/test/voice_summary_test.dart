import 'package:flutter_test/flutter_test.dart';
import 'package:privacylens/core/l10n/explanation_language.dart';
import 'package:privacylens/core/utils/permission_categorizer.dart';
import 'package:privacylens/core/utils/risk_scorer.dart';
import 'package:privacylens/core/utils/voice_summary.dart';

/// Tests the Phase 8 voice summaries: concise, localized, and
/// honest — never a hacking probability, never a claim about who
/// granted a permission.
void main() {
  group('buildVoiceSummary', () {
    test('English summary names the level, score, and categories', () {
      final text = buildVoiceSummary(
        appName: 'Snapchat',
        score: 62,
        level: RiskLevel.high,
        grantedSensitiveCategories: const [
          PermissionCategory.camera,
          PermissionCategory.contacts,
        ],
        policyAvailable: true,
        policyExplainsSensitive: false,
        language: ExplanationLanguage.english,
      );
      expect(text, contains('Snapchat'));
      expect(text, contains('62 out of 100'));
      expect(text, contains('High'));
      expect(text, contains('Camera'));
      expect(text, contains('Contacts'));
      expect(text, contains('does not clearly explain'));
      expect(text, contains('reviewing the permissions'));
      expect(text, isNot(contains('hack')));
      expect(text, isNot(contains('you granted')));
    });

    test('Urdu summary is in Urdu script', () {
      final text = buildVoiceSummary(
        appName: 'Snapchat',
        score: 62,
        level: RiskLevel.high,
        grantedSensitiveCategories: const [PermissionCategory.location],
        policyAvailable: false,
        policyExplainsSensitive: false,
        language: ExplanationLanguage.urdu,
      );
      expect(text, contains('زیادہ'));
      expect(text, contains('100 میں سے 62'));
      expect(text, contains('مقام'));
      expect(text, contains('پالیسی نہیں ملی'));
    });

    test('Roman Urdu summary uses Latin letters', () {
      final text = buildVoiceSummary(
        appName: 'Snapchat',
        score: 15,
        level: RiskLevel.low,
        grantedSensitiveCategories: const [],
        policyAvailable: true,
        policyExplainsSensitive: true,
        language: ExplanationLanguage.romanUrdu,
      );
      expect(text, contains('Kam'));
      expect(text, contains('100 mein se 15'));
      expect(text, contains('koi sensitive permission nahi'));
      expect(text, contains('Fori koi karwai zaroori nahi'));
    });

    test('no sensitive permissions reads cleanly', () {
      final text = buildVoiceSummary(
        appName: 'Calculator',
        score: 0,
        level: RiskLevel.low,
        grantedSensitiveCategories: const [],
        policyAvailable: false,
        policyExplainsSensitive: false,
        language: ExplanationLanguage.english,
      );
      expect(text, contains('no sensitive permissions'));
      expect(text, contains('No privacy policy could be found'));
    });

    test('detailed version adds one line per category (max 3)', () {
      final text = buildVoiceSummary(
        appName: 'TestApp',
        score: 50,
        level: RiskLevel.high,
        grantedSensitiveCategories: const [
          PermissionCategory.camera,
          PermissionCategory.microphone,
          PermissionCategory.location,
          PermissionCategory.contacts,
        ],
        policyAvailable: true,
        policyExplainsSensitive: true,
        language: ExplanationLanguage.english,
        detailed: true,
      );
      expect(text, contains('Camera:'));
      expect(text, contains('Microphone:'));
      expect(text, contains('Location:'));
      expect(text, isNot(contains('Contacts:')));
    });
  });

  group('buildOverviewVoiceSummary', () {
    test('empty history invites the user to check an app', () {
      final text = buildOverviewVoiceSummary(
        totalApps: 422,
        scannedCount: 0,
        averageScore: 0,
        needsAttentionCount: 0,
        language: ExplanationLanguage.english,
      );
      expect(text, contains('422 apps'));
      expect(text, contains('No app has been checked yet'));
    });

    test('overview reports the average and attention count', () {
      final text = buildOverviewVoiceSummary(
        totalApps: 422,
        scannedCount: 4,
        averageScore: 30,
        needsAttentionCount: 1,
        language: ExplanationLanguage.english,
      );
      expect(text, contains('4 apps checked'));
      expect(text, contains('Moderate'));
      expect(text, contains('1 apps need attention'));
    });

    test('overview works in Urdu', () {
      final text = buildOverviewVoiceSummary(
        totalApps: 100,
        scannedCount: 2,
        averageScore: 10,
        needsAttentionCount: 0,
        language: ExplanationLanguage.urdu,
      );
      expect(text, contains('2 ایپس چیک ہو چکی ہیں'));
      expect(text, contains('کم'));
    });
  });
}
