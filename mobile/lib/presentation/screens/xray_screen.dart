import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/permission_categorizer.dart';
import '../../core/utils/xray_status.dart';
import '../../data/models/app_permission.dart';
import '../../data/models/installed_app.dart';
import '../../data/repositories/app_repository.dart';
import '../widgets/app_icon_image.dart';

/// Privacy X-Ray (Premium §7): a phone silhouette surrounded by
/// permission-category nodes, connected by subtle animated lines.
/// Each node shows the REAL access status for that category.
/// Tapping a node opens a detail sheet with the meaning, the
/// status, the policy evidence status, a recommended action, and
/// an Open Android Settings button.
///
/// A granted permission does NOT prove the app is recording or
/// watching — the sheet says so plainly. Foreground-service
/// capabilities are shown separately, never as data access.
class XRayScreen extends StatefulWidget {
  const XRayScreen({
    super.key,
    required this.app,
    required this.permissions,
    required this.repository,
    this.hasData = true,
    this.evidenceByCategory,
  });

  final InstalledApp app;
  final List<AppPermission> permissions;
  final AppRepository repository;

  /// False when the app could not be inspected at all — every
  /// node then shows Unknown.
  final bool hasData;

  /// Policy evidence per category: 'verified' | 'partial' |
  /// 'unverified' | 'unknown'. Missing entries are 'unknown'.
  final Map<PermissionCategory, String>? evidenceByCategory;

  @override
  State<XRayScreen> createState() => _XRayScreenState();
}

class _XRayScreenState extends State<XRayScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 3),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final nodes = buildXRayNodes(widget.permissions, hasData: widget.hasData);
    final foregroundService =
        widget.permissions.where((p) => p.isForegroundService).toList();
    final reduceMotion = MediaQuery.of(context).disableAnimations;
    return Scaffold(
      appBar: AppBar(title: Text('${widget.app.appName} — Privacy X-Ray')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: <Widget>[
          const Text(
            'What this app can reach, at a glance. Tap a node for details.',
            style: TextStyle(color: AppTheme.textSecondary),
          ),
          const SizedBox(height: 12),
          AspectRatio(
            aspectRatio: 1,
            child: Container(
              decoration: AppTheme.glassDecoration(radius: 24),
              child: AnimatedBuilder(
                animation: _controller,
                builder: (context, _) {
                  return CustomPaint(
                    painter: _XRayPainter(
                      nodes: nodes,
                      pulse: reduceMotion ? 0.5 : _controller.value,
                    ),
                    child: Stack(
                      children: <Widget>[
                        Center(
                          child: _PhoneSilhouette(app: widget.app),
                        ),
                        for (final node in nodes)
                          _XRayNodeButton(
                            node: node,
                            onTap: () => _showNodeDetail(node),
                          ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
          const SizedBox(height: 16),
          if (foregroundService.isNotEmpty)
            Container(
              padding: const EdgeInsets.all(14),
              decoration: AppTheme.cardDecoration(),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  const Text(
                    'Foreground-service capabilities',
                    style: TextStyle(
                      color: AppTheme.textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${foregroundService.length} granted — these let the app keep running in the background. They do not by themselves give it microphone, camera, or location access.',
                    style: const TextStyle(
                      color: AppTheme.textSecondary,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 12),
          const Text(
            'A granted permission means the app is allowed to use that access — it does not prove the app is recording, watching, or sharing anything right now.',
            style: TextStyle(color: AppTheme.textSecondary, fontSize: 12),
          ),
        ],
      ),
    );
  }

  Future<void> _showNodeDetail(XRayNode node) async {
    final evidence =
        widget.evidenceByCategory?[node.category] ?? 'unknown';
    final recommended = _recommendation(node);
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.cardSurface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder:
          (context) => Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Icon(
                      node.category.icon,
                      color: _statusColor(node.status),
                      size: 28,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        node.category.title,
                        style: const TextStyle(
                          color: AppTheme.textPrimary,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    Chip(
                      label: Text(node.status.label),
                      backgroundColor: _statusColor(
                        node.status,
                      ).withValues(alpha: 0.2),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  node.category.explanation,
                  style: const TextStyle(color: AppTheme.textPrimary),
                ),
                const SizedBox(height: 10),
                _DetailRow(
                  label: 'Access',
                  value:
                      node.requestedCount == 0
                          ? 'Not requested'
                          : '${node.grantedCount} of ${node.requestedCount} permissions granted',
                ),
                _DetailRow(
                  label: 'Policy evidence',
                  value: _evidenceLabel(evidence),
                ),
                _DetailRow(label: 'Recommended action', value: recommended),
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    icon: const Icon(Icons.settings_outlined),
                    label: const Text('Open Android Settings'),
                    onPressed: () async {
                      Navigator.of(context).pop();
                      await widget.repository.openAppSettings(
                        widget.app.packageName,
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
    );
  }

  String _recommendation(XRayNode node) {
    switch (node.status) {
      case XRayStatus.allowed:
        return 'This access is on. If you do not use the feature that needs it, turn it off in Android Settings and re-scan to see the change.';
      case XRayStatus.mixed:
        return 'Some of this access is on. Review the individual permissions in Android Settings.';
      case XRayStatus.denied:
        return 'Nothing to do — this access is off.';
      case XRayStatus.unknown:
        return 'The app could not be inspected. Try scanning again.';
      case XRayStatus.notRequested:
        return 'This app does not ask for this access.';
    }
  }

  String _evidenceLabel(String evidence) {
    switch (evidence) {
      case 'verified':
        return 'Verified — an official document explains this access.';
      case 'partial':
        return 'Partially verified — a document was found but incomplete.';
      case 'unverified':
        return 'Unverified — a document was found but could not be confirmed as this app’s.';
      default:
        return 'Unknown — no official document was available to check.';
    }
  }

  Color _statusColor(XRayStatus status) {
    switch (status) {
      case XRayStatus.allowed:
        return AppTheme.riskHigh;
      case XRayStatus.denied:
        return AppTheme.riskLow;
      case XRayStatus.mixed:
        return AppTheme.riskModerate;
      case XRayStatus.unknown:
        return AppTheme.riskUnknown;
      case XRayStatus.notRequested:
        return AppTheme.textSecondary;
    }
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SizedBox(
            width: 140,
            child: Text(
              label,
              style: const TextStyle(color: AppTheme.textSecondary),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(color: AppTheme.textPrimary),
            ),
          ),
        ],
      ),
    );
  }
}

class _PhoneSilhouette extends StatelessWidget {
  const _PhoneSilhouette({required this.app});

  final InstalledApp app;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 120,
      height: 200,
      decoration: BoxDecoration(
        color: AppTheme.deepSurface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppTheme.electricCyan, width: 2),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: AppTheme.electricCyan.withValues(alpha: 0.25),
            blurRadius: 20,
          ),
        ],
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          AppIconImage(
            packageName: app.packageName,
            appName: app.appName,
            size: 48,
            iconBase64: app.iconBase64,
          ),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Text(
              app.appName,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AppTheme.textPrimary,
                fontWeight: FontWeight.w600,
                fontSize: 12,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _XRayNodeButton extends StatelessWidget {
  const _XRayNodeButton({required this.node, required this.onTap});

  final XRayNode node;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = constraints.maxWidth;
        final position = _nodePosition(node.category, size);
        return Positioned(
          left: position.dx - 24,
          top: position.dy - 24,
          child: Semantics(
            button: true,
            label:
                '${node.category.title}: ${node.status.label}',
            child: GestureDetector(
              onTap: onTap,
              child: Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: AppTheme.cardSurface,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: _statusColor(node.status),
                    width: 2,
                  ),
                  boxShadow: <BoxShadow>[
                    BoxShadow(
                      color: _statusColor(node.status).withValues(alpha: 0.35),
                      blurRadius: 10,
                    ),
                  ],
                ),
                child: Icon(
                  node.category.icon,
                  color: _statusColor(node.status),
                  size: 22,
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  static Offset _nodePosition(PermissionCategory category, double size) {
    // 11 nodes around an ellipse, starting at the top.
    final index = xRayCategories.indexOf(category);
    final angle = -math.pi / 2 + index * (2 * math.pi / xRayCategories.length);
    final rx = size * 0.42;
    final ry = size * 0.44;
    return Offset(
      size / 2 + rx * math.cos(angle),
      size / 2 + ry * math.sin(angle),
    );
  }

  Color _statusColor(XRayStatus status) {
    switch (status) {
      case XRayStatus.allowed:
        return AppTheme.riskHigh;
      case XRayStatus.denied:
        return AppTheme.riskLow;
      case XRayStatus.mixed:
        return AppTheme.riskModerate;
      case XRayStatus.unknown:
        return AppTheme.riskUnknown;
      case XRayStatus.notRequested:
        return AppTheme.textSecondary;
    }
  }
}

class _XRayPainter extends CustomPainter {
  _XRayPainter({required this.nodes, required this.pulse});

  final List<XRayNode> nodes;
  final double pulse;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    for (final node in nodes) {
      final position = _XRayNodeButton._nodePosition(node.category, size.width);
      final color =
          node.status == XRayStatus.allowed
              ? AppTheme.riskHigh
              : node.status == XRayStatus.denied
              ? AppTheme.riskLow
              : node.status == XRayStatus.mixed
              ? AppTheme.riskModerate
              : AppTheme.textSecondary;
      final linePaint =
          Paint()
            ..color = color.withValues(alpha: 0.35 + 0.25 * pulse)
            ..strokeWidth = 1.5;
      canvas.drawLine(center, position, linePaint);
    }
  }

  @override
  bool shouldRepaint(covariant _XRayPainter oldDelegate) =>
      oldDelegate.pulse != pulse;
}
