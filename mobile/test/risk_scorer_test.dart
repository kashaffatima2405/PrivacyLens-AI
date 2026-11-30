import 'package:flutter_test/flutter_test.dart';
import 'package:privacylens/core/utils/risk_scorer.dart';
import 'package:privacylens/data/models/app_permission.dart';
import 'package:privacylens/data/models/permission_result.dart';

AppPermission perm(
  String name, {
  bool granted = true,
  String protection = 'dangerous',
}) => AppPermission(
  name: name,
  granted: granted,
  protectionLevel: protection,
);

void main() {
  group('risk scorer (mirrors backend/app/risk/scorer.py)', () {
    test('location only is 15 and Low, grey without a policy', () {
      final score = scorePermissions([
        perm('android.permission.ACCESS_FINE_LOCATION'),
      ]);
      expect(score.score, 15);
      expect(score.level, RiskLevel.low);
      expect(score.items.single.section, RiskSection.grey);
    });

    test('not granted adds nothing and is green', () {
      final score = scorePermissions([
        perm('android.permission.ACCESS_FINE_LOCATION', granted: false),
      ]);
      expect(score.score, 0);
      expect(score.items.single.section, RiskSection.green);
    });

    test('normal permission adds nothing', () {
      final score = scorePermissions([
        perm('android.permission.INTERNET', protection: 'normal'),
      ]);
      expect(score.score, 0);
      expect(score.items.single.section, RiskSection.green);
    });

    test('system-managed permission adds nothing', () {
      final score = scorePermissions([
        perm('android.permission.BIND_JOB_SERVICE', protection: 'signature'),
      ]);
      expect(score.score, 0);
    });

    test('level bands', () {
      expect(riskLevelForScore(0), RiskLevel.low);
      expect(riskLevelForScore(24), RiskLevel.low);
      expect(riskLevelForScore(25), RiskLevel.moderate);
      expect(riskLevelForScore(49), RiskLevel.moderate);
      expect(riskLevelForScore(50), RiskLevel.high);
      expect(riskLevelForScore(74), RiskLevel.high);
      expect(riskLevelForScore(75), RiskLevel.critical);
      expect(riskLevelForScore(100), RiskLevel.critical);
    });

    test('score is capped at 100', () {
      // Every category at its weight, counted once per category:
      // 15 + 12 + 12 + 12 + 10 + 10 + 8 + 8 + 6 + 4 + 2 + 1 = 100.
      final score = scorePermissions([
        perm('android.permission.ACCESS_FINE_LOCATION'),
        perm('android.permission.CAMERA'),
        perm('android.permission.RECORD_AUDIO'),
        perm('android.permission.READ_CONTACTS'),
        perm('android.permission.READ_SMS'),
        perm('android.permission.READ_CALL_LOG'),
        perm('android.permission.READ_EXTERNAL_STORAGE'),
        perm('android.permission.BODY_SENSORS'),
        perm('android.permission.READ_CALENDAR'),
        perm('android.permission.UWB_RANGING'),
        perm('android.permission.POST_NOTIFICATIONS'),
        perm('android.permission.BLUETOOTH_CONNECT'),
      ]);
      expect(score.score, 100);
      expect(score.level, RiskLevel.critical);
    });

    test('duplicate capability is counted once', () {
      final score = scorePermissions([
        perm('android.permission.ACCESS_FINE_LOCATION'),
        perm('android.permission.ACCESS_COARSE_LOCATION'),
      ]);
      expect(score.score, 15);
      expect(score.items[0].weight, 15);
      expect(score.items[1].weight, 0);
      expect(score.items[1].policyNote, contains('counted once'));
    });

    test('foreground-service permission is not data access', () {
      final score = scorePermissions([
        perm('android.permission.FOREGROUND_SERVICE_MICROPHONE',
            protection: 'normal'),
        perm('android.permission.FOREGROUND_SERVICE_LOCATION',
            protection: 'normal'),
      ]);
      expect(score.score, 0);
      expect(score.items[0].section, RiskSection.green);
      expect(score.items[0].policyNote, contains('does not by itself'));
    });

    test('partial policy is unknown, not red', () {
      final score = scorePermissions(
        [perm('android.permission.ACCESS_FINE_LOCATION')],
        policyText: 'We collect your name and email address only.',
        policyAvailable: true,
        policyComplete: false,
      );
      expect(score.items.single.section, RiskSection.grey);
    });

    test('policy explaining the purpose makes it orange', () {
      final score = scorePermissions(
        [perm('android.permission.ACCESS_FINE_LOCATION')],
        policyText: 'We collect your location to show nearby places.',
        policyAvailable: true,
        policyComplete: true,
      );
      expect(score.items.single.section, RiskSection.orange);
      expect(score.items.single.policyExplains, isTrue);
    });

    test('policy found but silent makes it red', () {
      final score = scorePermissions(
        [perm('android.permission.ACCESS_FINE_LOCATION')],
        policyText: 'We collect your name and email address only.',
        policyAvailable: true,
        policyComplete: true,
      );
      expect(score.items.single.section, RiskSection.red);
      expect(score.items.single.policyExplains, isFalse);
    });

    test('score is deterministic, never random', () {
      final perms = [
        perm('android.permission.CAMERA'),
        perm('android.permission.RECORD_AUDIO'),
      ];
      expect(scorePermissions(perms).score, scorePermissions(perms).score);
      expect(scorePermissions(perms).score, 24);
    });
  });

  group('permission report counts', () {
    test('runtime, normal, and system-managed counts are separated', () {
      final result = PermissionResult(
        packageName: 'com.example.test',
        appName: 'Test App',
        permissions: [
          perm('android.permission.ACCESS_FINE_LOCATION'),
          perm('android.permission.INTERNET', protection: 'normal'),
          perm('android.permission.BIND_JOB_SERVICE', protection: 'signature'),
          perm('android.permission.CAMERA', granted: false),
        ],
      );
      expect(result.runtimeCount, 2);
      expect(result.normalGrantedCount, 1);
      expect(result.systemManagedGrantedCount, 1);
      expect(result.totalCount, 4);
      expect(result.grantedCount, 3);
      expect(result.deniedCount, 1);
    });

    test('foreground-service counts are separated from data access', () {
      final result = PermissionResult(
        packageName: 'com.example.test',
        appName: 'Test App',
        permissions: [
          perm('android.permission.ACCESS_FINE_LOCATION'),
          perm('android.permission.RECORD_AUDIO'),
          perm('android.permission.FOREGROUND_SERVICE_MICROPHONE',
              protection: 'normal'),
          perm('android.permission.FOREGROUND_SERVICE_LOCATION',
              protection: 'normal'),
        ],
      );
      // inDrive case: foreground-service microphone/location must
      // not be reported as microphone/location access granted.
      expect(result.foregroundServiceCount, 2);
      expect(result.foregroundServiceGrantedCount, 2);
      expect(result.runtimeDataAccessGrantedCount, 2);
      expect(result.dangerousGrantedCount, 2);
    });
  });
}
