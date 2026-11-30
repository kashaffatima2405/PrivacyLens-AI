/// The result of POST /analyze-document, parsed for the UI.
class DocumentAnalysisFinding {
  const DocumentAnalysisFinding({
    required this.title,
    required this.severity,
    required this.kind,
    required this.detail,
    required this.evidence,
    required this.source,
    this.category = '',
  });

  factory DocumentAnalysisFinding.fromMap(Map<String, dynamic> map) {
    final evidence = map['evidence'];
    return DocumentAnalysisFinding(
      title: map['title'] as String? ?? '',
      severity: map['severity'] as String? ?? 'medium',
      kind: map['kind'] as String? ?? 'potential',
      detail: map['detail'] as String? ?? '',
      evidence:
          evidence is List
              ? evidence.map((e) => e.toString()).toList()
              : const <String>[],
      source: map['source'] as String? ?? 'local',
      category: map['category'] as String? ?? '',
    );
  }

  final String title;
  final String severity;
  final String kind;
  final String detail;
  final List<String> evidence;
  final String source;
  final String category;

  bool get isGemini => source == 'gemini';
}

class DocumentAnalysisResult {
  const DocumentAnalysisResult({
    required this.title,
    required this.kind,
    required this.transmittedChars,
    required this.findings,
    required this.aiStatus,
    required this.summary,
    this.aiModel,
    this.aiSummary,
    this.aiReason,
  });

  factory DocumentAnalysisResult.fromMap(Map<String, dynamic> map) {
    final rawFindings = map['findings'] as List<dynamic>? ?? <dynamic>[];
    return DocumentAnalysisResult(
      title: map['title'] as String? ?? 'Document',
      kind: map['kind'] as String? ?? 'text',
      transmittedChars: map['transmitted_chars'] as int? ?? 0,
      findings:
          rawFindings
              .whereType<Map>()
              .map(
                (f) => DocumentAnalysisFinding.fromMap(
                  f.map((k, v) => MapEntry(k.toString(), v)),
                ),
              )
              .toList(),
      aiStatus: map['ai_status'] as String? ?? 'disabled',
      summary: map['summary'] as String? ?? '',
      aiModel: map['ai_model'] as String?,
      aiSummary: map['ai_summary'] as String?,
      aiReason: map['ai_reason'] as String?,
    );
  }

  final String title;
  final String kind;
  final int transmittedChars;
  final List<DocumentAnalysisFinding> findings;
  final String aiStatus;
  final String summary;
  final String? aiModel;
  final String? aiSummary;
  final String? aiReason;

  String get aiStatusLabel {
    switch (aiStatus) {
      case 'available':
        return 'Gemini analysis included';
      case 'not_consented':
        return 'Gemini analysis was not run — you did not approve it';
      case 'disabled':
        return 'Gemini is not set up on the backend — local findings only';
      case 'unavailable':
      default:
        return 'Gemini was unavailable — local findings only';
    }
  }
}

/// One past scan, stored locally on the phone only.
class ScanHistoryItem {
  const ScanHistoryItem({
    required this.id,
    required this.kind,
    required this.title,
    required this.summary,
    required this.timestamp,
  });

  factory ScanHistoryItem.fromMap(Map<String, dynamic> map) {
    return ScanHistoryItem(
      id: map['id'] as String? ?? '',
      kind: map['kind'] as String? ?? '',
      title: map['title'] as String? ?? '',
      summary: map['summary'] as String? ?? '',
      timestamp: map['timestamp'] as String? ?? '',
    );
  }

  Map<String, dynamic> toMap() => <String, dynamic>{
    'id': id,
    'kind': kind,
    'title': title,
    'summary': summary,
    'timestamp': timestamp,
  };

  final String id;
  final String kind;
  final String title;
  final String summary;
  final String timestamp;
}
