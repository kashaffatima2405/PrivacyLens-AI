import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../data/models/installed_app.dart';

/// Explicit consent dialog. Nothing is scanned until the user taps
/// "Scan Now". Tapping "Cancel", the back button, or outside the
/// dialog returns false and no permission inspection happens.
/// This is a Phase 1 hard rule, not a UI preference.
Future<bool> showScanConsentDialog(
  BuildContext context,
  InstalledApp app,
) async {
  final result = await showDialog<bool>(
    context: context,
    barrierDismissible: true,
    builder: (context) {
      return AlertDialog(
        backgroundColor: AppTheme.navySurface,
        title: Text('Scan ${app.appName}?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              app.packageName,
              style: const TextStyle(
                color: AppTheme.textMuted,
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 12),
            const Text(
              'PrivacyLens will read ONLY this app\u2019s requested and '
              'granted Android permissions, using PackageManager on this device.',
            ),
            const SizedBox(height: 8),
            const Text(
              'It will NOT read your files, photos, messages, contacts, '
              'location, or any other personal data. No data leaves the '
              'device in Phase 1, and no Gemini or policy check runs yet.',
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Scan Now'),
          ),
        ],
      );
    },
  );
  return result ?? false;
}
