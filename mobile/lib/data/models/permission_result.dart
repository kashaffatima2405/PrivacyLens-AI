import 'app_permission.dart';

/// The full permission inspection for one app, returned only after
/// the user tapped "Scan Now" in the consent dialog.
class PermissionResult {
  const PermissionResult({
    required this.packageName,
    required this.appName,
    required this.permissions,
  });

  factory PermissionResult.fromMap(Map<String, dynamic> map) {
    final raw = map['permissions'] as List<dynamic>? ?? <dynamic>[];
    return PermissionResult(
      packageName: map['packageName'] as String? ?? '',
      appName: map['appName'] as String? ?? '',
      permissions:
          raw
              .whereType<Map>()
              .map(
                (item) => AppPermission.fromMap(
                  item.map(
                    (key, value) => MapEntry(key.toString(), value),
                  ),
                ),
              )
              .toList(),
    );
  }

  final String packageName;
  final String appName;
  final List<AppPermission> permissions;

  int get totalCount => permissions.length;
  int get grantedCount => permissions.where((p) => p.granted).length;
  int get deniedCount => permissions.where((p) => !p.granted).length;
  int get dangerousCount =>
      permissions.where((p) => p.isDangerous).length;
  int get dangerousGrantedCount =>
      permissions.where((p) => p.isDangerous && p.granted).length;

  /// Permissions that need the user's runtime approval (dangerous).
  int get runtimeCount => permissions.where((p) => p.isDangerous).length;

  /// Normal permissions, granted automatically by Android.
  int get normalCount =>
      permissions.where((p) => p.protectionLevel == 'normal').length;
  int get normalGrantedCount =>
      permissions
          .where((p) => p.protectionLevel == 'normal' && p.granted)
          .length;

  /// Signature / system permissions, managed by Android itself.
  /// These are only verifiable as "system-managed" from the
  /// protection level Android reports — PrivacyLens cannot verify
  /// how or when they were granted.
  int get systemManagedCount =>
      permissions
          .where(
            (p) =>
                p.protectionLevel == 'signature' ||
                p.protectionLevel == 'signatureOrSystem',
          )
          .length;
  int get systemManagedGrantedCount =>
      permissions
          .where(
            (p) =>
                (p.protectionLevel == 'signature' ||
                    p.protectionLevel == 'signatureOrSystem') &&
                p.granted,
          )
          .length;

  int get unknownProtectionCount =>
      permissions.where((p) => p.protectionLevel == 'unknown').length;

  /// Foreground-service capabilities, kept separate from actual
  /// data access: they let an app keep running in the background
  /// for a task, but do not by themselves grant microphone,
  /// camera, or location access.
  int get foregroundServiceCount =>
      permissions.where((p) => p.isForegroundService).length;
  int get foregroundServiceGrantedCount =>
      permissions.where((p) => p.isForegroundService && p.granted).length;

  /// Granted dangerous permissions that are actual runtime data
  /// access (foreground-service capabilities excluded).
  int get runtimeDataAccessGrantedCount =>
      permissions.where((p) => p.isRuntimeDataAccess && p.granted).length;

  List<AppPermission> get grantedPermissions =>
      permissions.where((p) => p.granted).toList();

  List<AppPermission> get deniedPermissions =>
      permissions.where((p) => !p.granted).toList();

  /// Granted dangerous permissions first, then granted others,
  /// then denied — so the riskiest items are seen first.
  List<AppPermission> get sortedForDisplay {
    final sorted = List<AppPermission>.from(permissions);
    sorted.sort((a, b) {
      final aScore = (a.isDangerous ? 2 : 0) + (a.granted ? 1 : 0);
      final bScore = (b.isDangerous ? 2 : 0) + (b.granted ? 1 : 0);
      if (aScore != bScore) return bScore.compareTo(aScore);
      return a.shortName.compareTo(b.shortName);
    });
    return sorted;
  }
}
