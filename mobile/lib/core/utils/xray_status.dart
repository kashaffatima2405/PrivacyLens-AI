import '../../data/models/app_permission.dart';
import 'permission_categorizer.dart';

/// Privacy X-Ray node status (Premium §7), from real permission
/// data. Foreground-service capabilities are NOT data access and
/// are excluded here — they are shown separately.
///
/// - allowed: every requested permission in the category is granted.
/// - denied: none is granted.
/// - mixed: some granted, some not.
/// - unknown: the app could not be inspected (no permission data).
/// - notRequested: the category is not requested at all.
enum XRayStatus { allowed, denied, mixed, unknown, notRequested }

extension XRayStatusInfo on XRayStatus {
  String get label {
    switch (this) {
      case XRayStatus.allowed:
        return 'Allowed';
      case XRayStatus.denied:
        return 'Denied';
      case XRayStatus.mixed:
        return 'Mixed';
      case XRayStatus.unknown:
        return 'Unknown';
      case XRayStatus.notRequested:
        return 'Not requested';
    }
  }
}

class XRayNode {
  const XRayNode({
    required this.category,
    required this.status,
    required this.grantedCount,
    required this.requestedCount,
    required this.permissionNames,
  });

  final PermissionCategory category;
  final XRayStatus status;
  final int grantedCount;
  final int requestedCount;
  final List<String> permissionNames;
}

/// Categories shown around the phone silhouette, in display
/// order. Foreground service is deliberately absent.
const List<PermissionCategory> xRayCategories = <PermissionCategory>[
  PermissionCategory.camera,
  PermissionCategory.microphone,
  PermissionCategory.location,
  PermissionCategory.contacts,
  PermissionCategory.storage,
  PermissionCategory.sms,
  PermissionCategory.sensors,
  PermissionCategory.calendar,
  PermissionCategory.phone,
  PermissionCategory.notifications,
  PermissionCategory.network,
];

List<XRayNode> buildXRayNodes(
  List<AppPermission> permissions, {
  bool hasData = true,
}) {
  return xRayCategories.map((category) {
    final items =
        permissions
            .where((p) => categorizePermission(p.name) == category)
            .toList();
    if (!hasData) {
      return XRayNode(
        category: category,
        status: XRayStatus.unknown,
        grantedCount: 0,
        requestedCount: items.length,
        permissionNames: items.map((p) => p.name).toList(),
      );
    }
    if (items.isEmpty) {
      return XRayNode(
        category: category,
        status: XRayStatus.notRequested,
        grantedCount: 0,
        requestedCount: 0,
        permissionNames: const <String>[],
      );
    }
    final granted = items.where((p) => p.granted).length;
    final status =
        granted == items.length
            ? XRayStatus.allowed
            : granted == 0
            ? XRayStatus.denied
            : XRayStatus.mixed;
    return XRayNode(
      category: category,
      status: status,
      grantedCount: granted,
      requestedCount: items.length,
      permissionNames: items.map((p) => p.name).toList(),
    );
  }).toList();
}
