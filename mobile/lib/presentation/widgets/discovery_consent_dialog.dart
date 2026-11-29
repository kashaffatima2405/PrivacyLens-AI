import 'package:flutter/material.dart';

import '../../data/models/installed_app.dart';

/// Informed approval before ANY app data leaves the phone.
///
/// Shown before a policy discovery request. It states, in plain
/// language, exactly what will be sent (this one app's name and
/// package name — never the full installed-app list), where it goes
/// (the backend URL shown here), and that nothing is stored.
/// "Not now" sends nothing.
Future<bool> showDiscoveryConsentDialog(
  BuildContext context,
  InstalledApp app,
  String backendUrl,
) async {
  final result = await showDialog<bool>(
    context: context,
    barrierDismissible: true,
    builder:
        (context) => AlertDialog(
          title: Text('Check ${app.appName}\'s privacy documents?'),
          content: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                const Text(
                  'PrivacyLens will look up this app\'s official Privacy '
                  'Policy and Terms on the Google Play Store.',
                ),
                const SizedBox(height: 12),
                const Text(
                  'What will be sent:',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 4),
                Text('• This app\'s name: ${app.appName}'),
                Text('• This app\'s package name: ${app.packageName}'),
                const SizedBox(height: 12),
                const Text(
                  'What will NOT be sent:',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 4),
                const Text('• Your list of installed apps'),
                const Text('• Your photos, messages, or files'),
                const Text('• Anything about any other app'),
                const SizedBox(height: 12),
                Text('Sent to: $backendUrl'),
                const SizedBox(height: 8),
                const Text(
                  'The backend only fetches public pages. It does not '
                  'store your documents or this app\'s details.',
                ),
              ],
            ),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Not now'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Yes, check this app'),
            ),
          ],
        ),
  );
  return result ?? false;
}
