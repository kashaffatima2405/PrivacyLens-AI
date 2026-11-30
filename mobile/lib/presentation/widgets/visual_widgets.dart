import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

/// Shared visual building blocks (Phase 8).
///
/// The design rule for every widget here: a glance should be
/// enough. Numbers, rings, and chips carry the meaning; text is
/// one short line. Long explanations live behind "View details".

/// Circular score ring: the number in the middle, the level
/// underneath, and a coloured arc. Used on Home, the assessment
/// result, and the risk dashboard.
class ScoreRing extends StatelessWidget {
  const ScoreRing({
    super.key,
    required this.score,
    required this.levelLabel,
    this.size = 150,
    this.showLabel = true,
  });

  final int score;
  final String levelLabel;
  final double size;
  final bool showLabel;

  @override
  Widget build(BuildContext context) {
    final color = AppTheme.colorForLevel(levelLabel);
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          CustomPaint(
            size: Size(size, size),
            painter: _RingPainter(score: score, color: color),
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '$score',
                style: TextStyle(
                  fontSize: size * 0.26,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const Text(
                'out of 100',
                style: TextStyle(color: AppTheme.textMuted, fontSize: 11),
              ),
              if (showLabel) ...[
                const SizedBox(height: 2),
                Text(
                  levelLabel,
                  style: TextStyle(
                    color: color,
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

/// Animated score ring: sweeps from 0 to the real score on
/// first build (Premium §19). The score itself never changes —
/// only the animation does.
class AnimatedScoreRing extends StatelessWidget {
  const AnimatedScoreRing({
    super.key,
    required this.score,
    required this.levelLabel,
    this.size = 150,
    this.showLabel = true,
  });

  final int score;
  final String levelLabel;
  final double size;
  final bool showLabel;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<int>(
      tween: IntTween(begin: 0, end: score),
      duration: const Duration(milliseconds: 900),
      curve: Curves.easeOutCubic,
      builder:
          (context, value, _) => ScoreRing(
            score: value,
            levelLabel: levelLabel,
            size: size,
            showLabel: showLabel,
          ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter({required this.score, required this.color});

  final int score;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 - 9;
    final background =
        Paint()
          ..color = AppTheme.textMuted.withValues(alpha: 0.25)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 12
          ..strokeCap = StrokeCap.round;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      math.pi * 2,
      false,
      background,
    );
    final foreground =
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 12
          ..strokeCap = StrokeCap.round;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      math.pi * 2 * (score.clamp(0, 100) / 100),
      false,
      foreground,
    );
  }

  @override
  bool shouldRepaint(covariant _RingPainter oldDelegate) =>
      oldDelegate.score != score || oldDelegate.color != color;
}

/// One big number + label, used in the stat rows on Home and
/// Insights. The icon and colour make the meaning obvious
/// without reading a sentence.
class StatCard extends StatelessWidget {
  const StatCard({
    super.key,
    required this.label,
    required this.value,
    required this.icon,
    this.color,
    this.onTap,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color? color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final card = Container(
      decoration: AppTheme.cardDecoration(),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 14),
      child: Column(
        children: [
          Icon(icon, color: color ?? AppTheme.tealBright, size: 26),
          const SizedBox(height: 6),
          Text(
            value,
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: const TextStyle(color: AppTheme.textMuted, fontSize: 12),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
    if (onTap == null) return card;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: card,
    );
  }
}

/// Small section heading with an optional action on the right.
class SectionHeader extends StatelessWidget {
  const SectionHeader({
    super.key,
    required this.title,
    this.actionLabel,
    this.onAction,
  });

  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
          ),
        ),
        if (actionLabel != null)
          TextButton(
            onPressed: onAction,
            child: Text(actionLabel!),
          ),
      ],
    );
  }
}

/// The "AI says" card: gradient border, sparkle icon, and a short
/// summary (2-3 lines max). Long AI text never goes here — the
/// details live under "View details".
class AiCard extends StatelessWidget {
  const AiCard({
    super.key,
    required this.title,
    required this.summary,
    this.onListen,
    this.listening = false,
    this.onViewDetails,
  });

  final String title;
  final String summary;
  final VoidCallback? onListen;
  final bool listening;
  final VoidCallback? onViewDetails;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: AppTheme.aiGradient,
        borderRadius: BorderRadius.circular(19),
      ),
      padding: const EdgeInsets.all(1.5),
      child: Container(
        decoration: BoxDecoration(
          color: AppTheme.navySurface,
          borderRadius: BorderRadius.circular(18),
        ),
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: AppTheme.aiViolet.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.auto_awesome,
                    size: 18,
                    color: AppTheme.aiViolet,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                if (onListen != null)
                  IconButton(
                    icon: Icon(
                      listening ? Icons.stop_circle_outlined : Icons.volume_up_outlined,
                      color: AppTheme.tealBright,
                    ),
                    tooltip: listening ? 'Stop' : 'Listen',
                    onPressed: onListen,
                  ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              summary,
              style: const TextStyle(fontSize: 14, height: 1.35),
              maxLines: 4,
              overflow: TextOverflow.ellipsis,
            ),
            if (onViewDetails != null) ...[
              const SizedBox(height: 6),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: onViewDetails,
                  child: const Text('View details'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// One horizontal bar of a distribution chart: label, bar, count.
/// Used on Insights for the Low/Moderate/High/Critical split.
class InsightBarRow extends StatelessWidget {
  const InsightBarRow({
    super.key,
    required this.label,
    required this.count,
    required this.total,
    required this.color,
  });

  final String label;
  final int count;
  final int total;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final fraction = total == 0 ? 0.0 : count / total;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          SizedBox(
            width: 72,
            child: Text(
              label,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
          ),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: fraction,
                minHeight: 10,
                backgroundColor: AppTheme.navySurfaceLight,
                valueColor: AlwaysStoppedAnimation<Color>(color),
              ),
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 28,
            child: Text(
              '$count',
              textAlign: TextAlign.right,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }
}

/// A category row: icon, name, one-line status, and an ON/OFF
/// pill. Used in the visual permission summary — no paragraph
/// needed to understand it.
class CategoryChipRow extends StatelessWidget {
  const CategoryChipRow({
    super.key,
    required this.icon,
    required this.title,
    required this.statusLine,
    required this.isOn,
    this.riskColor,
  });

  final IconData icon;
  final String title;
  final String statusLine;
  final bool isOn;
  final Color? riskColor;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: (riskColor ?? AppTheme.tealPrimary).withValues(
                alpha: 0.15,
              ),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              icon,
              size: 20,
              color: riskColor ?? AppTheme.tealBright,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                Text(
                  statusLine,
                  style: const TextStyle(
                    color: AppTheme.textMuted,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color:
                  isOn
                      ? AppTheme.danger.withValues(alpha: 0.15)
                      : AppTheme.success.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              isOn ? 'ON' : 'OFF',
              style: TextStyle(
                color: isOn ? AppTheme.danger : AppTheme.success,
                fontWeight: FontWeight.bold,
                fontSize: 12,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A large, thumb-friendly action button: icon + short label.
/// Used for the assessment actions (Review permissions, Open
/// app settings, Read privacy policy, Re-scan, Listen).
class BigActionButton extends StatelessWidget {
  const BigActionButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
    this.primary = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    if (primary) {
      return SizedBox(
        width: double.infinity,
        child: ElevatedButton.icon(
          onPressed: onPressed,
          icon: Icon(icon),
          label: Text(label),
        ),
      );
    }
    return SizedBox(
      width: double.infinity,
      child: OutlinedButton.icon(
        onPressed: onPressed,
        icon: Icon(icon),
        label: Text(label),
      ),
    );
  }
}

/// A short value-proposition card: icon, one-line heading, one
/// line of text. Used on Home ("Why PrivacyLens") and Insights.
class ValueCard extends StatelessWidget {
  const ValueCard({
    super.key,
    required this.icon,
    required this.title,
    required this.line,
  });

  final IconData icon;
  final String title;
  final String line;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: AppTheme.cardDecoration(),
      padding: const EdgeInsets.all(12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: AppTheme.tealBright, size: 24),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 2),
                Text(
                  line,
                  style: const TextStyle(
                    color: AppTheme.textMuted,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
