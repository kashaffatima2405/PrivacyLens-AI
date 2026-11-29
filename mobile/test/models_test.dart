import 'package:flutter_test/flutter_test.dart';
import 'package:privacylens/data/models/app_permission.dart';
import 'package:privacylens/data/models/installed_app.dart';
import 'package:privacylens/data/models/permission_result.dart';

void main() {
  group('InstalledApp.fromMap', () {
    test('parses a real PackageManager-shaped map', () {
      final app = InstalledApp.fromMap(<String, dynamic>{
        'packageName': 'com.example.maps',
        'appName': 'Example Maps',
        'isSystemApp': false,
        'versionName': '1.2.3',
        'iconBase64': null,
      });
      expect(app.packageName, 'com.example.maps');
      expect(app.appName, 'Example Maps');
      expect(app.isSystemApp, isFalse);
      expect(app.versionName, '1.2.3');
      expect(app.hasIcon, isFalse);
      expect(app.fallbackLetter, 'E');
    });

    test('missing fields do not crash, they default safely', () {
      final app = InstalledApp.fromMap(<String, dynamic>{});
      expect(app.packageName, '');
      expect(app.fallbackLetter, '?');
    });
  });

  group('AppPermission', () {
    test('shortName strips the android.permission prefix', () {
      const permission = AppPermission(
        name: 'android.permission.ACCESS_FINE_LOCATION',
        granted: true,
        protectionLevel: 'dangerous',
      );
      expect(permission.shortName, 'ACCESS_FINE_LOCATION');
      expect(permission.isDangerous, isTrue);
    });

    test('normal permissions are not dangerous', () {
      const permission = AppPermission(
        name: 'android.permission.INTERNET',
        granted: true,
        protectionLevel: 'normal',
      );
      expect(permission.isDangerous, isFalse);
    });
  });

  group('PermissionResult counts and sorting', () {
    PermissionResult buildResult() {
      return PermissionResult.fromMap(<String, dynamic>{
        'packageName': 'com.example.test',
        'appName': 'Test App',
        'permissions': <Map<String, dynamic>>[
          <String, dynamic>{
            'name': 'android.permission.ACCESS_FINE_LOCATION',
            'granted': true,
            'protectionLevel': 'dangerous',
          },
          <String, dynamic>{
            'name': 'android.permission.INTERNET',
            'granted': true,
            'protectionLevel': 'normal',
          },
          <String, dynamic>{
            'name': 'android.permission.CAMERA',
            'granted': false,
            'protectionLevel': 'dangerous',
          },
        ],
      });
    }

    test('counts granted, denied and dangerous-granted correctly', () {
      final result = buildResult();
      expect(result.totalCount, 3);
      expect(result.grantedCount, 2);
      expect(result.deniedCount, 1);
      expect(result.dangerousCount, 2);
      expect(result.dangerousGrantedCount, 1);
    });

    test('sorts granted dangerous permissions first', () {
      final result = buildResult();
      expect(result.sortedForDisplay.first.shortName, 'ACCESS_FINE_LOCATION');
    });

    test('empty permission list is a valid result, not an error', () {
      final result = PermissionResult.fromMap(<String, dynamic>{
        'packageName': 'com.example.empty',
        'appName': 'Empty App',
        'permissions': <dynamic>[],
      });
      expect(result.totalCount, 0);
      expect(result.grantedCount, 0);
    });
  });
}
