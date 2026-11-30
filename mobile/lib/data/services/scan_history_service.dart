import 'dart:convert';

import '../../core/utils/risk_scorer.dart';
import '../models/scan_record.dart';
import 'preferences_service.dart';

/// Local record of completed app assessments, kept on the phone
/// only (SharedPreferences, via [PreferencesService]). At most 50
/// entries; a re-scan is KEPT alongside the old record — that is
/// what makes Before/After (Privacy Transformation) possible.
/// Summaries always use the latest record per app. History is
/// best-effort — a storage failure never breaks a scan.
class ScanHistoryService {
  ScanHistoryService({PreferencesService? preferences})
    : _preferences = preferences ?? PreferencesService();

  final PreferencesService _preferences;

  static const int maxRecords = 50;

  Future<List<ScanRecord>> getRecords() async {
    final raw = await _preferences.getRaw(
      PreferencesService.keyAppScanHistory,
    );
    if (raw == null || raw.isEmpty) return <ScanRecord>[];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return <ScanRecord>[];
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(ScanRecord.fromMap)
          .toList();
    } catch (_) {
      return <ScanRecord>[];
    }
  }

  Future<void> recordScan(ScanRecord record) async {
    final records = await getRecords();
    records.insert(0, record);
    final trimmed = records.take(maxRecords).toList();
    await _preferences.setRaw(
      PreferencesService.keyAppScanHistory,
      jsonEncode(trimmed.map((r) => r.toMap()).toList()),
    );
  }

  /// Convenience: record from a finished local risk score.
  Future<void> recordFromScore({
    required String appName,
    required String packageName,
    required RiskScore score,
  }) => recordScan(
    ScanRecord.fromScore(
      appName: appName,
      packageName: packageName,
      score: score,
    ),
  );

  Future<void> clear() async {
    await _preferences.setRaw(PreferencesService.keyAppScanHistory, '[]');
  }
}
