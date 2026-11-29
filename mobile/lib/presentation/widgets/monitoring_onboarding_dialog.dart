import 'package:flutter/material.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/app_theme.dart';

/// Onboarding shown the first time the user turns on new-app alerts.
/// Plain language, no jargon. Turning alerts on does NOT scan
/// anything — it only watches for new installs and tells the user.
Future<bool> showMonitoringOnboardingDialog(BuildContext context) async {
  final result = await showDialog<bool>(
    context: context,
    barrierDismissible: true,
    builder: (context) {
      return AlertDialog(
        backgroundColor: AppTheme.navySurface,
        title: const Text('Turn on new app alerts?'),
        content: const SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'What this does',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              ),
              SizedBox(height: 4),
              Text(
                'When a new app is installed, PrivacyLens will show you a '
                'message with its name. You can then choose “Check this app” '
                'or “Not now”. Nothing is checked unless you choose it.',
              ),
              SizedBox(height: 12),
              Text(
                'What stays on your phone',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              ),
              SizedBox(height: 4),
              Text(
                'The list of your apps is kept only on this phone. It is '
                'never sent anywhere, and no app is checked automatically.',
              ),
              SizedBox(height: 12),
              Text(
                'What it cannot do',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              ),
              SizedBox(height: 4),
              Text(
                'Alerts may be late, or missed, if PrivacyLens is '
                'force-stopped, or if Android delays background work. '
                'Opening the app again checks for new apps.',
              ),
              SizedBox(height: 12),
              Text(
                'You can turn alerts off at any time in Settings. Turning '
                'them off stops the background check.',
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
            child: const Text('Turn on alerts'),
          ),
        ],
      );
    },
  );
  return result ?? false;
}

/// Short limitations text reused in Settings.
class MonitoringLimitationsCard extends StatelessWidget {
  const MonitoringLimitationsCard({super.key});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Limits of new app alerts',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            Text(
              AppConstants.monitoringLimitations,
              style: const TextStyle(color: AppTheme.textMuted),
            ),
          ],
        ),
      ),
    );
  }
}
