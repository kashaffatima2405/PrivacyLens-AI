import 'package:flutter/services.dart';

import '../../core/constants/app_constants.dart';
import '../../core/errors/app_exception.dart';
import '../models/installed_app.dart';
import '../models/monitoring_status.dart';
import '../models/notification_channel_state.dart';

/// Thin wrapper around the Kotlin monitoring methods on the same
/// MethodChannel. No UI, no decisions — the native side owns the
/// snapshot, the notification, and WorkManager scheduling.
class MonitoringService {
  MonitoringService({MethodChannel? channel})
    : _channel = channel ?? const MethodChannel(AppConstants.channelName);

  final MethodChannel _channel;

  Future<bool> isMonitoringEnabled() async {
    try {
      final result = await _channel.invokeMethod<bool>(
        AppConstants.methodIsMonitoringEnabled,
      );
      return result ?? false;
    } on PlatformException catch (e) {
      throw AppScannerException(
        e.code,
        e.message ?? 'Could not read monitoring status.',
      );
    } on MissingPluginException {
      throw const AppScannerException(
        'CHANNEL_ERROR',
        'Native monitoring is not available on this device or build.',
      );
    }
  }

  /// Enables or disables monitoring. Enabling takes a baseline
  /// snapshot first (native side), so apps already installed are
  /// never reported as new. Disabling cancels the periodic work.
  Future<bool> setMonitoringEnabled(bool enabled) async {
    try {
      final result = await _channel.invokeMethod<bool>(
        AppConstants.methodSetMonitoringEnabled,
        <String, dynamic>{AppConstants.argEnabled: enabled},
      );
      return result ?? enabled;
    } on PlatformException catch (e) {
      throw AppScannerException(
        e.code,
        e.message ?? 'Could not change monitoring.',
      );
    } on MissingPluginException {
      throw const AppScannerException(
        'CHANNEL_ERROR',
        'Native monitoring is not available on this device or build.',
      );
    }
  }

  Future<MonitoringStatus> getStatus() async {
    try {
      final result = await _channel.invokeMethod<Map<dynamic, dynamic>>(
        AppConstants.methodGetMonitoringStatus,
      );
      if (result == null) return MonitoringStatus.disabled();
      return MonitoringStatus.fromMap(
        result.map((key, value) => MapEntry(key.toString(), value)),
      );
    } on PlatformException catch (e) {
      throw AppScannerException(
        e.code,
        e.message ?? 'Could not read monitoring status.',
      );
    } on MissingPluginException {
      return MonitoringStatus.disabled();
    }
  }

  /// Asks Android for POST_NOTIFICATIONS (Android 13+ only).
  /// Returns true when notifications can be shown afterwards.
  /// On older Android this returns true immediately.
  Future<bool> requestNotificationPermission() async {
    try {
      final result = await _channel.invokeMethod<bool>(
        AppConstants.methodRequestNotificationPermission,
      );
      return result ?? false;
    } on PlatformException catch (e) {
      throw AppScannerException(
        e.code,
        e.message ?? 'Could not ask for notification permission.',
      );
    } on MissingPluginException {
      return false;
    }
  }

  /// Runs a snapshot comparison now and shows a notification for
  /// each genuinely new app. Returns the newly detected apps.
  /// Does not scan any app's permissions.
  Future<List<InstalledApp>> checkNewAppsNow() async {
    try {
      final result = await _channel.invokeMethod<List<dynamic>>(
        AppConstants.methodCheckNewAppsNow,
      );
      if (result == null) return <InstalledApp>[];
      return result
          .whereType<Map>()
          .map(
            (item) => InstalledApp.fromMap(
              item.map((key, value) => MapEntry(key.toString(), value)),
            ),
          )
          .toList();
    } on PlatformException catch (e) {
      throw AppScannerException(
        e.code,
        e.message ?? 'Could not check for new apps.',
      );
    } on MissingPluginException {
      throw const AppScannerException(
        'CHANNEL_ERROR',
        'Native monitoring is not available on this device or build.',
      );
    }
  }

  /// Re-takes the baseline snapshot: current apps become "already
  /// seen" and will not be reported as new.
  Future<void> resetBaseline() async {
    try {
      await _channel.invokeMethod<void>(
        AppConstants.methodResetMonitoringBaseline,
      );
    } on PlatformException catch (e) {
      throw AppScannerException(
        e.code,
        e.message ?? 'Could not reset the monitoring baseline.',
      );
    }
  }

  /// Re-schedules WorkManager without re-taking the baseline.
  /// Used on app start so a lost schedule never consumes a
  /// pending new-app detection.
  Future<void> ensureMonitoringWork() async {
    try {
      await _channel.invokeMethod<void>(
        AppConstants.methodEnsureMonitoringWork,
      );
    } on PlatformException {
      // Best-effort: the periodic check is a fallback only.
    } on MissingPluginException {
      // Same: the resume check below still runs.
    }
  }

  /// Package name the app was opened for via a notification's
  /// Scan Now action, or null. The native side clears it after read.
  Future<String?> getPendingScanPackage() async {
    try {
      final result = await _channel.invokeMethod<String>(
        AppConstants.methodGetPendingScanPackage,
      );
      if (result == null || result.isEmpty) return null;
      return result;
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  /// The notification channel state (Phase 4): whether
  /// notifications are granted, the channel importance, and
  /// whether a heads-up banner can be shown. Returns null when
  /// the native side cannot answer (old build, no channel).
  Future<NotificationChannelState?> notificationChannelState() async {
    try {
      final result = await _channel.invokeMethod<Map<dynamic, dynamic>>(
        AppConstants.methodGetNotificationChannelState,
      );
      if (result == null) return null;
      return NotificationChannelState.fromMap(
        result.map((key, value) => MapEntry(key.toString(), value)),
      );
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  /// Opens Android Settings for this app's notification channel,
  /// so the user can turn banners back on. PrivacyLens cannot
  /// raise a channel's importance itself.
  Future<bool> openNotificationSettings() async {
    try {
      final result = await _channel.invokeMethod<bool>(
        AppConstants.methodOpenNotificationSettings,
      );
      return result ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  /// Records that the user already decided about a package
  /// (answered the consent dialog either way, or tapped Not now).
  /// Best-effort: a failure here never blocks the UI.
  Future<void> recordScanDecision(String packageName) async {
    try {
      await _channel.invokeMethod<void>(
        AppConstants.methodRecordScanDecision,
        <String, dynamic>{AppConstants.argPackageName: packageName},
      );
    } on PlatformException {
      // Best-effort only.
    } on MissingPluginException {
      // Best-effort only.
    }
  }
}
