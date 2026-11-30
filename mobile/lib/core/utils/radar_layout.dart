import 'dart:math' as math;

import '../../data/models/scan_record.dart';
import 'risk_scorer.dart';

/// Privacy Radar layout (Premium §6) — pure geometry over real
/// scan records. Nothing here invents an app or a score.
///
/// Rings, from the centre out (higher exposure sits closer to
/// the centre, like a threat on a radar screen):
/// - Critical (75–100): radius 0.08–0.26
/// - High (50–74): radius 0.26–0.50
/// - Moderate (25–49): radius 0.50–0.74
/// - Low (0–24): radius 0.74–0.96
///
/// Placement is deterministic (golden-angle slots, hashed by
/// package name) so the same history always draws the same radar
/// and nodes never overlap: each band assigns its nodes to
/// distinct angular slots. Only scanned apps become nodes;
/// unscanned apps are listed separately, never plotted.
class RadarNode {
  const RadarNode({
    required this.packageName,
    required this.appName,
    required this.score,
    required this.level,
    required this.x,
    required this.y,
  });

  final String packageName;
  final String appName;
  final int score;
  final RiskLevel level;

  /// Position in the unit square (0..1, 0.5,0.5 is the centre).
  final double x;
  final double y;
}

class RadarLayout {
  const RadarLayout({
    required this.nodes,
    required this.totalScanned,
    required this.overflowCount,
  });

  final List<RadarNode> nodes;
  final int totalScanned;

  /// Scanned apps not drawn as nodes (cap reached — see the list
  /// view for all of them).
  final int overflowCount;
}

({double inner, double outer}) radarBandForLevel(RiskLevel level) {
  switch (level) {
    case RiskLevel.critical:
      return (inner: 0.08, outer: 0.26);
    case RiskLevel.high:
      return (inner: 0.26, outer: 0.50);
    case RiskLevel.moderate:
      return (inner: 0.50, outer: 0.74);
    case RiskLevel.low:
      return (inner: 0.74, outer: 0.96);
  }
}

int _hash(String s) {
  var h = 0;
  for (final unit in s.codeUnits) {
    h = (h * 31 + unit) & 0x7fffffff;
  }
  return h;
}

RadarLayout layoutRadar(
  List<ScanRecord> records, {
  int maxNodes = 60,
}) {
  // Latest record per package — a re-scan replaces the old node.
  final latest = <String, ScanRecord>{};
  for (final record in records) {
    final existing = latest[record.packageName];
    if (existing == null || record.scannedAt.isAfter(existing.scannedAt)) {
      latest[record.packageName] = record;
    }
  }
  final scanned = latest.values.toList()
    ..sort((a, b) => b.score.compareTo(a.score));
  final drawn = scanned.take(maxNodes).toList();
  final overflow = scanned.length - drawn.length;

  final nodes = <RadarNode>[];
  final byLevel = <RiskLevel, List<ScanRecord>>{};
  for (final record in drawn) {
    byLevel.putIfAbsent(record.level, () => <ScanRecord>[]).add(record);
  }
  for (final entry in byLevel.entries) {
    final band = radarBandForLevel(entry.key);
    final apps = entry.value;
    // Slots around the ring: at least 2× the node count, so
    // neighbours never collide; the hash picks a free slot.
    final slotCount = math.max(6, apps.length * 2);
    final taken = <int>{};
    for (final app in apps) {
      var slot = _hash(app.packageName) % slotCount;
      while (taken.contains(slot)) {
        slot = (slot + 1) % slotCount;
      }
      taken.add(slot);
      final angle = 2 * math.pi * slot / slotCount;
      final radiusJitter =
          ((_hash(app.packageName) >> 8) % 100) / 100.0 * 0.6 + 0.2;
      final radius =
          band.inner + (band.outer - band.inner) * radiusJitter;
      nodes.add(
        RadarNode(
          packageName: app.packageName,
          appName: app.appName,
          score: app.score,
          level: app.level,
          x: 0.5 + radius * math.cos(angle),
          y: 0.5 + radius * math.sin(angle),
        ),
      );
    }
  }
  return RadarLayout(
    nodes: nodes,
    totalScanned: scanned.length,
    overflowCount: overflow,
  );
}
