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
  /// Throws [AppScannerException] on any native failure.
  Future<List<InstalledApp>> getInstalledApps() async {
    try {
      final result = await _channel.invokeMethod<List<dynamic>>(
        AppConstants.methodGetInstalledApps,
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
