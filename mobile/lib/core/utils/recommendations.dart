import '../../data/models/app_permission.dart';
import 'permission_categorizer.dart';
import 'risk_scorer.dart';

/// Actionable, local recommendations for one app.
///
/// Generated from real evidence only: the app's actual permissions
/// and the risk score. Never invents a problem the evidence does
/// not support, and never changes a permission itself — every
/// recommendation that touches a permission points the user to
/// Android settings to do it themselves.
class PrivacyRecommendation {
  const PrivacyRecommendation({
    required this.title,
    required this.detail,
    required this.action,
  });

  final String title;
  final String detail;

  /// What tapping the recommendation should do: 'settings' opens
  /// the app's Android settings, 'policy' opens the policy document.
  final String action;
}

List<PrivacyRecommendation> buildRecommendations(
  RiskScore risk, {
  String? policyUrl,
}) {
  final recommendations = <PrivacyRecommendation>[];
  final seenCategories = <PermissionCategory>{};
  for (final item in risk.redItems) {
    final category = item.category;
    if (!seenCategories.add(category)) continue;
    recommendations.add(
      PrivacyRecommendation(
        title: 'Review ${category.title} access',
        detail:
            '${category.title} access is granted, but the privacy policy does not explain why the app needs it. ${category.whySensitive}',
        action: 'settings',
      ),
    );
  }
  for (final item in risk.orangeItems) {
    final category = item.category;
    if (!seenCategories.add(category)) continue;
    recommendations.add(
      PrivacyRecommendation(
        title: 'Check ${category.title} access',
        detail:
            'The policy mentions ${category.title.toLowerCase()} access, but it is still sensitive. ${category.actionHint}',
        action: 'settings',
      ),
    );
  }
  // Category-specific guidance for the most sensitive granted access,
  // even when it is explained — the user should still know they can
  // turn it off.
  for (final permission in <AppPermission>[
    for (final item in risk.items)
      if (item.permission.granted && item.permission.isDangerous)
        item.permission,
  ]) {
    final category = permission.category;
    if (category == PermissionCategory.microphone &&
        !seenCategories.contains(category)) {
      seenCategories.add(category);
      recommendations.add(
        const PrivacyRecommendation(
          title: 'Disable unnecessary microphone access',
          detail:
              'The microphone is granted. If the app does not need to record sound, turn it off in Android settings.',
          action: 'settings',
        ),
      );
    }
    if (category == PermissionCategory.location &&
        !seenCategories.contains(category)) {
      seenCategories.add(category);
      recommendations.add(
        const PrivacyRecommendation(
          title: 'Review location access',
          detail:
              'Location is granted. Consider allowing it only while using the app, or turning it off.',
          action: 'settings',
        ),
      );
    }
    if (category == PermissionCategory.contacts &&
        !seenCategories.contains(category)) {
      seenCategories.add(category);
      recommendations.add(
        const PrivacyRecommendation(
          title: 'Review contacts access',
          detail:
              'Contacts are granted. Check whether the app really needs your full contact list.',
          action: 'settings',
        ),
      );
    }
  }
  if (policyUrl != null && policyUrl.isNotEmpty) {
    recommendations.add(
      const PrivacyRecommendation(
        title: 'Read the relevant privacy policy section',
        detail:
            'The policy section that explains data collection is the best place to check what the app says it does with your information.',
        action: 'policy',
      ),
    );
  } else if (!risk.policyAvailable) {
    recommendations.add(
      const PrivacyRecommendation(
        title: 'No privacy policy was found',
        detail:
            'PrivacyLens could not find an official privacy policy for this app. Be cautious about granting sensitive permissions to an app with no published policy.',
        action: 'settings',
      ),
    );
  }
  recommendations.add(
    const PrivacyRecommendation(
      title: 'Open Android application permission settings',
      detail:
          'Review or change any permission yourself in the app\'s Android settings. PrivacyLens never changes permissions for you.',
      action: 'settings',
    ),
  );
  return recommendations;
}
