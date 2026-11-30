import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/permission_categorizer.dart';
import '../../core/utils/risk_scorer.dart';
import '../../core/utils/transformation.dart';
import '../../data/models/scan_record.dart';
import 'app_icon_image.dart';
import '../widgets/visual_widgets.dart';

/// Privacy Passport (Premium §8): a premium digital security
/// card for one scanned app — icon, name, exposure score,
/// sensitive access count, policy verification status, evidence
/// completeness, last scan time, and the recommended action.
/// Expandable for detailed evidence. Exportable as a PNG image
/// (the parent captures this widget with a RepaintBoundary) after
/// the user reviews exactly what will be shared: this app only,
/// never the full installed list, never private user data.
class PrivacyPassportCard extends StatelessWidget {
  const PrivacyPassportCard({
    super.key,
    required this.record,
    this.transformation,
    this.showEvidence = false,
    this.onToggleEvidence,
    this.onExport,
  });

  final ScanRecord record;
  final TransformationResult? transformation;
  final bool showEvidence;
  final VoidCallback? onToggleEvidence;
  final VoidCallback? onExport;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: AppTheme.gradientBorderDecoration(radius: 22),
      child: Container(
        margin: const EdgeInsets.all(1.5),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppTheme.cardSurface,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                AppIconImage(
                  packageName: record.packageName,
                  appName: record.appName,
                  size: 52,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        record.appName,
                        style: const TextStyle(
                          color: AppTheme.textPrimary,
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        'PRIVACY PASSPORT',
                        style: TextStyle(
                          color: AppTheme.lavender,
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.5,
                        ),
                      ),
                      Text(
                        _timeAgo(record.scannedAt),
                        style: const TextStyle(
                          color: AppTheme.textSecondary,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                ScoreRing(
                  score: record.score,
                  levelLabel: record.level.label,
                  size: 76,
                  showLabel: false,
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: <Widget>[
                _PassportChip(
                  icon: Icons.security,
                  label: '${record.grantedSensitiveCategories.length} sensitive access',
                ),
                const SizedBox(width: 8),
                _PassportChip(
                  icon:
                      record.policyAvailable
                          ? Icons.verified_outlined
                          : Icons.help_outline,
                  label:
                      record.policyAvailable
                          ? 'Policy found'
                          : 'Policy unknown',
                ),
              ],
            ),
            const SizedBox(height: 8),
            _EvidenceBar(record: record),
            const SizedBox(height: 8),
            Text(
              record.level.explanation,
              style: const TextStyle(
                color: AppTheme.textPrimary,
                fontSize: 13,
              ),
            ),
            if (transformation != null && transformation!.improved) ...<Widget>[
              const SizedBox(height: 10),
              _TransformationStrip(transformation: transformation!),
            ],
            const SizedBox(height: 10),
            Row(
              children: <Widget>[
                if (onToggleEvidence != null)
                  TextButton(
                    onPressed: onToggleEvidence,
                    child: Text(
                      showEvidence ? 'Hide evidence' : 'View evidence',
                    ),
                  ),
                const Spacer(),
                if (onExport != null)
                  OutlinedButton.icon(
                    icon: const Icon(Icons.ios_share, size: 16),
                    label: const Text('Export image'),
                    onPressed: onExport,
                  ),
              ],
            ),
            if (showEvidence) ...<Widget>[
              const Divider(),
              Text(
                'Sensitive access granted: ${record.grantedSensitiveCategories.isEmpty ? 'none' : record.grantedSensitiveCategories.map((c) => c.title).join(', ')}.',
                style: const TextStyle(
                  color: AppTheme.textSecondary,
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Policy: ${record.policyAvailable ? 'an official policy document was found for this app.' : 'no official policy document could be found — that access is unknown, not confirmed.'}',
                style: const TextStyle(
                  color: AppTheme.textSecondary,
                  fontSize: 13,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  String _timeAgo(DateTime when) {
    final diff = DateTime.now().difference(when);
    if (diff.inMinutes < 1) return 'Scanned just now';
    if (diff.inMinutes < 60) return 'Scanned ${diff.inMinutes} min ago';
    if (diff.inHours < 24) return 'Scanned ${diff.inHours} h ago';
    return 'Scanned ${diff.inDays} day${diff.inDays == 1 ? '' : 's'} ago';
  }
}

class _PassportChip extends StatelessWidget {
  const _PassportChip({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: AppTheme.cardSurfaceLight,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 14, color: AppTheme.neonTurquoise),
          const SizedBox(width: 5),
          Text(
            label,
            style: const TextStyle(
              color: AppTheme.textPrimary,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

/// Evidence completeness, honestly: policy found = half the
/// picture, policy + low exposure = fuller. Never claims more
/// than the record supports.
class _EvidenceBar extends StatelessWidget {
  const _EvidenceBar({required this.record});

  final ScanRecord record;

  @override
  Widget build(BuildContext context) {
    final completeness = record.policyAvailable ? 0.6 : 0.3;
    final label =
        record.policyAvailable
            ? 'Evidence: policy found, score verified locally'
            : 'Evidence: incomplete — no policy found';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: completeness,
                  minHeight: 6,
                  backgroundColor: AppTheme.cardSurfaceLight,
                  valueColor: AlwaysStoppedAnimation<Color>(
                    AppTheme.colorForLevel(record.level.label),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              '${(completeness * 100).round()}%',
              style: const TextStyle(
                color: AppTheme.textSecondary,
                fontSize: 12,
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: const TextStyle(
            color: AppTheme.textSecondary,
            fontSize: 11,
          ),
        ),
      ],
    );
  }
}

class _TransformationStrip extends StatelessWidget {
  const _TransformationStrip({required this.transformation});

  final TransformationResult transformation;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppTheme.riskLow.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.riskLow.withValues(alpha: 0.4)),
      ),
      child: Row(
        children: <Widget>[
          const Icon(Icons.trending_down, color: AppTheme.riskLow),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Improved: ${transformation.before.score} → ${transformation.after.score} '
              '(−${transformation.delta} points)',
              style: const TextStyle(
                color: AppTheme.textPrimary,
                fontWeight: FontWeight.w600,
                fontSize: 13,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
