import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:privacylens/core/l10n/app_language.dart';
import 'package:privacylens/core/l10n/app_strings.dart';
import 'package:privacylens/core/utils/insights.dart';
import 'package:privacylens/core/utils/permission_categorizer.dart';
import 'package:privacylens/core/utils/radar_layout.dart';
import 'package:privacylens/core/utils/risk_scorer.dart';
import 'package:privacylens/core/utils/transformation.dart';
import 'package:privacylens/core/utils/voice_commands.dart';
import 'package:privacylens/core/utils/xray_status.dart';
import 'package:privacylens/data/models/app_permission.dart';
import 'package:privacylens/data/models/scan_record.dart';

/// Premium Edition tests for the pure logic behind Radar, X-Ray,
/// Privacy Transformation, named-app voice commands, multilingual
/// UI direction, and Insights aggregation. No device needed.
void main() {
  ScanRecord record(
    String name,
    int score, {
    DateTime? at,
    List<PermissionCategory> categories = const [PermissionCategory.camera],
    bool policyAvailable = true,
  }) => ScanRecord(
    appName: name,
    packageName: 'com.example.${name.toLowerCase()}',
    score: score,
    level: riskLevelForScore(score),
    grantedSensitiveCategories: categories,
    policyAvailable: policyAvailable,
    scannedAt: at ?? DateTime(2026, 11, 30, 12),
  );

  group('Privacy Radar layout', () {
    test('empty history lays out no nodes', () {
      final layout = layoutRadar(const []);
      expect(layout.nodes, isEmpty);
      expect(layout.totalScanned, 0);
      expect(layout.overflowCount, 0);
    });

    test('nodes sit in their level band, never fabricated', () {
      final layout = layoutRadar([
        record('CriticalApp', 90),
        record('HighApp', 70),
        record('ModerateApp', 45),
        record('LowApp', 10),
      ]);
      expect(layout.nodes.length, 4);
      expect(layout.totalScanned, 4);
      for (final node in layout.nodes) {
        final band = radarBandForLevel(node.level);
        final distance = math.sqrt(
          math.pow(node.x - 0.5, 2) + math.pow(node.y - 0.5, 2),
        );
        expect(
          distance,
          greaterThanOrEqualTo(band.inner),
          reason: '${node.appName} inside its band',
        );
        expect(
          distance,
          lessThanOrEqualTo(band.outer),
          reason: '${node.appName} inside its band',
        );
      }
      // Critical is nearest the centre, low is outermost.
      final critical = layout.nodes.firstWhere(
        (n) => n.appName == 'CriticalApp',
      );
      final low = layout.nodes.firstWhere((n) => n.appName == 'LowApp');
      double dist(RadarNode n) => math.sqrt(
        math.pow(n.x - 0.5, 2) + math.pow(n.y - 0.5, 2),
      );
      expect(dist(critical), lessThan(dist(low)));
    });

    test('a re-scan replaces the old node (latest wins)', () {
      final layout = layoutRadar([
        record('Alpha', 80, at: DateTime(2026, 11, 29)),
        record('Alpha', 20, at: DateTime(2026, 11, 30)),
      ]);
      expect(layout.nodes.length, 1);
      expect(layout.totalScanned, 1);
      expect(layout.nodes.single.score, 20);
      expect(layout.nodes.single.level, RiskLevel.low);
    });

    test('large inventories are capped and the overflow is counted', () {
      final records = List<ScanRecord>.generate(
        75,
        (i) => record('App$i', i % 100),
      );
      final layout = layoutRadar(records, maxNodes: 60);
      expect(layout.nodes.length, 60);
      expect(layout.totalScanned, 75);
      expect(layout.overflowCount, 15);
      // No two nodes share a position.
      final positions =
          layout.nodes.map((n) => '${n.x},${n.y}').toSet();
      expect(positions.length, layout.nodes.length);
    });
  });

  group('Privacy X-Ray statuses', () {
    AppPermission perm(String name, bool granted) => AppPermission(
      name: name,
      granted: granted,
      protectionLevel: 'dangerous',
    );

    test('granted, denied and mixed are distinguished', () {
      final nodes = buildXRayNodes([
        perm('android.permission.CAMERA', true),
        perm('android.permission.ACCESS_FINE_LOCATION', false),
        perm('android.permission.RECORD_AUDIO', true),
        perm('android.permission.CALL_PHONE', false),
      ]);
      expect(nodes.length, xRayCategories.length);
      XRayNode nodeFor(PermissionCategory c) {
        return nodes.firstWhere((n) => n.category == c);
      }
      expect(nodeFor(PermissionCategory.camera).status, XRayStatus.allowed);
      expect(
        nodeFor(PermissionCategory.location).status,
        XRayStatus.denied,
      );
      expect(
        nodeFor(PermissionCategory.microphone).status,
        XRayStatus.allowed,
      );
      expect(nodeFor(PermissionCategory.phone).status, XRayStatus.denied);
    });

    test('mixed when some permissions in a category are granted', () {
      final nodes = buildXRayNodes([
        perm('android.permission.ACCESS_FINE_LOCATION', true),
        perm('android.permission.ACCESS_COARSE_LOCATION', false),
      ]);
      final node = nodes.firstWhere(
        (n) => n.category == PermissionCategory.location,
      );
      expect(node.status, XRayStatus.mixed);
      expect(node.grantedCount, 1);
      expect(node.requestedCount, 2);
    });

    test('foreground-service capabilities never appear as data access', () {
      final nodes = buildXRayNodes([
        perm('android.permission.FOREGROUND_SERVICE_MICROPHONE', true),
        perm('android.permission.FOREGROUND_SERVICE_LOCATION', true),
        perm('android.permission.CAMERA', true),
      ]);
      for (final node in nodes) {
        expect(
          node.permissionNames,
          isNot(
            contains('android.permission.FOREGROUND_SERVICE_MICROPHONE'),
          ),
        );
        expect(
          node.permissionNames,
          isNot(
            contains('android.permission.FOREGROUND_SERVICE_LOCATION'),
          ),
        );
      }
      // Only the real camera permission is counted anywhere.
      final allNames = nodes.expand((n) => n.permissionNames).toList();
      expect(allNames, ['android.permission.CAMERA']);
    });

    test('no inspection data means every node is unknown', () {
      final nodes = buildXRayNodes(const [], hasData: false);
      expect(
        nodes.every((n) => n.status == XRayStatus.unknown),
        isTrue,
      );
    });

    test('no requested permissions means not requested, not denied', () {
      final nodes = buildXRayNodes(const []);
      expect(
        nodes.every((n) => n.status == XRayStatus.notRequested),
        isTrue,
      );
    });
  });

  group('Privacy Transformation', () {
    test('improvement only when the score actually drops', () {
      final before = record(
        'Alpha',
        68,
        at: DateTime(2026, 11, 29),
        categories: const [
          PermissionCategory.camera,
          PermissionCategory.location,
        ],
      );
      final after = record(
        'Alpha',
        35,
        at: DateTime(2026, 11, 30),
        categories: const [PermissionCategory.location],
      );
      final result = compareScans(previous: before, current: after);
      expect(result, isNotNull);
      expect(result!.improved, isTrue);
      expect(result.delta, 33);
      expect(
        result.categoriesRemoved,
        contains(PermissionCategory.camera),
      );
      expect(
        result.remainingConcerns,
        contains(PermissionCategory.location),
      );
    });

    test('a worse score is never shown as an improvement', () {
      final result = compareScans(
        previous: record('Alpha', 20, at: DateTime(2026, 11, 29)),
        current: record('Alpha', 55, at: DateTime(2026, 11, 30)),
      );
      expect(result, isNotNull);
      expect(result!.improved, isFalse);
      expect(result.delta, -35);
    });

    test('null when the package differs or the scan is not newer', () {
      expect(
        compareScans(
          previous: record('Alpha', 60, at: DateTime(2026, 11, 29)),
          current: record('Beta', 10, at: DateTime(2026, 11, 30)),
        ),
        isNull,
      );
      expect(
        compareScans(
          previous: record('Alpha', 60, at: DateTime(2026, 11, 30)),
          current: record('Alpha', 10, at: DateTime(2026, 11, 30)),
        ),
        isNull,
      );
    });

    test('recent improvements list only genuine improvements', () {
      final results = recentImprovements([
        record('Alpha', 68, at: DateTime(2026, 11, 29)),
        record('Alpha', 35, at: DateTime(2026, 11, 30)),
        record('Beta', 20, at: DateTime(2026, 11, 29)),
        record('Beta', 55, at: DateTime(2026, 11, 30)),
        record('Gamma', 40, at: DateTime(2026, 11, 30)),
      ]);
      expect(results.length, 1);
      expect(results.single.before.appName, 'Alpha');
    });
  });

  group('Named-app voice commands', () {
    test('"Scan Snapchat" names the app, never guesses', () {
      final parsed = parseVoiceCommandRich('Scan Snapchat');
      expect(parsed.command, VoiceCommand.scanNamedApp);
      expect(parsed.appQuery, 'snapchat');
    });

    test('"Check WhatsApp" names the app', () {
      final parsed = parseVoiceCommandRich('Check WhatsApp');
      expect(parsed.command, VoiceCommand.scanNamedApp);
      expect(parsed.appQuery, 'whatsapp');
    });

    test('"Tell me in Urdu" is a language switch, not an app name', () {
      final parsed = parseVoiceCommandRich('Tell me in Urdu');
      expect(parsed.command, VoiceCommand.explainUrdu);
      expect(parsed.appQuery, isEmpty);
    });

    test('"Stop speaking" and "Show apps needing attention" parse', () {
      expect(
        parseVoiceCommandRich('Stop speaking').command,
        VoiceCommand.stopSpeaking,
      );
      expect(
        parseVoiceCommandRich('Show apps needing attention').command,
        VoiceCommand.showNeedsAttention,
      );
      expect(
        parseVoiceCommandRich('Explain my privacy report').command,
        VoiceCommand.explainReport,
      );
      expect(
        parseVoiceCommandRich('Open document scanner').command,
        VoiceCommand.openScanner,
      );
    });

    test('plain "scan this app" has no app query', () {
      final parsed = parseVoiceCommandRich('Scan this app');
      expect(parsed.command, VoiceCommand.scanThisApp);
      expect(parsed.appQuery, isEmpty);
    });
  });

  group('Multilingual UI direction', () {
    test('Urdu is right-to-left, English and Roman Urdu are not', () {
      expect(AppLanguage.urdu.isRtl, isTrue);
      expect(AppLanguage.english.isRtl, isFalse);
      expect(AppLanguage.romanUrdu.isRtl, isFalse);
    });

    test('language codes round-trip', () {
      for (final language in AppLanguage.values) {
        expect(appLanguageFromCode(language.code), language);
      }
      expect(appLanguageFromCode('xx'), AppLanguage.english);
      expect(appLanguageFromCode(null), AppLanguage.english);
    });

    test('navigation labels exist in all three languages', () {
      for (final key in <String>[
        'navHome',
        'navApps',
        'navScan',
        'navInsights',
        'navSettings',
      ]) {
        for (final language in AppLanguage.values) {
          expect(AppStrings.ui(key, language), isNotEmpty);
          expect(AppStrings.ui(key, language), isNot(key));
        }
      }
    });
  });

  group('Insights aggregation', () {
    test('a re-scan counts once (latest per app)', () {
      final summary = summarizeScans([
        record('Alpha', 80, at: DateTime(2026, 11, 29)),
        record('Alpha', 20, at: DateTime(2026, 11, 30)),
        record('Beta', 60, at: DateTime(2026, 11, 30)),
      ]);
      expect(summary.totalScanned, 2);
    });
  });
}
