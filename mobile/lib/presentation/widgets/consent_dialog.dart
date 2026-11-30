import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../data/models/installed_app.dart';

/// Explicit consent dialog, in plain language for ordinary users.
/// Nothing is checked until the user taps "Check this app".
/// Tapping "Not now", the back button, or outside the dialog
/// returns false and no permission inspection happens.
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
        title: Text('Check ${app.appName}?'),
        content: SingleChildScrollView(
          child: Column(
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
              'PrivacyLens will look at what this app is allowed to do '
              'on your phone — for example, whether it can use your '
              'camera, location, or contacts.',
              style: TextStyle(fontSize: 16),
            ),
            const SizedBox(height: 8),
            const Text(
              'It will NOT look at your photos, messages, or files, and '
              'it will NOT send anything anywhere. This check happens '
              'only on your phone.',
              style: TextStyle(fontSize: 16),
            ),
            const SizedBox(height: 8),
              const Text(
                'You can change the app\u2019s permissions yourself afterwards, '
                'in its Android settings.',
                style: TextStyle(color: AppTheme.textMuted),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Not now'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Check this app'),
          ),
        ],
      );
    },
  );
  return result ?? false;
}
