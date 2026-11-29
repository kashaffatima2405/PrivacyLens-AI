import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:privacylens/data/services/monitoring_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('com.privacylens/app_scanner');
  late MonitoringService service;

  setUp(() {
    service = MonitoringService(channel: channel);
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  void mockMonitoring({bool enabled = false}) {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (MethodCall call) async {
          switch (call.method) {
            case 'isMonitoringEnabled':
              return enabled;
            case 'setMonitoringEnabled':
              return call.arguments['enabled'] as bool;
            case 'getMonitoringStatus':
              return <String, dynamic>{
                'enabled': enabled,
                'notificationsGranted': true,
                'notificationsPermissionNeeded': true,
                'snapshotCount': 422,
                'notifiedCount': 0,
                'lastCheckIso': null,
              };
            case 'requestNotificationPermission':
              return true;
            case 'checkNewAppsNow':
              return <Map<String, dynamic>>[
                <String, dynamic>{
                  'packageName': 'com.example.new',
                  'appName': 'Example New',
                  'isSystemApp': false,
                  'versionName': '1.0',
                  'iconBase64': null,
                },
              ];
            case 'resetMonitoringBaseline':
              return null;
            case 'getPendingScanPackage':
              return 'com.example.new';
            default:
              return null;
          }
        });
  }

  test('getStatus parses the native map', () async {
    mockMonitoring(enabled: true);
    final status = await service.getStatus();
    expect(status.enabled, isTrue);
    expect(status.notificationsGranted, isTrue);
    expect(status.snapshotCount, 422);
    expect(status.canNotify, isTrue);
  });

  test('setMonitoringEnabled returns the native result', () async {
    mockMonitoring();
    expect(await service.setMonitoringEnabled(true), isTrue);
    expect(await service.setMonitoringEnabled(false), isFalse);
  });

  test('checkNewAppsNow returns newly detected apps', () async {
    mockMonitoring(enabled: true);
    final found = await service.checkNewAppsNow();
    expect(found, hasLength(1));
    expect(found.first.packageName, 'com.example.new');
  });

  test('getPendingScanPackage returns the notification package', () async {
    mockMonitoring();
    expect(await service.getPendingScanPackage(), 'com.example.new');
  });

  test('requestNotificationPermission returns true when granted', () async {
    mockMonitoring();
    expect(await service.requestNotificationPermission(), isTrue);
  });

  test('disabled status cannot notify when permission is needed and missing',
      () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (MethodCall call) async {
          if (call.method == 'getMonitoringStatus') {
            return <String, dynamic>{
              'enabled': true,
              'notificationsGranted': false,
              'notificationsPermissionNeeded': true,
              'snapshotCount': 422,
              'notifiedCount': 0,
            };
          }
          return null;
        });
    final status = await service.getStatus();
    expect(status.canNotify, isFalse);
  });
}
