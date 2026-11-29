/// MethodChannel contract shared by Dart and Kotlin.
/// Changing a string here without changing AppScannerPlugin.kt
/// breaks the bridge, so keep both sides in sync.
class AppConstants {
  AppConstants._();

  static const String channelName = 'com.privacylens/app_scanner';

  static const String methodGetInstalledApps = 'getInstalledApps';
  static const String methodGetAppPermissions = 'getAppPermissions';
  static const String methodGetDeviceInfo = 'getDeviceInfo';
  static const String methodGetAppIcon = 'getAppIcon';
  static const String methodOpenAppSettings = 'openAppSettings';
  static const String methodGetPendingScanPackage = 'getPendingScanPackage';

  // Monitoring (Phase 2).
  static const String methodIsMonitoringEnabled = 'isMonitoringEnabled';
  static const String methodSetMonitoringEnabled = 'setMonitoringEnabled';
  static const String methodGetMonitoringStatus = 'getMonitoringStatus';
  static const String methodRequestNotificationPermission =
      'requestNotificationPermission';
  static const String methodCheckNewAppsNow = 'checkNewAppsNow';
  static const String methodResetMonitoringBaseline =
      'resetMonitoringBaseline';
  static const String methodEnsureMonitoringWork = 'ensureMonitoringWork';

  // Backend URL (Phase 3) — stored natively, not hardcoded in Dart.
  static const String methodGetBackendUrl = 'getBackendUrl';
  static const String methodSetBackendUrl = 'setBackendUrl';

  static const String argPackageName = 'packageName';
  static const String argIncludeIcons = 'includeIcons';
  static const String argEnabled = 'enabled';

  /// Minimum Android SDK supported by this build (Android 8.0).
  static const int minSupportedSdk = 26;

  /// Human-readable disclosure shown on the home screen and in the
  /// consent dialog. This is not marketing copy — it states the real
  /// Android package-visibility restriction.
  static const String visibilityNotice =
      'Android 11+ limits which installed apps an app can see. '
      'PrivacyLens lists apps visible to it under Android package-visibility '
      'rules. Some apps may not appear. See Settings > About & limits for details.';

  static const String monitoringLimitations =
      'New-app alerts work best when PrivacyLens has not been force-stopped. '
      'If you force-stop PrivacyLens, Android will not deliver install events '
      'or run its periodic check until you open the app again. Alerts are also '
      'checked about every 15 minutes in the background, not instantly, because '
      'Android limits how often background work can run. '
      'Phase 3 fix: while PrivacyLens is open or running in the background, '
      'installs are also watched live; and every time you open the app, '
      'PrivacyLens compares the installed list with its last snapshot and '
      'alerts you about any app it missed. A notification still cannot '
      'appear while the app is force-stopped, because Android blocks that '
      'until you open the app again — the resume check is what catches it then.';

  static const String noMaliciousClaim =
      'Asking for a sensitive permission does not mean an app is unsafe or '
      'malicious. Many useful apps need the camera, location, or contacts to '
      'work. PrivacyLens shows you what an app can access — it does not '
      'call an app safe or unsafe.';
}
