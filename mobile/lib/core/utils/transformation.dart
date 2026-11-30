import '../../data/models/scan_record.dart';
import 'permission_categorizer.dart';

/// Privacy Transformation (Premium §11): a Before vs After
/// comparison from real scan history, using the same scoring
/// rules for both scans.
///
/// An improvement is shown ONLY when the newer score is actually
/// lower. A permission change never guarantees security — the
/// card says what changed, not that the phone is now safe.
class TransformationResult {
  const TransformationResult({
    required this.before,
    required this.after,
    required this.delta,
    required this.improved,
    required this.categoriesRemoved,
    required this.categoriesAdded,
    required this.remainingConcerns,
    required this.policyImproved,
  });

  final ScanRecord before;
  final ScanRecord after;

  /// Points of exposure removed (positive when improved).
  final int delta;
  final bool improved;

  /// Sensitive categories granted before but not now.
  final List<PermissionCategory> categoriesRemoved;

  /// Sensitive categories granted now but not before.
  final List<PermissionCategory> categoriesAdded;

  /// Sensitive categories still granted after the change.
  final List<PermissionCategory> remainingConcerns;

  /// True when a policy was missing before and is available now.
  final bool policyImproved;
}

TransformationResult? compareScans({
  required ScanRecord previous,
  required ScanRecord current,
}) {
  if (previous.packageName != current.packageName) return null;
  if (!current.scannedAt.isAfter(previous.scannedAt)) return null;
  final removed =
      previous.grantedSensitiveCategories
          .where((c) => !current.grantedSensitiveCategories.contains(c))
          .toList();
  final added =
      current.grantedSensitiveCategories
          .where((c) => !previous.grantedSensitiveCategories.contains(c))
          .toList();
  return TransformationResult(
    before: previous,
    after: current,
    delta: previous.score - current.score,
    improved: current.score < previous.score,
    categoriesRemoved: removed,
    categoriesAdded: added,
    remainingConcerns: current.grantedSensitiveCategories,
    policyImproved: !previous.policyAvailable && current.policyAvailable,
  );
}

/// The most recent older record for the same app, if any.
ScanRecord? findPreviousRecord(
  List<ScanRecord> records,
  ScanRecord current,
) {
  ScanRecord? best;
  for (final record in records) {
    if (record.packageName != current.packageName) continue;
    if (!record.scannedAt.isBefore(current.scannedAt)) continue;
    if (best == null || record.scannedAt.isAfter(best.scannedAt)) {
      best = record;
    }
  }
  return best;
}

/// Every genuine improvement in the history (latest scan per
/// app compared with its previous scan), newest first.
List<TransformationResult> recentImprovements(List<ScanRecord> records) {
  final byPackage = <String, List<ScanRecord>>{};
  for (final record in records) {
    byPackage.putIfAbsent(record.packageName, () => <ScanRecord>[]).add(record);
  }
  final results = <TransformationResult>[];
  for (final list in byPackage.values) {
    if (list.length < 2) continue;
    list.sort((a, b) => b.scannedAt.compareTo(a.scannedAt));
    final comparison = compareScans(previous: list[1], current: list[0]);
    if (comparison != null && comparison.improved) {
      results.add(comparison);
    }
  }
  results.sort((a, b) => b.after.scannedAt.compareTo(a.after.scannedAt));
  return results;
}
