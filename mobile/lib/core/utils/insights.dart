import '../../data/models/scan_record.dart';
import 'permission_categorizer.dart';
import 'risk_scorer.dart';

/// Aggregated privacy picture from the local scan history.
/// Pure functions over [ScanRecord]s — no I/O, fully tested.
class InsightsSummary {
  const InsightsSummary({
    required this.totalScanned,
    required this.averageScore,
    required this.distribution,
    required this.needsAttentionCount,
    required this.unknownCount,
    required this.safeCount,
    required this.topCategories,
  });

  /// Apps scanned at least once.
  final int totalScanned;

  /// Average exposure score of scanned apps (0 when none).
  final int averageScore;

  /// Scanned apps per risk level.
  final Map<RiskLevel, int> distribution;

  /// Scanned apps at High or Critical.
  final int needsAttentionCount;

  /// Scanned apps whose policy was not found.
  final int unknownCount;

  /// Scanned apps at Low with no red items (approximated here as
  /// Low level — the record does not store item sections).
  final int safeCount;

  /// Sensitive categories ranked by how many scanned apps grant
  /// them, most common first.
  final List<({PermissionCategory category, int count})> topCategories;
}

InsightsSummary summarizeScans(List<ScanRecord> records) {
  // History keeps re-scans (for Before/After comparisons), so
  // aggregate the LATEST record per app — never double-count.
  final latest = <String, ScanRecord>{};
  for (final record in records) {
    final existing = latest[record.packageName];
    if (existing == null || record.scannedAt.isAfter(existing.scannedAt)) {
      latest[record.packageName] = record;
    }
  }
  records = latest.values.toList();
  if (records.isEmpty) {
    return const InsightsSummary(
      totalScanned: 0,
      averageScore: 0,
      distribution: {},
      needsAttentionCount: 0,
      unknownCount: 0,
      safeCount: 0,
      topCategories: [],
    );
  }
  var total = 0;
  var needsAttention = 0;
  var unknown = 0;
  var safe = 0;
  final distribution = <RiskLevel, int>{};
  final categoryCounts = <PermissionCategory, int>{};
  for (final record in records) {
    total += record.score;
    distribution[record.level] = (distribution[record.level] ?? 0) + 1;
    if (record.level == RiskLevel.high ||
        record.level == RiskLevel.critical) {
      needsAttention++;
    }
    if (!record.policyAvailable) unknown++;
    if (record.level == RiskLevel.low) safe++;
    for (final category in record.grantedSensitiveCategories) {
      categoryCounts[category] = (categoryCounts[category] ?? 0) + 1;
    }
  }
  final top =
      categoryCounts.entries
          .map((e) => (category: e.key, count: e.value))
          .toList()
        ..sort((a, b) => b.count.compareTo(a.count));
  return InsightsSummary(
    totalScanned: records.length,
    averageScore: total ~/ records.length,
    distribution: distribution,
    needsAttentionCount: needsAttention,
    unknownCount: unknown,
    safeCount: safe,
    topCategories: top,
  );
}
