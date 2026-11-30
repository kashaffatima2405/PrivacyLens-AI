import '../../core/utils/permission_categorizer.dart';
import '../../core/utils/risk_scorer.dart';

/// A completed app assessment, kept on the phone only.
/// Recorded when an assessment finishes; used by Home (recent
/// scans, privacy overview) and Insights (distribution, top
/// concerns). Nothing here leaves the phone.
class ScanRecord {
  const ScanRecord({
    required this.appName,
    required this.packageName,
    required this.score,
    required this.level,
    required this.grantedSensitiveCategories,
    required this.policyAvailable,
    required this.scannedAt,
  });

  final String appName;
  final String packageName;
  final int score;
  final RiskLevel level;

  /// Sensitive categories with at least one granted permission.
  final List<PermissionCategory> grantedSensitiveCategories;
  final bool policyAvailable;
  final DateTime scannedAt;

  Map<String, dynamic> toMap() => <String, dynamic>{
    'appName': appName,
    'packageName': packageName,
    'score': score,
    'level': level.name,
    'categories':
        grantedSensitiveCategories.map((c) => c.name).toList(),
    'policyAvailable': policyAvailable,
    'scannedAt': scannedAt.toIso8601String(),
  };

  factory ScanRecord.fromMap(Map<String, dynamic> map) {
    final levelName = map['level'] as String? ?? 'low';
    final level = RiskLevel.values.firstWhere(
      (l) => l.name == levelName,
      orElse: () => RiskLevel.low,
    );
    final categories = <PermissionCategory>[];
    final raw = map['categories'];
    if (raw is List) {
      for (final entry in raw) {
        final name = entry.toString();
        for (final category in PermissionCategory.values) {
          if (category.name == name) categories.add(category);
        }
      }
    }
    DateTime scannedAt;
    try {
      scannedAt = DateTime.parse(map['scannedAt'] as String? ?? '');
    } catch (_) {
      scannedAt = DateTime.now();
    }
    return ScanRecord(
      appName: map['appName'] as String? ?? '',
      packageName: map['packageName'] as String? ?? '',
      score: (map['score'] as num?)?.toInt() ?? 0,
      level: level,
      grantedSensitiveCategories: categories,
      policyAvailable: map['policyAvailable'] as bool? ?? false,
      scannedAt: scannedAt,
    );
  }

  /// Builds a record from a finished local risk score.
  factory ScanRecord.fromScore({
    required String appName,
    required String packageName,
    required RiskScore score,
    DateTime? scannedAt,
  }) {
    final categories = <PermissionCategory>{};
    for (final item in score.items) {
      if (item.permission.granted &&
          item.permission.isDangerous &&
          item.category.isSensitive) {
        categories.add(item.category);
      }
    }
    return ScanRecord(
      appName: appName,
      packageName: packageName,
      score: score.score,
      level: score.level,
      grantedSensitiveCategories: categories.toList(),
      policyAvailable: score.policyAvailable,
      scannedAt: scannedAt ?? DateTime.now(),
    );
  }
}
