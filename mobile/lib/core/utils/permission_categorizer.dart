import 'package:flutter/material.dart';

import '../../data/models/app_permission.dart';

/// Plain-language groups for permissions. Grouping is based strictly
/// on the real Android permission name — no permission is invented,
/// and an unknown permission always lands in [PermissionCategory.other]
/// instead of being guessed into a sensitive group.
enum PermissionCategory {
  camera,
  microphone,
  location,
  contacts,
  storage,
  notifications,
  phone,
  sms,
  calendar,
  sensors,
  network,
  foregroundService,
  other,
}

extension PermissionCategoryInfo on PermissionCategory {
  String get title {
    switch (this) {
      case PermissionCategory.camera:
        return 'Camera';
      case PermissionCategory.microphone:
        return 'Microphone';
      case PermissionCategory.location:
        return 'Location';
      case PermissionCategory.contacts:
        return 'Contacts';
      case PermissionCategory.storage:
        return 'Photos & files';
      case PermissionCategory.notifications:
        return 'Notifications';
      case PermissionCategory.phone:
        return 'Phone';
      case PermissionCategory.sms:
        return 'Messages (SMS)';
      case PermissionCategory.calendar:
        return 'Calendar';
      case PermissionCategory.sensors:
        return 'Body sensors';
      case PermissionCategory.network:
        return 'Internet & network';
      case PermissionCategory.foregroundService:
        return 'Foreground service';
      case PermissionCategory.other:
        return 'Other';
    }
  }

  String get explanation {
    switch (this) {
      case PermissionCategory.camera:
        return 'Take photos and record video.';
      case PermissionCategory.microphone:
        return 'Record sound, for example for calls or voice notes.';
      case PermissionCategory.location:
        return 'See where this device is, sometimes precisely.';
      case PermissionCategory.contacts:
        return 'See or change the people saved on this device.';
      case PermissionCategory.storage:
        return 'Read or save photos, videos, and other files.';
      case PermissionCategory.notifications:
        return 'Show alerts and messages on your screen.';
      case PermissionCategory.phone:
        return 'See phone calls and phone information.';
      case PermissionCategory.sms:
        return 'Read or send text messages.';
      case PermissionCategory.calendar:
        return 'See or add events on your calendar.';
      case PermissionCategory.sensors:
        return 'Read body data, such as heart rate, from sensors.';
      case PermissionCategory.network:
        return 'Connect to the internet and see network information.';
      case PermissionCategory.foregroundService:
        return 'Lets the app keep running in the background for a task. '
            'This alone does not give it microphone, location, or camera access.';
      case PermissionCategory.other:
        return 'Other phone features. See Advanced details for the exact name.';
    }
  }

  IconData get icon {
    switch (this) {
      case PermissionCategory.camera:
        return Icons.camera_alt_outlined;
      case PermissionCategory.microphone:
        return Icons.mic_outlined;
      case PermissionCategory.location:
        return Icons.location_on_outlined;
      case PermissionCategory.contacts:
        return Icons.contacts_outlined;
      case PermissionCategory.storage:
        return Icons.photo_library_outlined;
      case PermissionCategory.notifications:
        return Icons.notifications_outlined;
      case PermissionCategory.phone:
        return Icons.phone_outlined;
      case PermissionCategory.sms:
        return Icons.message_outlined;
      case PermissionCategory.calendar:
        return Icons.calendar_today_outlined;
      case PermissionCategory.sensors:
        return Icons.favorite_outlined;
      case PermissionCategory.network:
        return Icons.wifi_outlined;
      case PermissionCategory.foregroundService:
        return Icons.play_circle_outlined;
      case PermissionCategory.other:
        return Icons.settings_outlined;
    }
  }

  /// A category is sensitive when it can reveal private information
  /// about the user. This is a fixed, documented list — it does not
  /// change per app.
  bool get isSensitive {
    switch (this) {
      case PermissionCategory.camera:
      case PermissionCategory.microphone:
      case PermissionCategory.location:
      case PermissionCategory.contacts:
      case PermissionCategory.storage:
      case PermissionCategory.phone:
      case PermissionCategory.sms:
      case PermissionCategory.calendar:
      case PermissionCategory.sensors:
        return true;
      case PermissionCategory.notifications:
      case PermissionCategory.network:
      case PermissionCategory.foregroundService:
      case PermissionCategory.other:
        return false;
    }
  }
}

/// Maps a real Android permission name to its group.
/// Matching is by substring on the permission name, in a fixed order.
/// Order matters: e.g. READ_MEDIA_IMAGES must match storage before
/// any generic rule. Unknown names return [PermissionCategory.other].
PermissionCategory categorizePermission(String permissionName) {
  final name = permissionName.toUpperCase();
  // Foreground-service permissions are checked FIRST: a name like
  // FOREGROUND_SERVICE_MICROPHONE contains "MICROPHONE", but it is
  // a background-running capability, not microphone recording access.
  if (name.contains('FOREGROUND_SERVICE')) {
    return PermissionCategory.foregroundService;
  }
  if (name.contains('CAMERA')) return PermissionCategory.camera;
  if (name.contains('RECORD_AUDIO') ||
      name.contains('MICROPHONE') ||
      name.contains('CAPTURE_AUDIO')) {
    return PermissionCategory.microphone;
  }
  if (name.contains('LOCATION') || name.contains('ACCESS_FINE') ||
      name.contains('ACCESS_COARSE')) {
    return PermissionCategory.location;
  }
  if (name.contains('CONTACTS') || name.contains('GET_ACCOUNTS')) {
    return PermissionCategory.contacts;
  }
  if (name.contains('READ_MEDIA') ||
      name.contains('EXTERNAL_STORAGE') ||
      name.contains('MANAGE_EXTERNAL_STORAGE') ||
      name.contains('READ_EXTERNAL') ||
      name.contains('WRITE_EXTERNAL')) {
    return PermissionCategory.storage;
  }
  if (name.contains('POST_NOTIFICATIONS')) {
    return PermissionCategory.notifications;
  }
  if (name.contains('CALL_LOG') ||
      name.contains('READ_PHONE') ||
      name.contains('CALL_PHONE') ||
      name.contains('ANSWER_PHONE') ||
      name.contains('READ_PRIVILEGED_PHONE')) {
    return PermissionCategory.phone;
  }
  if (name.contains('SMS') || name.contains('RECEIVE_MMS') ||
      name.contains('SEND_SMS') || name.contains('READ_SMS')) {
    return PermissionCategory.sms;
  }
  if (name.contains('CALENDAR')) return PermissionCategory.calendar;
  if (name.contains('BODY_SENSORS') ||
      name.contains('HIGH_SAMPLING_RATE_SENSORS')) {
    return PermissionCategory.sensors;
  }
  if (name.contains('INTERNET') ||
      name.contains('ACCESS_NETWORK_STATE') ||
      name.contains('ACCESS_WIFI_STATE') ||
      name.contains('BLUETOOTH')) {
    return PermissionCategory.network;
  }
  return PermissionCategory.other;
}

extension PermissionCategorized on AppPermission {
  PermissionCategory get category => categorizePermission(name);
}

/// Groups permissions by category, keeping a fixed display order:
/// sensitive categories first (in the enum order above), then
/// notifications, network, and other. Empty categories are omitted.
Map<PermissionCategory, List<AppPermission>> groupPermissions(
  List<AppPermission> permissions,
) {
  final grouped = <PermissionCategory, List<AppPermission>>{};
  for (final permission in permissions) {
    grouped.putIfAbsent(permission.category, () => <AppPermission>[]);
    grouped[permission.category]!.add(permission);
  }
  final ordered = <PermissionCategory, List<AppPermission>>{};
  for (final category in PermissionCategory.values) {
    final list = grouped[category];
    if (list == null || list.isEmpty) continue;
    list.sort((a, b) => a.shortName.compareTo(b.shortName));
    ordered[category] = list;
  }
  return ordered;
}
