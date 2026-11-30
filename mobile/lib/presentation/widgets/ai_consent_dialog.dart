import 'package:flutter/material.dart';

import '../../data/models/installed_app.dart';

/// Consent for the Gemini AI part of the full assessment.
///
/// This is separate from the scan consent and the policy-discovery
/// consent, because it sends data to Google's cloud AI. The user
/// chooses one of three options:
/// - "Yes, use Gemini AI" — sends this app's permissions and the
///   retrieved policy/terms to Gemini via the backend.
/// - "Local analysis only" — the assessment still runs, with the
///   local score and findings, but nothing is sent to Gemini.
/// - "Cancel" — nothing runs at all.
///
/// What is sent to Gemini (only with "Yes"): this ONE app's name,
/// package name, its permission list, and the retrieved policy /
/// terms text. Never the installed-app list, never photos,
/// messages, files, or other apps.
Future<bool?> showAiConsentDialog(
  BuildContext context,
  InstalledApp app,
) {
  return showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder:
        (context) => AlertDialog(
          title: const Text('Use Gemini AI for this assessment?'),
          content: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'PrivacyLens can ask Gemini (Google\'s AI) to analyse '
                  '${app.appName} for you.',
                ),
                const SizedBox(height: 12),
                const Text(
                  'What would be sent to Google, only if you say yes:',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 4),
                const Text(
                  '• This app\'s name and package name\n'
                  '• Its permission list (what it can access)\n'
                  '• The privacy policy and terms text found for it',
                ),
                const SizedBox(height: 12),
                const Text(
                  'What is never sent:',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 4),
                const Text(
                  '• Your list of installed apps\n'
                  '• Photos, messages, files, or other apps\n'
                  '• Passwords or personal content',
                ),
                const SizedBox(height: 12),
                const Text(
                  'Gemini\'s findings are checked against the real '
                  'evidence and labelled as AI findings. If Gemini is '
                  'unavailable, you still get the full local analysis.',
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Local analysis only'),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(null),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Yes, use Gemini AI'),
            ),
          ],
        ),
  );
}
