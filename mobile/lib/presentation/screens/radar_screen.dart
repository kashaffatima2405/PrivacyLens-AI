
import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/radar_layout.dart';
import '../../core/utils/risk_scorer.dart';
import '../../data/models/installed_app.dart';
import '../../data/models/scan_record.dart';
import '../../data/services/scan_history_service.dart';
import '../widgets/app_icon_image.dart';

/// Privacy Radar (Premium §6): scanned apps as nodes on
/// concentric rings — critical closest to the centre, low at the
/// edge. Only real scan results are plotted; unscanned apps are
/// listed separately and never drawn as nodes.
///
/// Tap a node to open that app's report. A list alternative is
/// one toggle away, for accessibility and for large inventories.
class RadarScreen extends StatefulWidget {
  const RadarScreen({
    super.key,
    required this.apps,
    required this.onAppTapped,
    required this.onGoToApps,
  });

  final List<InstalledApp> apps;
  final void Function(InstalledApp app) onAppTapped;
  final VoidCallback onGoToApps;

  @override
  State<RadarScreen> createState() => _RadarScreenState();
}

class _RadarScreenState extends State<RadarScreen> {
  final ScanHistoryService _history = ScanHistoryService();
  List<ScanRecord> _records = <ScanRecord>[];
  RiskLevel? _filter;
  bool _showList = false;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final records = await _history.getRecords();
    if (mounted) {
      setState(() {
        _records = records;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final layout = layoutRadar(_records);
    final filtered =
        _filter == null
            ? layout.nodes
            : layout.nodes.where((n) => n.level == _filter).toList();
    final scannedPackages =
        layout.nodes.map((n) => n.packageName).toSet();
    final unscanned =
        widget.apps.where((a) => !scannedPackages.contains(a.packageName)).toList();
    return Scaffold(
      appBar: AppBar(
        title: const Text('Privacy Radar'),
        actions: <Widget>[
          IconButton(
            icon: Icon(_showList ? Icons.radar : Icons.list),
            tooltip: _showList ? 'Show radar' : 'Show list',
            onPressed: () => setState(() => _showList = !_showList),
          ),
        ],
      ),
      body:
          _loading
              ? const Center(child: CircularProgressIndicator())
              : layout.totalScanned == 0
              ? _EmptyRadar(onGoToApps: widget.onGoToApps)
              : ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                children: <Widget>[
                  _FilterChips(
                    selected: _filter,
                    onSelected: (level) => setState(() => _filter = level),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '${layout.totalScanned} app${layout.totalScanned == 1 ? '' : 's'} scanned'
                    '${layout.overflowCount > 0 ? ' · ${layout.overflowCount} more in the list' : ''}',
                    style: const TextStyle(
                      color: AppTheme.textSecondary,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (_showList)
                    _RadarList(nodes: filtered, apps: widget.apps, onTap: _openNode)
                  else
                    _RadarView(
                      nodes: filtered,
                      apps: widget.apps,
                      onTap: _openNode,
                    ),
                  const SizedBox(height: 20),
                  _UnscannedSection(
                    count: unscanned.length,
                    apps: unscanned.take(6).toList(),
                    onGoToApps: widget.onGoToApps,
                  ),
                ],
              ),
    );
  }

  void _openNode(RadarNode node) {
    final match = widget.apps.where((a) => a.packageName == node.packageName);
    if (match.isEmpty) return;
    widget.onAppTapped(match.first);
  }
}

class _FilterChips extends StatelessWidget {
  const _FilterChips({required this.selected, required this.onSelected});

  final RiskLevel? selected;
  final void Function(RiskLevel?) onSelected;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      children: <Widget>[
        ChoiceChip(
          label: const Text('All'),
          selected: selected == null,
          onSelected: (_) => onSelected(null),
        ),
        for (final level in RiskLevel.values)
          ChoiceChip(
            label: Text(level.label),
            selected: selected == level,
            onSelected: (_) => onSelected(level),
          ),
      ],
    );
  }
}

class _RadarView extends StatelessWidget {
  const _RadarView({
    required this.nodes,
    required this.apps,
    required this.onTap,
  });

  final List<RadarNode> nodes;
  final List<InstalledApp> apps;
  final void Function(RadarNode node) onTap;

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 1,
      child: Container(
        decoration: AppTheme.glassDecoration(radius: 24),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final size = constraints.maxWidth;
            return Stack(
              children: <Widget>[
                CustomPaint(
                  size: Size(size, size),
                  painter: _RadarRingsPainter(),
                ),
                for (final node in nodes)
                  Positioned(
                    left: node.x * size - 21,
                    top: node.y * size - 21,
                    child: _RadarNodeButton(
                      node: node,
                      iconBase64:
                          apps
                              .where((a) => a.packageName == node.packageName)
                              .firstOrNull
                              ?.iconBase64,
                      onTap: () => onTap(node),
                    ),
                  ),
                const Positioned(
                  left: 12,
                  top: 12,
                  child: _RadarLegend(),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _RadarRingsPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final base = size.width / 2;
    final rings = <(double, Color)>[
      (0.26, AppTheme.riskCritical),
      (0.50, AppTheme.riskHigh),
      (0.74, AppTheme.riskModerate),
      (0.96, AppTheme.riskLow),
    ];
    for (final (radius, color) in rings) {
      final paint =
          Paint()
            ..color = color.withValues(alpha: 0.35)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5;
      canvas.drawCircle(center, base * radius, paint);
    }
    // Cross hairs.
    final crossPaint =
        Paint()
          ..color = AppTheme.border
          ..strokeWidth = 1;
    canvas.drawLine(
      Offset(center.dx - base * 0.96, center.dy),
      Offset(center.dx + base * 0.96, center.dy),
      crossPaint,
    );
    canvas.drawLine(
      Offset(center.dx, center.dy - base * 0.96),
      Offset(center.dx, center.dy + base * 0.96),
      crossPaint,
    );
    // Centre dot.
    canvas.drawCircle(
      center,
      4,
      Paint()..color = AppTheme.riskCritical,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _RadarLegend extends StatelessWidget {
  const _RadarLegend();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        for (final level in <RiskLevel>[
          RiskLevel.critical,
          RiskLevel.high,
          RiskLevel.moderate,
          RiskLevel.low,
        ])
          Padding(
            padding: const EdgeInsets.only(bottom: 2),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: AppTheme.colorForLevel(level.label),
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 4),
                Text(
                  level.label,
                  style: const TextStyle(
                    color: AppTheme.textSecondary,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _RadarNodeButton extends StatelessWidget {
  const _RadarNodeButton({
    required this.node,
    required this.iconBase64,
    required this.onTap,
  });

  final RadarNode node;
  final String? iconBase64;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = AppTheme.colorForLevel(node.level.label);
    return Semantics(
      button: true,
      label: '${node.appName}, ${node.level.label} exposure, ${node.score} out of 100',
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: color, width: 2.5),
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: color.withValues(alpha: 0.4),
                blurRadius: 8,
              ),
            ],
          ),
          child: ClipOval(
            child: AppIconImage(
              packageName: node.packageName,
              appName: node.appName,
              size: 38,
              iconBase64: iconBase64,
            ),
          ),
        ),
      ),
    );
  }
}

class _RadarList extends StatelessWidget {
  const _RadarList({
    required this.nodes,
    required this.apps,
    required this.onTap,
  });

  final List<RadarNode> nodes;
  final List<InstalledApp> apps;
  final void Function(RadarNode node) onTap;

  @override
  Widget build(BuildContext context) {
    if (nodes.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 24),
        child: Text(
          'No apps at this exposure level yet.',
          style: TextStyle(color: AppTheme.textSecondary),
        ),
      );
    }
    return Column(
      children:
          nodes
              .map(
                (node) => ListTile(
                  leading: AppIconImage(
                    packageName: node.packageName,
                    appName: node.appName,
                    size: 40,
                    iconBase64:
                        apps
                            .where((a) => a.packageName == node.packageName)
                            .firstOrNull
                            ?.iconBase64,
                  ),
                  title: Text(node.appName),
                  subtitle: Text('${node.level.label} exposure'),
                  trailing: Text(
                    '${node.score}',
                    style: TextStyle(
                      color: AppTheme.colorForLevel(node.level.label),
                      fontWeight: FontWeight.bold,
                      fontSize: 18,
                    ),
                  ),
                  onTap: () => onTap(node),
                ),
              )
              .toList(),
    );
  }
}

class _EmptyRadar extends StatelessWidget {
  const _EmptyRadar({required this.onGoToApps});

  final VoidCallback onGoToApps;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(
              Icons.radar,
              size: 72,
              color: AppTheme.electricCyan.withValues(alpha: 0.6),
            ),
            const SizedBox(height: 16),
            const Text(
              'Your radar is empty',
              style: TextStyle(
                color: AppTheme.textPrimary,
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Scan an app and it will appear here, placed by its real privacy exposure.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppTheme.textSecondary),
            ),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: onGoToApps,
              child: const Text('Check an app'),
            ),
          ],
        ),
      ),
    );
  }
}

class _UnscannedSection extends StatelessWidget {
  const _UnscannedSection({
    required this.count,
    required this.apps,
    required this.onGoToApps,
  });

  final int count;
  final List<InstalledApp> apps;
  final VoidCallback onGoToApps;

  @override
  Widget build(BuildContext context) {
    if (count == 0) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: AppTheme.cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Icon(
                Icons.help_outline,
                color: AppTheme.riskUnknown,
                size: 18,
              ),
              const SizedBox(width: 8),
              Text(
                'Not scanned yet — $count app${count == 1 ? '' : 's'}',
                style: const TextStyle(
                  color: AppTheme.textPrimary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          const Text(
            'These apps have no scan result, so they are not plotted. Their exposure is unknown — not safe, not risky.',
            style: TextStyle(color: AppTheme.textSecondary, fontSize: 13),
          ),
          if (apps.isNotEmpty) ...<Widget>[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children:
                  apps
                      .map((a) => Chip(label: Text(a.appName)))
                      .toList(),
            ),
          ],
          const SizedBox(height: 8),
          TextButton(
            onPressed: onGoToApps,
            child: const Text('Open the app list'),
          ),
        ],
      ),
    );
  }
}
