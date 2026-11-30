import 'package:flutter/services.dart';

import '../../core/constants/app_constants.dart';
import '../../core/errors/app_exception.dart';
import '../models/installed_app.dart';
import '../models/permission_result.dart';

/// Thin wrapper around the Kotlin MethodChannel.
/// This class does no UI and no business logic — it only translates
/// between Dart types and the channel, and converts every platform
/// failure into a typed [AppScannerException].
class AppScannerService {
  AppScannerService({MethodChannel? channel})
    : _channel = channel ?? const MethodChannel(AppConstants.channelName);

  final MethodChannel _channel;

  /// Returns every app visible to PrivacyLens under Android
  /// package-visibility rules, sorted by name on the Kotlin side.
  /// By default icons are NOT included ([includeIcons] false):
  /// loading 422 icons in one call was the main cause of the
  /// skipped frames on the real device (Part B). Icons are loaded
  /// lazily, one visible row at a time, via [getAppIcon].
  /// Throws [AppScannerException] on any native failure.
  Future<List<InstalledApp>> getInstalledApps({
    bool includeIcons = false,
  }) async {
    try {
      final result = await _channel.invokeMethod<List<dynamic>>(
        AppConstants.methodGetInstalledApps,
        <String, dynamic>{AppConstants.argIncludeIcons: includeIcons},
      );
      if (result == null) return <InstalledApp>[];
      return result
          .whereType<Map>()
          .map(
            (item) => InstalledApp.fromMap(
              item.map((key, value) => MapEntry(key.toString(), value)),
            ),
          )
          .where((app) => app.packageName.isNotEmpty)
          .toList();
    } on PlatformException catch (e) {
      throw AppScannerException(
        e.code,
        e.message ?? 'Could not load installed apps.',
      );
    } on MissingPluginException {
      throw const AppScannerException(
        'CHANNEL_ERROR',
        'Native app scanner is not available on this device or build.',
      );
    }
  }

  /// Inspects the real requested and granted permissions for one app.
  /// Call this ONLY after the user has tapped "Scan Now".
  Future<PermissionResult> getAppPermissions(String packageName) async {
    try {
      final result = await _channel.invokeMethod<Map<dynamic, dynamic>>(
        AppConstants.methodGetAppPermissions,
        <String, dynamic>{AppConstants.argPackageName: packageName},
      );
      if (result == null) {
        throw const AppScannerException(
          'PERMISSION_ERROR',
          'No permission data was returned for this app.',
        );
      }
      return PermissionResult.fromMap(
        result.map((key, value) => MapEntry(key.toString(), value)),
      );
    } on AppScannerException {
      rethrow;
    } on PlatformException catch (e) {
      throw AppScannerException(
        e.code,
        e.message ?? 'Could not read permissions for this app.',
      );
    } on MissingPluginException {
      throw const AppScannerException(
        'CHANNEL_ERROR',
        'Native app scanner is not available on this device or build.',
      );
    }
  }

  /// Loads one app's icon on demand (Base64 PNG, or null).
  /// Called lazily by [AppIconCache] for visible rows only.
  Future<String?> getAppIcon(String packageName) async {
    try {
      final result = await _channel.invokeMethod<String>(
        AppConstants.methodGetAppIcon,
        <String, dynamic>{AppConstants.argPackageName: packageName},
      );
      if (result == null || result.isEmpty) return null;
      return result;
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  /// Opens Android Settings for one app so the user can review or
  /// revoke its permissions themselves. PrivacyLens never changes
  /// another app's permissions — this only opens the system screen.
  Future<bool> openAppSettings(String packageName) async {
    try {
      final result = await _channel.invokeMethod<bool>(
        AppConstants.methodOpenAppSettings,
        <String, dynamic>{AppConstants.argPackageName: packageName},
      );
      return result ?? false;
    } on PlatformException catch (e) {
      throw AppScannerException(
        e.code,
        e.message ?? 'Could not open app settings.',
      );
    } on MissingPluginException {
      throw const AppScannerException(
        'CHANNEL_ERROR',
        'Native app scanner is not available on this device or build.',
      );
    }
  }

  /// Opens a URL in the browser (http/https only, enforced
  /// natively). Used for privacy policy links.
  Future<bool> openUrl(String url) async {
    try {
      final result = await _channel.invokeMethod<bool>(
        AppConstants.methodOpenUrl,
        <String, dynamic>{'url': url},
      );
      return result ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  /// Device facts used for the unsupported-device check.
  /// Returns e.g. {sdkInt: 36, manufacturer: "samsung", model: "SM-A065F"}.
  Future<Map<String, dynamic>> getDeviceInfo() async {
    try {
      final result = await _channel.invokeMethod<Map<dynamic, dynamic>>(
        AppConstants.methodGetDeviceInfo,
      );
      if (result == null) return <String, dynamic>{};
      return result.map((key, value) => MapEntry(key.toString(), value));
    } on PlatformException catch (e) {
      throw AppScannerException(
        e.code,
        e.message ?? 'Could not read device info.',
      );
    } on MissingPluginException {
      throw const AppScannerException(
        'CHANNEL_ERROR',
        'Native app scanner is not available on this device or build.',
      );
    }
  }
}
