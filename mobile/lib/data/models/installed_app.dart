/// One installed Android application, as returned by PackageManager.
/// All fields come from the device. Nothing here is hardcoded or
/// invented — if Kotlin cannot read an icon, [iconBase64] is null
/// and the UI shows a fallback letter tile instead of a fake icon.
class InstalledApp {
  const InstalledApp({
    required this.packageName,
    required this.appName,
    required this.isSystemApp,
    this.versionName,
    this.iconBase64,
  });

  factory InstalledApp.fromMap(Map<String, dynamic> map) {
    return InstalledApp(
      packageName: map['packageName'] as String? ?? '',
      appName: map['appName'] as String? ?? '',
      isSystemApp: map['isSystemApp'] as bool? ?? false,
      versionName: map['versionName'] as String?,
      iconBase64: map['iconBase64'] as String?,
    );
  }

  final String packageName;
  final String appName;
  final bool isSystemApp;
  final String? versionName;

  /// PNG bytes of the app icon, Base64-encoded by Kotlin.
  /// Null when the icon could not be loaded.
  final String? iconBase64;

  bool get hasIcon => iconBase64 != null && iconBase64!.isNotEmpty;

  /// Returns a copy with a lazily loaded icon attached.
  InstalledApp withIcon(String? icon) => InstalledApp(
    packageName: packageName,
    appName: appName,
    isSystemApp: isSystemApp,
    versionName: versionName,
    iconBase64: icon ?? iconBase64,
  );

  /// First letter used for the fallback tile when there is no icon.
  String get fallbackLetter {
    if (appName.isEmpty) return '?';
    return appName[0].toUpperCase();
  }
}
