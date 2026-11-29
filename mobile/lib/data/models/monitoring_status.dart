/// Monitoring state as reported by the native side.
/// All fields come from Android (SharedPreferences + notification
/// permission state). Nothing here is guessed on the Dart side.
///
/// Phase 3 diagnostics: lastDetected*, lastNotificationError,
/// lastReceiverEvent and lastWorkRunIso are recorded natively so
/// a missed notification is visible in Settings instead of silent.
class MonitoringStatus {
  const MonitoringStatus({
    required this.enabled,
    required this.notificationsGranted,
    required this.notificationsPermissionNeeded,
    required this.snapshotCount,
    required this.notifiedCount,
    this.lastCheckIso,
    this.lastDetectedPackage,
    this.lastDetectedAppName,
    this.lastDetectedIso,
    this.lastNotificationError,
    this.lastReceiverEvent,
    this.lastWorkRunIso,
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
      lastDetectedPackage: map['lastDetectedPackage'] as String?,
      lastDetectedAppName: map['lastDetectedAppName'] as String?,
      lastDetectedIso: map['lastDetectedIso'] as String?,
      lastNotificationError: map['lastNotificationError'] as String?,
      lastReceiverEvent: map['lastReceiverEvent'] as String?,
      lastWorkRunIso: map['lastWorkRunIso'] as String?,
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

  /// Most recent genuinely new app found by any detection path.
  final String? lastDetectedPackage;
  final String? lastDetectedAppName;
  final String? lastDetectedIso;

  /// Last notification delivery failure, if any. Null means the
  /// last attempt succeeded (or none was attempted yet).
  final String? lastNotificationError;

  /// Last broadcast the receiver saw, e.g. "2026-11-28T… PACKAGE_ADDED com.example".
  final String? lastReceiverEvent;

  /// Last time the WorkManager periodic worker ran, if ever.
  final String? lastWorkRunIso;

  /// Monitoring is fully working only when it is enabled AND
  /// notifications can actually be shown.
  bool get canNotify => !notificationsPermissionNeeded || notificationsGranted;
}
