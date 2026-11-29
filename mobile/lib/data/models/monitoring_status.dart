/// Monitoring state as reported by the native side.
/// All fields come from Android (SharedPreferences + notification
/// permission state). Nothing here is guessed on the Dart side.
class MonitoringStatus {
  const MonitoringStatus({
    required this.enabled,
    required this.notificationsGranted,
    required this.notificationsPermissionNeeded,
    required this.snapshotCount,
    required this.notifiedCount,
    this.lastCheckIso,
  });

  factory MonitoringStatus.fromMap(Map<String, dynamic> map) {
    return MonitoringStatus(
      enabled: map['enabled'] as bool? ?? false,
      notificationsGranted: map['notificationsGranted'] as bool? ?? false,
      notificationsPermissionNeeded:
          map['notificationsPermissionNeeded'] as bool? ?? false,
      snapshotCount: map['snapshotCount'] as int? ?? 0,
      notifiedCount: map['notifiedCount'] as int? ?? 0,
      lastCheckIso: map['lastCheckIso'] as String?,
    );
  }

  factory MonitoringStatus.disabled() => const MonitoringStatus(
    enabled: false,
    notificationsGranted: false,
    notificationsPermissionNeeded: false,
    snapshotCount: 0,
    notifiedCount: 0,
  );

  final bool enabled;
  final bool notificationsGranted;

  /// True on Android 13+ where POST_NOTIFICATIONS must be granted
  /// at runtime before a notification can be shown.
  final bool notificationsPermissionNeeded;
  final int snapshotCount;
  final int notifiedCount;
  final String? lastCheckIso;

  /// Monitoring is fully working only when it is enabled AND
  /// notifications can actually be shown.
  bool get canNotify => !notificationsPermissionNeeded || notificationsGranted;
}
