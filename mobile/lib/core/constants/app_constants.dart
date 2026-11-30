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

  // Notifications + app events (Phase 4).
  static const String eventChannelName = 'com.privacylens/app_events';
  static const String methodGetNotificationChannelState =
      'getNotificationChannelState';
  static const String methodOpenNotificationSettings =
      'openNotificationSettings';
  static const String methodOpenUrl = 'openUrl';
  static const String methodRecordScanDecision = 'recordScanDecision';
  static const String methodHasScanDecision = 'hasScanDecision';
  // Phase 5 scanner.
  static const String methodPickImage = 'pickImage';
  static const String methodPickPdf = 'pickPdf';
  static const String methodExtractTextFromImage = 'extractTextFromImage';
  static const String methodExtractTextFromPdf = 'extractTextFromPdf';
  static const String methodGetScanHistory = 'getScanHistory';
  static const String methodSaveScanHistoryItem = 'saveScanHistoryItem';
  static const String methodClearScanHistory = 'clearScanHistory';

  // Voice (Phase 8): TTS + speech recognition (beta) + small
  // on-device preferences. Channel name must match VoicePlugin.kt.
  static const String voiceChannelName = 'com.privacylens/voice';
  static const String methodIsTtsAvailable = 'isTtsAvailable';
  static const String methodIsLanguageAvailable = 'isLanguageAvailable';
  static const String methodSpeak = 'speak';
  static const String methodStopSpeaking = 'stopSpeaking';
  static const String methodIsSttAvailable = 'isSttAvailable';
  static const String methodListenOnce = 'listenOnce';
  static const String methodGetPreference = 'getPreference';
  static const String methodSetPreference = 'setPreference';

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
      'until you open the app again — the resume check is what catches it then. '
      'Phase 4: alerts now use a high-importance channel, so they appear as '
      'a banner on your screen while you use the phone, where Android allows '
      'it. If you turned the banner off for this app in Android Settings, '
      'PrivacyLens cannot turn it back on — open Settings > Notifications in '
      'PrivacyLens to fix it.';

  static const String noMaliciousClaim =
      'Asking for a sensitive permission does not mean an app is unsafe or '
      'malicious. Many useful apps need the camera, location, or contacts to '
      'work. PrivacyLens shows you what an app can access — it does not '
      'call an app safe or unsafe.';
}
