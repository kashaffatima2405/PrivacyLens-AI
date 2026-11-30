import 'package:flutter_test/flutter_test.dart';
import 'package:privacylens/core/utils/insights.dart';
import 'package:privacylens/core/utils/permission_categorizer.dart';
import 'package:privacylens/core/utils/risk_scorer.dart';
import 'package:privacylens/data/models/scan_record.dart';

/// Tests the Insights aggregation (Phase 8): distribution,
/// averages, and top categories over the local scan history.
void main() {
  ScanRecord record({
    required String name,
    required int score,
    required List<PermissionCategory> categories,
    bool policyAvailable = true,
  }) {
    return ScanRecord(
      appName: name,
      packageName: 'com.example.${name.toLowerCase()}',
      score: score,
      level: riskLevelForScore(score),
      grantedSensitiveCategories: categories,
      policyAvailable: policyAvailable,
      scannedAt: DateTime(2026, 11, 30),
    );
  }

  test('empty history gives a zero summary', () {
    final summary = summarizeScans(const []);
    expect(summary.totalScanned, 0);
    expect(summary.averageScore, 0);
    expect(summary.needsAttentionCount, 0);
    expect(summary.topCategories, isEmpty);
  });

  test('distribution and average are computed', () {
    final summary = summarizeScans([
      record(name: 'A', score: 10, categories: const [PermissionCategory.camera]),
      record(name: 'B', score: 60, categories: const [PermissionCategory.camera, PermissionCategory.location]),
      record(name: 'C', score: 90, categories: const [PermissionCategory.location], policyAvailable: false),
    ]);
    expect(summary.totalScanned, 3);
    expect(summary.averageScore, 53); // (10+60+90)/3 = 53
    expect(summary.distribution[RiskLevel.low], 1);
    expect(summary.distribution[RiskLevel.high], 1);
    expect(summary.distribution[RiskLevel.critical], 1);
    expect(summary.needsAttentionCount, 2);
    expect(summary.unknownCount, 1);
    expect(summary.safeCount, 1);
  });

  test('top categories are ranked most common first', () {
    final summary = summarizeScans([
      record(name: 'A', score: 20, categories: const [PermissionCategory.location]),
      record(name: 'B', score: 30, categories: const [PermissionCategory.location, PermissionCategory.camera]),
      record(name: 'C', score: 40, categories: const [PermissionCategory.location, PermissionCategory.camera, PermissionCategory.contacts]),
    ]);
    expect(summary.topCategories.first.category, PermissionCategory.location);
    expect(summary.topCategories.first.count, 3);
    expect(summary.topCategories[1].category, PermissionCategory.camera);
    expect(summary.topCategories[1].count, 2);
  });
}
