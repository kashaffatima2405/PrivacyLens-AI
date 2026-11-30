import '../../data/models/app_permission.dart';
import 'permission_categorizer.dart';

/// Deterministic, evidence-based privacy exposure scoring.
///
/// This is the Dart mirror of backend/app/risk/scorer.py. The two
/// must stay in sync: same category weights, same level bands, same
/// section rules. Tests in both languages pin the same cases.
///
/// The score is a privacy EXPOSURE score (0-100), not a probability
/// of hacking or data theft. It measures how much sensitive access
/// an app currently has, and whether its policy explains that access.
///
/// Rules (see docs/RISK_SCORING.md):
/// - Only GRANTED permissions with protection level "dangerous"
///   (runtime permissions) add points, weighted by category.
///   Normal permissions are granted automatically by Android and add
///   0 points. Signature / system permissions are managed by Android
///   and add 0 points. Not-granted permissions add 0 points.
/// - Weights are AGGREGATED BY CATEGORY: several permissions for
///   the same capability (e.g. ACCESS_FINE_LOCATION and
///   ACCESS_COARSE_LOCATION) count ONCE, at the category weight.
///   Score = min(100, sum over categories of the category weight).
/// - Foreground-service permissions (FOREGROUND_SERVICE_*) are a
///   capability, not data access, and never add points.
/// - Levels: 0-24 Low, 25-49 Moderate, 50-74 High, 75-100 Critical.
/// - Sections, per granted dangerous permission:
///   * policy explains its purpose -> orange (potential concern)
///   * policy was found and read but does NOT mention it -> red
///   * no policy document was available to check -> grey (unknown)
///   Not-granted dangerous and granted normal permissions are green.
/// Missing evidence stays unknown (grey), never safe, never malicious.
enum RiskLevel { low, moderate, high, critical }

extension RiskLevelLabel on RiskLevel {
  String get label {
    switch (this) {
      case RiskLevel.low:
        return 'Low';
      case RiskLevel.moderate:
        return 'Moderate';
      case RiskLevel.high:
        return 'High';
      case RiskLevel.critical:
        return 'Critical';
    }
  }

  String get explanation {
    switch (this) {
      case RiskLevel.low:
        return 'This app currently has little access to private information.';
      case RiskLevel.moderate:
        return 'This app has some access to private information. Worth a quick look.';
      case RiskLevel.high:
        return 'This app has a lot of access to private information. Review it.';
      case RiskLevel.critical:
        return 'This app has very broad access to private information. Review it carefully.';
    }
  }
}

RiskLevel riskLevelForScore(int score) {
  if (score <= 24) return RiskLevel.low;
  if (score <= 49) return RiskLevel.moderate;
  if (score <= 74) return RiskLevel.high;
  return RiskLevel.critical;
}

enum RiskSection { red, orange, green, grey }

extension RiskSectionLabel on RiskSection {
  String get label {
    switch (this) {
      case RiskSection.red:
        return 'Needs attention';
      case RiskSection.orange:
        return 'Potential concern';
      case RiskSection.green:
        return 'Low risk';
      case RiskSection.grey:
        return 'Unknown';
    }
  }
}

/// Weight per category, for a GRANTED dangerous permission.
/// Must match backend/app/risk/scorer.py CATEGORY_WEIGHTS.
const Map<PermissionCategory, int> categoryWeights = <PermissionCategory, int>{
  PermissionCategory.location: 15,
  PermissionCategory.sms: 12,
  PermissionCategory.camera: 12,
  PermissionCategory.microphone: 12,
  PermissionCategory.contacts: 10,
  PermissionCategory.phone: 10,
  PermissionCategory.storage: 8,
  PermissionCategory.sensors: 8,
  PermissionCategory.calendar: 6,
  PermissionCategory.other: 4,
  PermissionCategory.notifications: 2,
  PermissionCategory.network: 1,
  PermissionCategory.foregroundService: 0,
};

/// Keywords used to decide whether a policy/terms text explains a
/// category's purpose. Must match the backend scorer.
const Map<PermissionCategory, List<String>> categoryKeywords =
    <PermissionCategory, List<String>>{
  PermissionCategory.location: <String>[
    'location',
    'gps',
    'geolocation',
    'precise location',
  ],
  PermissionCategory.camera: <String>['camera', 'photo', 'video recording'],
  PermissionCategory.microphone: <String>[
    'microphone',
    'audio recording',
    'voice recording',
  ],
  PermissionCategory.contacts: <String>['contact', 'address book'],
  PermissionCategory.storage: <String>['photo', 'file', 'storage', 'media'],
  PermissionCategory.phone: <String>['phone call', 'call log', 'telephone'],
  PermissionCategory.sms: <String>['sms', 'text message', 'mms'],
  PermissionCategory.calendar: <String>['calendar', 'event'],
  PermissionCategory.sensors: <String>[
    'sensor',
    'heart rate',
    'health data',
    'body',
  ],
  PermissionCategory.notifications: <String>['notification'],
  PermissionCategory.network: <String>['internet', 'network'],
  PermissionCategory.foregroundService: <String>[],
  PermissionCategory.other: <String>[],
};

extension PermissionCategorySensitivity on PermissionCategory {
  /// Why this kind of access may be sensitive, in plain language.
  /// Must match backend/app/risk/scorer.py CATEGORY_WHY_SENSITIVE.
  String get whySensitive {
    switch (this) {
      case PermissionCategory.location:
        return 'Location can reveal where you live, work, and go every day.';
      case PermissionCategory.camera:
        return 'The camera can see what is around you and who is with you.';
      case PermissionCategory.microphone:
        return 'The microphone can hear conversations and sounds around you.';
      case PermissionCategory.contacts:
        return 'Contacts reveal who you know and how to reach them.';
      case PermissionCategory.storage:
        return 'Photos and files can contain private images and documents.';
      case PermissionCategory.phone:
        return 'Phone access can reveal who you call and when.';
      case PermissionCategory.sms:
        return 'Messages can contain private conversations and login codes.';
      case PermissionCategory.calendar:
        return 'Calendar events can reveal your plans and appointments.';
      case PermissionCategory.sensors:
        return 'Body sensors can reveal health information.';
      case PermissionCategory.notifications:
        return 'Notifications can show message previews on your screen.';
      case PermissionCategory.network:
        return 'Internet access lets the app send and receive data.';
      case PermissionCategory.foregroundService:
        return 'A foreground service lets the app keep running while you use '
            'other apps. It does not by itself give access to the '
            'microphone, camera, or location.';
      case PermissionCategory.other:
        return 'This permission accesses other phone features.';
    }
  }

  /// What the user can do about this access.
  String get actionHint {
    switch (this) {
      case PermissionCategory.location:
        return 'Review location access — allow it only while using the app, or turn it off.';
      case PermissionCategory.microphone:
        return 'Turn off microphone access if the app does not need to record sound.';
      case PermissionCategory.camera:
        return 'Turn off camera access if the app does not need photos or video.';
      case PermissionCategory.contacts:
        return 'Review contacts access — the app may not need your full contact list.';
      case PermissionCategory.storage:
        return 'Check whether the app needs access to all photos, or only selected ones.';
      case PermissionCategory.phone:
        return 'Review phone access in Android settings.';
      case PermissionCategory.sms:
        return 'Review message access — messages can contain login codes.';
      case PermissionCategory.calendar:
        return 'Review calendar access in Android settings.';
      case PermissionCategory.sensors:
        return 'Review body sensor access in Android settings.';
      case PermissionCategory.notifications:
        return 'Turn off notifications if you do not want alerts from this app.';
      case PermissionCategory.network:
        return 'Internet access is needed by most apps to work. No action needed.';
      case PermissionCategory.foregroundService:
        return 'No action needed — a foreground service alone does not record sound or track location.';
      case PermissionCategory.other:
        return 'Review this permission in Android settings.';
    }
  }
}

/// True if the policy/terms text mentions the category's purpose,
/// false if there IS text but it does not mention it, null if there
/// is no document text at all to check.
bool? policyExplainsCategory(
  PermissionCategory category,
  String policyText,
  String termsText,
) {
  final combined = '$policyText\n$termsText'.trim();
  if (combined.isEmpty) return null;
  final low = combined.toLowerCase();
  final keywords = categoryKeywords[category] ?? const <String>[];
  return keywords.any((k) => low.contains(k));
}

class RiskItem {
  const RiskItem({
    required this.permission,
    required this.section,
    required this.weight,
    required this.policyExplains,
    required this.policyNote,
  });

  final AppPermission permission;
  final RiskSection section;
  final int weight;

  /// True/false when a policy was available to check, null when
  /// there was no document at all.
  final bool? policyExplains;
  final String policyNote;

  PermissionCategory get category => permission.category;
}

class RiskScore {
  const RiskScore({
    required this.score,
    required this.level,
    required this.items,
    required this.policyAvailable,
  });

  final int score;
  final RiskLevel level;
  final List<RiskItem> items;

  /// True when a policy/terms document was actually retrieved.
  final bool policyAvailable;

  List<RiskItem> get redItems =>
      items.where((i) => i.section == RiskSection.red).toList();
  List<RiskItem> get orangeItems =>
      items.where((i) => i.section == RiskSection.orange).toList();
  List<RiskItem> get greenItems =>
      items.where((i) => i.section == RiskSection.green).toList();
  List<RiskItem> get greyItems =>
      items.where((i) => i.section == RiskSection.grey).toList();
  int get grantedDangerousCount =>
      items
          .where((i) => i.permission.granted && i.permission.isDangerous)
          .length;
}

RiskScore scorePermissions(
  List<AppPermission> permissions, {
  String policyText = '',
  String termsText = '',
  bool policyAvailable = false,
  bool policyComplete = false,
}) {
  var total = 0;
  final countedCategories = <PermissionCategory>{};
  final items = <RiskItem>[];
  for (final perm in permissions) {
    final category = perm.category;
    // Category aggregation: the first granted dangerous permission
    // in a category carries the weight; further permissions for
    // the same capability carry 0 and are marked counted-once.
    var weight = 0;
    var duplicate = false;
    if (perm.granted && perm.isDangerous) {
      if (!countedCategories.contains(category)) {
        countedCategories.add(category);
        weight = categoryWeights[category] ?? 4;
        total += weight;
      } else {
        duplicate = true;
      }
    }
    RiskSection section;
    bool? explains;
    String policyNote;
    if (perm.granted && perm.isDangerous) {
      explains = policyExplainsCategory(category, policyText, termsText);
      if (!policyAvailable) {
        section = RiskSection.grey;
        policyNote =
            'No privacy policy could be found to check, so it is unknown whether the developer explains this access.';
      } else if (!policyComplete) {
        section = RiskSection.grey;
        policyNote =
            'The retrieved policy document was only partly read, so it is unknown whether the developer explains this access — the absence of a mention in a partial document is not proof.';
      } else if (explains == true) {
        section = RiskSection.orange;
        policyNote =
            'The privacy policy or terms mention this kind of access, so the purpose is at least partly explained.';
      } else {
        section = RiskSection.red;
        policyNote =
            'The privacy policy and terms were found and read, but they do not explain why the app needs this access.';
      }
    } else if (perm.granted && category == PermissionCategory.foregroundService) {
      section = RiskSection.green;
      explains = null;
      policyNote =
          'This is a foreground-service capability: it lets the app keep running in the background for a task. It does not by itself give access to the microphone, camera, or location.';
    } else if (perm.granted) {
      section = RiskSection.green;
      explains = null;
      policyNote =
          perm.protectionLevel == 'normal'
              ? 'This permission is granted automatically by Android for basic function; it does not by itself give access to private information.'
              : 'This permission is managed by Android itself.';
    } else {
      section = RiskSection.green;
      explains = null;
      policyNote =
          'This permission is not granted, so the app cannot use it right now.';
    }
    if (duplicate) {
      policyNote +=
          ' Same capability as another permission in this category; counted once in the score.';
    }
    items.add(
      RiskItem(
        permission: perm,
        section: section,
        weight: weight,
        policyExplains: explains,
        policyNote: policyNote,
      ),
    );
  }
  final score = total > 100 ? 100 : total;
  return RiskScore(
    score: score,
    level: riskLevelForScore(score),
    items: items,
    policyAvailable: policyAvailable,
  );
}
