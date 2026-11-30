import 'package:flutter_test/flutter_test.dart';
import 'package:privacylens/core/utils/permission_categorizer.dart';
import 'package:privacylens/data/models/app_permission.dart';

AppPermission permission(String name, {bool granted = true}) =>
    AppPermission(
      name: name,
      granted: granted,
      protectionLevel: 'dangerous',
    );

void main() {
  group('categorizePermission', () {
    test('camera, microphone, location map correctly', () {
      expect(
        categorizePermission('android.permission.CAMERA'),
        PermissionCategory.camera,
      );
      expect(
        categorizePermission('android.permission.RECORD_AUDIO'),
        PermissionCategory.microphone,
      );
      expect(
        categorizePermission('android.permission.ACCESS_FINE_LOCATION'),
        PermissionCategory.location,
      );
      expect(
        categorizePermission('android.permission.ACCESS_COARSE_LOCATION'),
        PermissionCategory.location,
      );
    });

    test('foreground-service permissions are a capability, not data access', () {
      // inDrive case: FOREGROUND_SERVICE_MICROPHONE contains
      // "MICROPHONE" but must not be categorised as microphone.
      expect(
        categorizePermission('android.permission.FOREGROUND_SERVICE_MICROPHONE'),
        PermissionCategory.foregroundService,
      );
      expect(
        categorizePermission('android.permission.FOREGROUND_SERVICE_LOCATION'),
        PermissionCategory.foregroundService,
      );
      expect(
        categorizePermission('android.permission.FOREGROUND_SERVICE_CAMERA'),
        PermissionCategory.foregroundService,
      );
      expect(PermissionCategory.foregroundService.isSensitive, isFalse);
      expect(
        PermissionCategory.foregroundService.title,
        'Foreground service',
      );
    });

    test('contacts, storage, notifications, phone, sms, calendar map', () {
      expect(
        categorizePermission('android.permission.READ_CONTACTS'),
        PermissionCategory.contacts,
      );
      expect(
        categorizePermission('android.permission.READ_MEDIA_IMAGES'),
        PermissionCategory.storage,
      );
      expect(
        categorizePermission('android.permission.READ_EXTERNAL_STORAGE'),
        PermissionCategory.storage,
      );
      expect(
        categorizePermission('android.permission.POST_NOTIFICATIONS'),
        PermissionCategory.notifications,
      );
      expect(
        categorizePermission('android.permission.READ_PHONE_STATE'),
        PermissionCategory.phone,
      );
      expect(
        categorizePermission('android.permission.READ_SMS'),
        PermissionCategory.sms,
      );
      expect(
        categorizePermission('android.permission.READ_CALENDAR'),
        PermissionCategory.calendar,
      );
    });

    test('sensors, network, and unknown map correctly', () {
      expect(
        categorizePermission('android.permission.BODY_SENSORS'),
        PermissionCategory.sensors,
      );
      expect(
        categorizePermission('android.permission.INTERNET'),
        PermissionCategory.network,
      );
      // Unknown permissions must never be guessed into a sensitive group.
      expect(
        categorizePermission('com.example.CUSTOM_PERMISSION'),
        PermissionCategory.other,
      );
      expect(categorizePermission(''), PermissionCategory.other);
    });

    test('camera and location are sensitive, network and other are not', () {
      expect(PermissionCategory.camera.isSensitive, isTrue);
      expect(PermissionCategory.location.isSensitive, isTrue);
      expect(PermissionCategory.contacts.isSensitive, isTrue);
      expect(PermissionCategory.network.isSensitive, isFalse);
      expect(PermissionCategory.other.isSensitive, isFalse);
      expect(PermissionCategory.notifications.isSensitive, isFalse);
    });
  });

  group('groupPermissions', () {
    test('groups by category, sensitive first, empty groups omitted', () {
      final grouped = groupPermissions(<AppPermission>[
        permission('android.permission.INTERNET', granted: true),
        permission('android.permission.CAMERA', granted: true),
        permission('android.permission.ACCESS_FINE_LOCATION', granted: false),
      ]);
      expect(grouped.keys.toList(), <PermissionCategory>[
        PermissionCategory.camera,
        PermissionCategory.location,
        PermissionCategory.network,
      ]);
      expect(grouped[PermissionCategory.camera], hasLength(1));
      expect(grouped[PermissionCategory.location]!.first.granted, isFalse);
    });

    test('empty list groups to empty map', () {
      expect(groupPermissions(<AppPermission>[]), isEmpty);
    });

    test('permissions inside a group are sorted by short name', () {
      final grouped = groupPermissions(<AppPermission>[
        permission('android.permission.WRITE_CONTACTS'),
        permission('android.permission.READ_CONTACTS'),
      ]);
      final names =
          grouped[PermissionCategory.contacts]!
              .map((p) => p.shortName)
              .toList();
      expect(names, <String>['READ_CONTACTS', 'WRITE_CONTACTS']);
    });
  });
}
