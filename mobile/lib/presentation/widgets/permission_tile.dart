import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../data/models/app_permission.dart';

/// One permission row. Granted dangerous permissions are highlighted;
/// denied permissions are shown in muted text, not hidden.
class PermissionTile extends StatelessWidget {
  const PermissionTile({super.key, required this.permission});

  final AppPermission permission;

  @override
  Widget build(BuildContext context) {
    final isRisky = permission.isDangerous && permission.granted;
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor:
              isRisky
                  ? AppTheme.danger.withValues(alpha: 0.18)
                  : permission.granted
                  ? AppTheme.tealPrimary.withValues(alpha: 0.18)
                  : AppTheme.navySurfaceLight,
          child: Icon(
            permission.granted ? Icons.check : Icons.close,
            color:
                isRisky
                    ? AppTheme.danger
                    : permission.granted
                    ? AppTheme.tealBright
                    : AppTheme.textMuted,
            size: 20,
          ),
        ),
        title: Text(
          permission.shortName,
          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              permission.name,
              style: const TextStyle(color: AppTheme.textMuted, fontSize: 11),
            ),
            if (permission.description != null &&
                permission.description!.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(
                  permission.description!,
                  style: const TextStyle(
                    color: AppTheme.textMuted,
                    fontSize: 12,
                  ),
                ),
              ),
          ],
        ),
        trailing: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            _chip(
              permission.granted ? 'Granted' : 'Not granted',
              permission.granted ? AppTheme.success : AppTheme.textMuted,
            ),
            const SizedBox(height: 4),
            _chip(permission.protectionLevel, AppTheme.tealBright),
          ],
        ),
        isThreeLine: true,
      ),
    );
  }

  Widget _chip(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(label, style: TextStyle(fontSize: 11, color: color)),
    );
  }
}
