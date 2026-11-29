/// MethodChannel contract shared by Dart and Kotlin.
/// Changing a string here without changing AppScannerPlugin.kt
/// breaks the bridge, so keep both sides in sync.
class AppConstants {
  AppConstants._();

  static const String channelName = 'com.privacylens/app_scanner';

  static const String methodGetInstalledApps = 'getInstalledApps';
  static const String methodGetAppPermissions = 'getAppPermissions';
  static const String methodGetDeviceInfo = 'getDeviceInfo';

  static const String argPackageName = 'packageName';

  /// Minimum Android SDK supported by this build (Android 8.0).
  static const int minSupportedSdk = 26;

  /// Human-readable disclosure shown on the home screen and in the
  /// consent dialog. This is not marketing copy — it states the real
  /// Android package-visibility restriction.
  static const String visibilityNotice =
      'Android 11+ limits which installed apps an app can see. '
      'PrivacyLens lists apps visible to it under Android package-visibility '
      'rules. Some apps may not appear. See docs/LIMITATIONS.md for details.';
}
