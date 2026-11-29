import 'dart:convert';

import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../data/models/installed_app.dart';

/// One row in the installed-apps list. Shows the real icon when
/// Kotlin could load one, otherwise a teal letter tile — never a
/// fake or stock icon for a different app.
class AppListTile extends StatelessWidget {
  const AppListTile({super.key, required this.app, required this.onTap});

  final InstalledApp app;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: ListTile(
        leading: _buildIcon(),
        title: Text(
          app.appName.isEmpty ? app.packageName : app.appName,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Text(
          app.packageName,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(color: AppTheme.textMuted, fontSize: 12),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (app.isSystemApp)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: AppTheme.navySurfaceLight,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: AppTheme.tealPrimary),
                ),
                child: const Text(
                  'System',
                  style: TextStyle(fontSize: 11, color: AppTheme.tealBright),
                ),
              ),
            const SizedBox(width: 4),
            const Icon(Icons.chevron_right, color: AppTheme.textMuted),
          ],
        ),
        onTap: onTap,
      ),
    );
  }

  Widget _buildIcon() {
    if (app.hasIcon) {
      try {
        return ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: Image.memory(
            base64Decode(app.iconBase64!),
            width: 44,
            height: 44,
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => _fallbackTile(),
          ),
        );
      } catch (_) {
        return _fallbackTile();
      }
    }
    return _fallbackTile();
  }

  Widget _fallbackTile() {
    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        color: AppTheme.tealPrimary,
        borderRadius: BorderRadius.circular(10),
      ),
      alignment: Alignment.center,
      child: Text(
        app.fallbackLetter,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 20,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}
