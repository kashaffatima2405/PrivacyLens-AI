import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:privacylens/data/models/monitoring_status.dart';
import 'package:privacylens/data/models/notification_channel_state.dart';
import 'package:privacylens/data/services/app_events_service.dart';
import 'package:privacylens/data/services/monitoring_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('notification channel state', () {
    test('heads-up available when importance is high', () {
      final state = NotificationChannelState.fromMap({
        'notificationsGranted': true,
        'channelId': 'privacylens_new_apps_high',
        'channelImportance': 4,
        'headsUpAvailable': true,
      });
      expect(state.headsUpAvailable, isTrue);
      expect(state.guidance, contains('banner'));
    });

    test('panel-only when importance is default', () {
      final state = NotificationChannelState.fromMap({
        'notificationsGranted': true,
        'channelId': 'privacylens_new_apps_high',
        'channelImportance': 3,
        'headsUpAvailable': false,
      });
      expect(state.headsUpAvailable, isFalse);
      expect(state.guidance, contains('Banners are off'));
    });

    test('notifications off guidance', () {
      final state = NotificationChannelState.fromMap({
        'notificationsGranted': false,
        'channelId': 'privacylens_new_apps_high',
        'channelImportance': -1,
        'headsUpAvailable': false,
      });
      expect(state.guidance, contains('Notifications are off'));
    });

    test('monitoring status carries heads-up fields', () {
      final status = MonitoringStatus.fromMap({
        'enabled': true,
        'notificationsGranted': true,
        'notificationsPermissionNeeded': true,
        'snapshotCount': 10,
        'notifiedCount': 1,
        'channelId': 'privacylens_new_apps_high',
        'channelImportance': 4,
        'headsUpAvailable': true,
      });
      expect(status.headsUpAvailable, isTrue);
      expect(status.headsUpLabel, 'Banners on');
    });

    test('monitoring status tolerates missing heads-up fields', () {
      final status = MonitoringStatus.fromMap({'enabled': false});
      expect(status.headsUpAvailable, isNull);
      expect(status.headsUpLabel, 'Banner status unknown');
    });

    test('monitoring service returns channel state from the channel', () async {
      final channel = MethodChannel('com.privacylens/app_scanner');
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            if (call.method == 'getNotificationChannelState') {
              return <String, dynamic>{
                'notificationsGranted': true,
                'channelId': 'privacylens_new_apps_high',
                'channelImportance': 4,
                'headsUpAvailable': true,
              };
            }
            return null;
          });
      addTearDown(() {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, null);
      });
      final service = MonitoringService();
      final state = await service.notificationChannelState();
      expect(state, isNotNull);
      expect(state!.headsUpAvailable, isTrue);
    });
  });

  group('app events', () {
    test('parses added / removed / replaced events', () {
      expect(
        AppEvent.fromMap({'action': 'added', 'packageName': 'com.a'}).isAdded,
        isTrue,
      );
      expect(
        AppEvent.fromMap({'action': 'removed', 'packageName': 'com.a'})
            .isRemoved,
        isTrue,
      );
      expect(
        AppEvent.fromMap({'action': 'replaced', 'packageName': 'com.a'})
            .isReplaced,
        isTrue,
      );
      expect(AppEvent.fromMap({'action': '', 'packageName': ''}).isAdded, isFalse);
    });
  });
}
