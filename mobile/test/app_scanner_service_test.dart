import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:privacylens/core/errors/app_exception.dart';
import 'package:privacylens/data/services/app_scanner_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('com.privacylens/app_scanner');
  late AppScannerService service;

  setUp(() {
    service = AppScannerService(channel: channel);
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  void mockApps() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (MethodCall call) async {
          if (call.method == 'getInstalledApps') {
            return <Map<String, dynamic>>[
              <String, dynamic>{
                'packageName': 'com.example.maps',
                'appName': 'Example Maps',
                'isSystemApp': false,
                'versionName': '1.0',
                'iconBase64': null,
              },
            ];
          }
          if (call.method == 'getAppPermissions') {
            return <String, dynamic>{
              'packageName': 'com.example.maps',
              'appName': 'Example Maps',
              'permissions': <Map<String, dynamic>>[
                <String, dynamic>{
                  'name': 'android.permission.ACCESS_FINE_LOCATION',
                  'granted': true,
                  'protectionLevel': 'dangerous',
                },
              ],
            };
          }
          if (call.method == 'getDeviceInfo') {
            return <String, dynamic>{
              'sdkInt': 36,
              'manufacturer': 'samsung',
              'model': 'SM-A065F',
              'supported': true,
            };
          }
          return null;
        });
  }

  test('getInstalledApps parses the channel response', () async {
    mockApps();
    final apps = await service.getInstalledApps();
    expect(apps, hasLength(1));
    expect(apps.first.appName, 'Example Maps');
    expect(apps.first.packageName, 'com.example.maps');
  });

  test('getAppPermissions returns granted dangerous permission', () async {
    mockApps();
    final result = await service.getAppPermissions('com.example.maps');
    expect(result.totalCount, 1);
    expect(result.dangerousGrantedCount, 1);
  });

  test('getDeviceInfo returns real device facts from the mock', () async {
    mockApps();
    final info = await service.getDeviceInfo();
    expect(info['sdkInt'], 36);
    expect(info['model'], 'SM-A065F');
  });

  test('getAppIcon returns null when the native side has no icon', () async {
    mockApps();
    expect(await service.getAppIcon('com.example.maps'), isNull);
  });

  test('openAppSettings returns the native result', () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (MethodCall call) async {
          if (call.method == 'openAppSettings') return true;
          return null;
        });
    expect(await service.openAppSettings('com.example.maps'), isTrue);
  });

  test('a PlatformException becomes a typed AppScannerException', () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (MethodCall call) async {
          throw PlatformException(
            code: 'APP_NOT_FOUND',
            message: 'App not found.',
          );
        });
    expect(
      () => service.getAppPermissions('com.missing.app'),
      throwsA(
        isA<AppScannerException>().having(
          (e) => e.code,
          'code',
          'APP_NOT_FOUND',
        ),
      ),
    );
  });
}
