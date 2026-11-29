import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/permission_explainer.dart';
import '../../data/models/app_permission.dart';

/// One permission row, in plain language.
/// Shows what the permission allows and whether it is turned on,
/// in words a non-technical user can understand. The raw Android
/// name is NOT shown here — it lives in Advanced Details.
class PermissionTile extends StatelessWidget {
  const PermissionTile({super.key, required this.permission});

  final AppPermission permission;

  @override
  Widget build(BuildContext context) {
    final isSensitiveGranted = permission.isDangerous && permission.granted;
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor:
              isSensitiveGranted
                  ? AppTheme.danger.withValues(alpha: 0.18)
                  : permission.granted
                  ? AppTheme.tealPrimary.withValues(alpha: 0.18)
                  : AppTheme.navySurfaceLight,
          child: Icon(
            permission.granted ? Icons.check : Icons.close,
            color:
                isSensitiveGranted
                    ? AppTheme.danger
                    : permission.granted
                    ? AppTheme.tealBright
                    : AppTheme.textMuted,
            size: 20,
          ),
        ),
        title: Text(
          _friendlyName(permission),
          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
        ),
        subtitle: Text(
          explainPermission(permission),
          style: const TextStyle(color: AppTheme.textMuted, fontSize: 13),
        ),
        trailing: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color:
                (permission.granted
                        ? AppTheme.success
                        : AppTheme.textMuted)
                    .withValues(alpha: 0.15),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(
            permission.granted ? 'Allowed' : 'Not allowed',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color:
                  permission.granted ? AppTheme.success : AppTheme.textMuted,
            ),
          ),
        ),
        isThreeLine: false,
      ),
    );
  }

  /// Turns e.g. ACCESS_FINE_LOCATION into "Access fine location".
  /// The raw name stays available in Advanced Details.
  static String _friendlyName(AppPermission permission) {
    final label = permission.label;
    if (label != null && label.trim().isNotEmpty) return label.trim();
    final short = permission.shortName.toLowerCase().replaceAll('_', ' ');
    if (short.isEmpty) return permission.shortName;
    return short[0].toUpperCase() + short.substring(1);
  }
}
