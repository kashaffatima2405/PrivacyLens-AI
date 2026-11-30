import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/l10n/app_strings.dart';
import '../../core/l10n/explanation_language.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/insights.dart';
import '../../core/utils/permission_categorizer.dart';
import '../../core/utils/risk_scorer.dart';
import '../../core/utils/transformation.dart';
import '../../data/models/scan_record.dart';
import '../../data/services/preferences_service.dart';
import '../../data/services/scan_history_service.dart';
import '../widgets/state_widgets.dart';
import '../widgets/visual_widgets.dart';

/// Insights tab (Premium §17): the privacy picture across every
/// app you have checked — exposure doughnut, most common access,
/// apps needing review, policy verification, exposure trend over
/// time, and recent improvements. Everything is derived from the
/// local scan history; nothing leaves the phone, and no chart is
/// drawn from fake values.
///
/// Empty state first: with no scans yet, the tab explains what it
/// will show and points at the Apps tab.
class InsightsScreen extends StatefulWidget {
  const InsightsScreen({super.key, required this.onGoToApps});

  final VoidCallback onGoToApps;

  @override
  State<InsightsScreen> createState() => _InsightsScreenState();
}

class _InsightsScreenState extends State<InsightsScreen> {
  final ScanHistoryService _history = ScanHistoryService();
  final PreferencesService _prefs = PreferencesService();

  List<ScanRecord> _records = <ScanRecord>[];
  ExplanationLanguage _language = ExplanationLanguage.english;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final records = await _history.getRecords();
    final language = await _prefs.getLanguage();
    if (!mounted) return;
    setState(() {
      _records = records;
      _language = language;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Insights')),
      body:
          _loading
              ? const LoadingState(message: 'Loading your insights…')
              : _records.isEmpty
              ? _emptyState()
              : _buildInsights(),
    );
  }

  Widget _emptyState() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: <Widget>[
        const SizedBox(height: 24),
        const Icon(
          Icons.insights_outlined,
          size: 64,
          color: AppTheme.neonTurquoise,
        ),
        const SizedBox(height: 16),
        const Text(
          'No insights yet',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        const Text(
          'Check a few apps and this tab will show your privacy picture: which apps need a look, what they can access most, and what is still unknown.',
          textAlign: TextAlign.center,
          style: TextStyle(color: AppTheme.textSecondary),
        ),
        const SizedBox(height: 20),
        ElevatedButton.icon(
          onPressed: widget.onGoToApps,
          icon: const Icon(Icons.apps),
          label: const Text('Check an app'),
        ),
      ],
    );
  }

  Widget _buildInsights() {
    final summary = summarizeScans(_records);
    final improvements = recentImprovements(_records);
    final trend = _trendByDay(_records);
    final latest = <String, ScanRecord>{};
    for (final record in _records) {
      final existing = latest[record.packageName];
      if (existing == null || record.scannedAt.isAfter(existing.scannedAt)) {
        latest[record.packageName] = record;
      }
    }
    final needingReview =
        latest.values
            .where(
              (r) =>
                  r.level == RiskLevel.high || r.level == RiskLevel.critical,
            )
            .toList()
          ..sort((a, b) => b.score.compareTo(a.score));
    final policyFound =
        latest.values.where((r) => r.policyAvailable).length;
    final policyUnknown = latest.length - policyFound;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: <Widget>[
        Container(
          decoration: AppTheme.glassDecoration(radius: 22),
          padding: const EdgeInsets.all(16),
          child: Row(
            children: <Widget>[
              _ExposureDoughnut(summary: summary),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const Text(
                      'Average exposure',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Across ${summary.totalScanned} checked apps. '
                      'This is exposure, not a chance of being hacked.',
                      style: const TextStyle(
                        color: AppTheme.textSecondary,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '${summary.safeCount} look calm · ${summary.needsAttentionCount} need a look',
                      style: const TextStyle(fontSize: 13),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        const SectionHeader(title: 'Checked apps by risk'),
        const SizedBox(height: 8),
        Container(
          decoration: AppTheme.cardDecoration(),
          padding: const EdgeInsets.all(14),
          child: Column(
            children: <Widget>[
              for (final level in RiskLevel.values)
                InsightBarRow(
                  label: level.label,
                  count: summary.distribution[level] ?? 0,
                  total: summary.totalScanned,
                  color: AppTheme.colorForLevel(level.label),
                ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        const SectionHeader(title: 'Most common access'),
        const SizedBox(height: 8),
        if (summary.topCategories.isEmpty)
          Container(
            decoration: AppTheme.cardDecoration(),
            padding: const EdgeInsets.all(14),
            child: const Text(
              'No sensitive access granted in the apps you checked.',
              style: TextStyle(color: AppTheme.textSecondary),
            ),
          )
        else
          ...summary.topCategories.take(5).map((entry) {
            final category = entry.category;
            return CategoryChipRow(
              icon: category.icon,
              title: AppStrings.get(_categoryKey(category), _language),
              statusLine:
                  'Granted in ${entry.count} of ${summary.totalScanned} checked apps',
              isOn: true,
              riskColor: AppTheme.warning,
            );
          }),
        const SizedBox(height: 16),
        const SectionHeader(title: 'Apps needing review'),
        const SizedBox(height: 8),
        if (needingReview.isEmpty)
          Container(
            decoration: AppTheme.cardDecoration(),
            padding: const EdgeInsets.all(14),
            child: const Text(
              'Nothing needs a review right now — no checked app is High or Critical.',
              style: TextStyle(color: AppTheme.textSecondary),
            ),
          )
        else
          ...needingReview.map(
            (record) => ListTile(
              contentPadding: EdgeInsets.zero,
              leading: CircleAvatar(
                backgroundColor: AppTheme.colorForLevel(
                  record.level.label,
                ).withValues(alpha: 0.2),
                child: Text(
                  '${record.score}',
                  style: TextStyle(
                    color: AppTheme.colorForLevel(record.level.label),
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
              ),
              title: Text(record.appName),
              subtitle: Text('${record.level.label} exposure'),
            ),
          ),
        const SizedBox(height: 16),
        const SectionHeader(title: 'Policy verification'),
        const SizedBox(height: 8),
        Container(
          decoration: AppTheme.cardDecoration(),
          padding: const EdgeInsets.all(14),
          child: Column(
            children: <Widget>[
              InsightBarRow(
                label: 'Policy found',
                count: policyFound,
                total: latest.length,
                color: AppTheme.riskLow,
              ),
              InsightBarRow(
                label: 'Policy unknown',
                count: policyUnknown,
                total: latest.length,
                color: AppTheme.riskUnknown,
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        const SectionHeader(title: 'Exposure trend'),
        const SizedBox(height: 8),
        _TrendCard(trend: trend),
        const SizedBox(height: 16),
        const SectionHeader(title: 'Recent improvements'),
        const SizedBox(height: 8),
        if (improvements.isEmpty)
          Container(
            decoration: AppTheme.cardDecoration(),
            padding: const EdgeInsets.all(14),
            child: const Text(
              'No improvements yet. When you turn off an unnecessary permission in Android Settings and re-scan, the improvement shows here.',
              style: TextStyle(color: AppTheme.textSecondary),
            ),
          )
        else
          ...improvements.take(3).map(
            (improvement) => Card(
              child: ListTile(
                leading: const Icon(
                  Icons.trending_down,
                  color: AppTheme.riskLow,
                ),
                title: Text(improvement.after.appName),
                subtitle: Text(
                  '${improvement.before.score} → ${improvement.after.score} (−${improvement.delta} points)',
                ),
              ),
            ),
          ),
        const SizedBox(height: 16),
        Row(
          children: <Widget>[
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () async {
                  await _history.clear();
                  await _load();
                },
                icon: const Icon(Icons.delete_outline),
                label: const Text('Clear scan history'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        const Text(
          'Scan history is stored only on this phone. Clearing it also clears these insights.',
          style: TextStyle(color: AppTheme.textSecondary, fontSize: 12),
        ),
      ],
    );
  }

  /// Average exposure per day, from real scan dates. Only days
  /// with at least one scan appear — never invented values.
  List<({DateTime day, double average})> _trendByDay(
    List<ScanRecord> records,
  ) {
    final byDay = <DateTime, List<int>>{};
    for (final record in records) {
      final day = DateTime(
        record.scannedAt.year,
        record.scannedAt.month,
        record.scannedAt.day,
      );
      byDay.putIfAbsent(day, () => <int>[]).add(record.score);
    }
    final days = byDay.keys.toList()..sort();
    return days
        .map(
          (day) => (
            day: day,
            average:
                byDay[day]!.reduce((a, b) => a + b) / byDay[day]!.length,
          ),
        )
        .toList();
  }

  String _categoryKey(PermissionCategory category) {
    switch (category) {
      case PermissionCategory.camera:
        return 'categoryCamera';
      case PermissionCategory.microphone:
        return 'categoryMicrophone';
      case PermissionCategory.location:
        return 'categoryLocation';
      case PermissionCategory.contacts:
        return 'categoryContacts';
      case PermissionCategory.storage:
        return 'categoryStorage';
      case PermissionCategory.notifications:
        return 'categoryNotifications';
      case PermissionCategory.phone:
        return 'categoryPhone';
      case PermissionCategory.sms:
        return 'categorySms';
      case PermissionCategory.calendar:
        return 'categoryCalendar';
      case PermissionCategory.sensors:
        return 'categorySensors';
      case PermissionCategory.network:
        return 'categoryNetwork';
      case PermissionCategory.foregroundService:
        return 'categoryForegroundService';
      case PermissionCategory.other:
        return 'categoryOther';
    }
  }
}

/// Doughnut chart of the exposure distribution — drawn from the
/// real summary, with the total in the middle.
class _ExposureDoughnut extends StatelessWidget {
  const _ExposureDoughnut({required this.summary});

  final InsightsSummary summary;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 120,
      height: 120,
      child: Stack(
        alignment: Alignment.center,
        children: <Widget>[
          CustomPaint(
            size: const Size(120, 120),
            painter: _DoughnutPainter(summary: summary),
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                '${summary.totalScanned}',
                style: const TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const Text(
                'checked',
                style: TextStyle(
                  color: AppTheme.textSecondary,
                  fontSize: 11,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DoughnutPainter extends CustomPainter {
  _DoughnutPainter({required this.summary});

  final InsightsSummary summary;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 - 10;
    var start = -math.pi / 2;
    final total = summary.totalScanned;
    if (total == 0) {
      final paint =
          Paint()
            ..color = AppTheme.cardSurfaceLight
            ..style = PaintingStyle.stroke
            ..strokeWidth = 16;
      canvas.drawCircle(center, radius, paint);
      return;
    }
    for (final level in RiskLevel.values) {
      final count = summary.distribution[level] ?? 0;
      if (count == 0) continue;
      final sweep = 2 * math.pi * count / total;
      final paint =
          Paint()
            ..color = AppTheme.colorForLevel(level.label)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 16
            ..strokeCap = StrokeCap.butt;
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        start,
        sweep,
        false,
        paint,
      );
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _DoughnutPainter oldDelegate) =>
      oldDelegate.summary != summary;
}

/// Trend card: a small bar chart of average exposure per day.
/// Needs at least two days with scans; otherwise an honest
/// empty state explains what will appear.
class _TrendCard extends StatelessWidget {
  const _TrendCard({required this.trend});

  final List<({DateTime day, double average})> trend;

  @override
  Widget build(BuildContext context) {
    if (trend.length < 2) {
      return Container(
        decoration: AppTheme.cardDecoration(),
        padding: const EdgeInsets.all(14),
        child: const Text(
          'Not enough history yet. After scans on two different days, this chart shows whether your average exposure is going up or down.',
          style: TextStyle(color: AppTheme.textSecondary),
        ),
      );
    }
    final maxValue = trend
        .map((e) => e.average)
        .reduce((a, b) => a > b ? a : b)
        .clamp(1.0, 100.0);
    return Container(
      decoration: AppTheme.cardDecoration(),
      padding: const EdgeInsets.all(14),
      child: Column(
        children: <Widget>[
          SizedBox(
            height: 110,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children:
                  trend.map((entry) {
                    final height = (entry.average / maxValue) * 80;
                    return Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 3),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: <Widget>[
                            Text(
                              entry.average.round().toString(),
                              style: const TextStyle(
                                color: AppTheme.textSecondary,
                                fontSize: 11,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Container(
                              height: height.clamp(4.0, 80.0),
                              decoration: BoxDecoration(
                                gradient: AppTheme.brandGradient,
                                borderRadius: BorderRadius.circular(6),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${entry.day.day}/${entry.day.month}',
                              style: const TextStyle(
                                color: AppTheme.textSecondary,
                                fontSize: 10,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }).toList(),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            trend.last.average < trend.first.average
                ? 'Average exposure is going down — good direction.'
                : trend.last.average > trend.first.average
                ? 'Average exposure is going up — worth a look at new scans.'
                : 'Average exposure is steady.',
            style: const TextStyle(
              color: AppTheme.textSecondary,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}
