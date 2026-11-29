import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:privacylens/data/models/monitoring_status.dart';
import 'package:privacylens/data/services/monitoring_service.dart';

/// Phase 3 diagnostics: a missed notification must be visible in
/// Settings (last check, last detected app, last receiver event,
/// last delivery error) instead of silent. These tests pin the
/// parsing of the new native status fields and the new
/// ensureMonitoringWork channel call.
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

  test('getStatus parses the Phase 3 diagnostics fields', () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (MethodCall call) async {
          if (call.method == 'getMonitoringStatus') {
            return <String, dynamic>{
              'enabled': true,
              'notificationsGranted': true,
              'notificationsPermissionNeeded': true,
              'snapshotCount': 423,
              'notifiedCount': 1,
              'lastCheckIso': '2026-11-28T13:00:00Z',
              'lastDetectedPackage': 'com.example.new',
              'lastDetectedAppName': 'Example New',
              'lastDetectedIso': '2026-11-28T12:59:00Z',
              'lastNotificationError': null,
              'lastReceiverEvent': '2026-11-28T12:59:00Z PACKAGE_ADDED com.example.new',
              'lastWorkRunIso': '2026-11-28T12:45:00Z',
            };
          }
          return null;
        });
    final status = await service.getStatus();
    expect(status.enabled, isTrue);
    expect(status.snapshotCount, 423);
    expect(status.lastDetectedAppName, 'Example New');
    expect(status.lastDetectedPackage, 'com.example.new');
    expect(status.lastReceiverEvent, contains('PACKAGE_ADDED'));
    expect(status.lastWorkRunIso, '2026-11-28T12:45:00Z');
    expect(status.lastNotificationError, isNull);
    expect(status.canNotify, isTrue);
  });

  test('a recorded notification error is surfaced, not swallowed', () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (MethodCall call) async {
          if (call.method == 'getMonitoringStatus') {
            return <String, dynamic>{
              'enabled': true,
              'notificationsGranted': false,
              'notificationsPermissionNeeded': true,
              'snapshotCount': 423,
              'notifiedCount': 0,
              'lastNotificationError':
                  '2026-11-28T12:59:00Z Notification could not be shown for Example New.',
            };
          }
          return null;
        });
    final status = await service.getStatus();
    expect(status.canNotify, isFalse);
    expect(status.lastNotificationError, contains('could not be shown'));
  });

  test('ensureMonitoringWork calls the native method without error', () async {
    var called = false;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (MethodCall call) async {
          if (call.method == 'ensureMonitoringWork') called = true;
          return null;
        });
    await service.ensureMonitoringWork();
    expect(called, isTrue);
  });

  test('MonitoringStatus.fromMap tolerates missing diagnostics fields', () {
    final status = MonitoringStatus.fromMap(<String, dynamic>{
      'enabled': false,
      'notificationsGranted': false,
      'notificationsPermissionNeeded': false,
      'snapshotCount': 0,
      'notifiedCount': 0,
    });
    expect(status.lastDetectedAppName, isNull);
    expect(status.lastNotificationError, isNull);
    expect(status.lastReceiverEvent, isNull);
  });
}
