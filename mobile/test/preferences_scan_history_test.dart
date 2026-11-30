import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:privacylens/core/l10n/explanation_language.dart';
import 'package:privacylens/core/utils/permission_categorizer.dart';
import 'package:privacylens/core/utils/risk_scorer.dart';
import 'package:privacylens/data/models/scan_record.dart';
import 'package:privacylens/data/services/preferences_service.dart';
import 'package:privacylens/data/services/scan_history_service.dart';

/// Tests the Phase 8 preferences + scan-history services with a
/// mocked voice channel (an in-memory key/value store). No device
/// or native plugin is needed.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const voiceChannelName = 'com.privacylens/voice';
  late MethodChannel voiceChannel;
  late Map<String, String> store;

  setUp(() {
    store = <String, String>{};
    voiceChannel = const MethodChannel(voiceChannelName);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(voiceChannel, (call) async {
          switch (call.method) {
            case 'getPreference':
              return store[call.arguments['key'] as String];
            case 'setPreference':
              store[call.arguments['key'] as String] =
                  call.arguments['value'] as String;
              return true;
            default:
              return null;
          }
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(voiceChannel, null);
  });

  group('PreferencesService', () {
    test('language defaults to English and round-trips', () async {
      final prefs = PreferencesService();
      expect(await prefs.getLanguage(), ExplanationLanguage.english);
      await prefs.setLanguage(ExplanationLanguage.urdu);
      expect(await prefs.getLanguage(), ExplanationLanguage.urdu);
      expect(store[PreferencesService.keyLanguage], 'ur');
      await prefs.setLanguage(ExplanationLanguage.romanUrdu);
      expect(await prefs.getLanguage(), ExplanationLanguage.romanUrdu);
    });

    test('voice output defaults on, voice commands default off', () async {
      final prefs = PreferencesService();
      expect(await prefs.isVoiceEnabled(), isTrue);
      expect(await prefs.isVoiceCommandsEnabled(), isFalse);
      await prefs.setVoiceCommandsEnabled(true);
      expect(await prefs.isVoiceCommandsEnabled(), isTrue);
      await prefs.setVoiceEnabled(false);
      expect(await prefs.isVoiceEnabled(), isFalse);
    });
  });

  group('ScanHistoryService', () {
    ScanRecord record(String name, int score) => ScanRecord(
      appName: name,
      packageName: 'com.example.${name.toLowerCase()}',
      score: score,
      level: riskLevelForScore(score),
      grantedSensitiveCategories: const [PermissionCategory.camera],
      policyAvailable: true,
      scannedAt: DateTime(2026, 11, 30),
    );

    test('records are stored and read back in order', () async {
      final service = ScanHistoryService();
      expect(await service.getRecords(), isEmpty);
      await service.recordScan(record('Alpha', 10));
      await service.recordScan(record('Beta', 60));
      final records = await service.getRecords();
      expect(records.length, 2);
      expect(records.first.appName, 'Beta'); // Newest first.
      expect(records.last.appName, 'Alpha');
    });

    test(
      're-scanning the same app keeps both entries for before/after',
      () async {
        // Premium Edition: re-scans are kept so Privacy
        // Transformation can compare the old score with the new one.
        final service = ScanHistoryService();
        await service.recordScan(record('Alpha', 10));
        await service.recordScan(record('Alpha', 55));
        final records = await service.getRecords();
        expect(records.length, 2);
        expect(records.first.score, 55);
        expect(records.last.score, 10);
      },
    );

    test('history is capped at 50 records', () async {
      final service = ScanHistoryService();
      for (var i = 0; i < 55; i++) {
        await service.recordScan(record('App$i', i));
      }
      final records = await service.getRecords();
      expect(records.length, ScanHistoryService.maxRecords);
      expect(ScanHistoryService.maxRecords, 50);
      expect(records.first.appName, 'App54');
    });

    test('corrupt stored JSON reads as empty, never crashes', () async {
      store[PreferencesService.keyAppScanHistory] = 'not json at all';
      final service = ScanHistoryService();
      expect(await service.getRecords(), isEmpty);
    });

    test('clear empties the history', () async {
      final service = ScanHistoryService();
      await service.recordScan(record('Alpha', 10));
      await service.clear();
      expect(await service.getRecords(), isEmpty);
    });
  });
}
