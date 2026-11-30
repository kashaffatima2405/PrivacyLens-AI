/// One Android permission for one app, as reported by PackageManager.
/// [granted] is the real runtime state, not a guess:
/// true = the permission is currently granted to the app.
class AppPermission {
  const AppPermission({
    required this.name,
    required this.granted,
    required this.protectionLevel,
    this.label,
    this.description,
    this.group,
  });

  factory AppPermission.fromMap(Map<String, dynamic> map) {
    return AppPermission(
      name: map['name'] as String? ?? '',
      granted: map['granted'] as bool? ?? false,
      protectionLevel: map['protectionLevel'] as String? ?? 'unknown',
      label: map['label'] as String?,
      description: map['description'] as String?,
      group: map['group'] as String?,
    );
  }

  final String name;

  /// Short name, e.g. ACCESS_FINE_LOCATION instead of
  /// android.permission.ACCESS_FINE_LOCATION.
  String get shortName {
    final parts = name.split('.');
    return parts.isNotEmpty ? parts.last : name;
  }

  final bool granted;

  /// normal, dangerous, signature, signatureOrSystem, or unknown.
  /// Comes from PermissionInfo.protectionLevel on the device.
  final String protectionLevel;

  /// True only for dangerous permissions, which are the ones that
  /// can access private user data at runtime.
  bool get isDangerous => protectionLevel == 'dangerous';

  /// True for FOREGROUND_SERVICE_* permissions. These let an app
  /// keep running in the background for a task — they do not by
  /// themselves grant microphone, camera, or location access.
  bool get isForegroundService => name.toUpperCase().contains('FOREGROUND_SERVICE');

  /// Actual runtime data access: a dangerous permission that is not
  /// a foreground-service capability.
  bool get isRuntimeDataAccess => isDangerous && !isForegroundService;

  final String? label;
  final String? description;
  final String? group;
}
