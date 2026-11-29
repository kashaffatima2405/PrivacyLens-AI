import 'package:flutter_test/flutter_test.dart';
import 'package:privacylens/core/utils/app_filter.dart';
import 'package:privacylens/data/models/installed_app.dart';

List<InstalledApp> sampleApps() => const <InstalledApp>[
  InstalledApp(
    packageName: 'com.google.android.gm',
    appName: 'Gmail',
    isSystemApp: false,
  ),
  InstalledApp(
    packageName: 'com.example.maps',
    appName: 'Example Maps',
    isSystemApp: false,
  ),
  InstalledApp(
    packageName: 'com.android.settings',
    appName: 'Settings',
    isSystemApp: true,
  ),
];

void main() {
  group('filterApps', () {
    test('empty query returns the full list', () {
      expect(filterApps(sampleApps(), ''), hasLength(3));
      expect(filterApps(sampleApps(), '   '), hasLength(3));
    });

    test('matches by app name, case-insensitive', () {
      final result = filterApps(sampleApps(), 'gmail');
      expect(result, hasLength(1));
      expect(result.first.appName, 'Gmail');
    });

    test('matches by package name', () {
      final result = filterApps(sampleApps(), 'com.example');
      expect(result, hasLength(1));
      expect(result.first.appName, 'Example Maps');
    });

    test('no match returns an empty list', () {
      expect(filterApps(sampleApps(), 'zzz-no-such-app'), isEmpty);
    });

    test('partial match works', () {
      expect(filterApps(sampleApps(), 'map'), hasLength(1));
      expect(filterApps(sampleApps(), 'set'), hasLength(1));
    });
  });
}
