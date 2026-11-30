import '../../core/utils/risk_scorer.dart';

/// The result of POST /assess, parsed for the UI.
///
/// [aiStatus] is one of: 'available', 'unavailable', 'disabled',
/// 'not_consented'. The UI must show the local analysis in every
/// case and explain the AI status in plain language — never show
/// a loading state forever when Gemini is unavailable.
class AssessmentFinding {
  const AssessmentFinding({
    required this.title,
    required this.severity,
    required this.kind,
    required this.detail,
    required this.evidence,
    required this.source,
    this.category = '',
  });

  factory AssessmentFinding.fromMap(Map<String, dynamic> map) {
    final evidence = map['evidence'];
    return AssessmentFinding(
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

  /// 'local' or 'gemini'.
  final String source;
  final String category;

  bool get isGemini => source == 'gemini';
}

class AssessmentRecommendation {
  const AssessmentRecommendation({
    required this.title,
    required this.detail,
    required this.action,
  });

  factory AssessmentRecommendation.fromMap(Map<String, dynamic> map) {
    return AssessmentRecommendation(
      title: map['title'] as String? ?? '',
      detail: map['detail'] as String? ?? '',
      action: map['action'] as String? ?? 'settings',
    );
  }

  final String title;
  final String detail;

  /// 'settings' or 'policy'.
  final String action;
}

class AssessmentResult {
  const AssessmentResult({
    required this.packageName,
    required this.appName,
    required this.score,
    required this.level,
    required this.items,
    required this.findings,
    required this.recommendations,
    required this.policyAvailable,
    required this.aiStatus,
    required this.summary,
    this.aiModel,
    this.aiSummary,
    this.aiReason,
    this.evidenceConfidence = 'low',
    this.evidenceSummary = '',
    this.policyStatus = 'unavailable',
    this.termsStatus = 'unavailable',
    this.excludedDocuments = const <String>[],
  });

  factory AssessmentResult.fromMap(Map<String, dynamic> map) {
    final rawItems = map['items'] as List<dynamic>? ?? <dynamic>[];
    final rawFindings = map['findings'] as List<dynamic>? ?? <dynamic>[];
    final rawRecs = map['recommendations'] as List<dynamic>? ?? <dynamic>[];
    return AssessmentResult(
      packageName: map['package_name'] as String? ?? '',
      appName: map['app_name'] as String? ?? '',
      score: map['score'] as int? ?? 0,
      level: map['level'] as String? ?? 'Low',
      items:
          rawItems
              .whereType<Map>()
              .map(
                (i) => AssessmentRiskItem.fromMap(
                  i.map((k, v) => MapEntry(k.toString(), v)),
                ),
              )
              .toList(),
      findings:
          rawFindings
              .whereType<Map>()
              .map(
                (f) => AssessmentFinding.fromMap(
                  f.map((k, v) => MapEntry(k.toString(), v)),
                ),
              )
              .toList(),
      recommendations:
          rawRecs
              .whereType<Map>()
              .map(
                (r) => AssessmentRecommendation.fromMap(
                  r.map((k, v) => MapEntry(k.toString(), v)),
                ),
              )
              .toList(),
      policyAvailable: map['policy_available'] as bool? ?? false,
      aiStatus: map['ai_status'] as String? ?? 'disabled',
      summary: map['summary'] as String? ?? '',
      aiModel: map['ai_model'] as String?,
      aiSummary: map['ai_summary'] as String?,
      aiReason: map['ai_reason'] as String?,
      evidenceConfidence: map['evidence_confidence'] as String? ?? 'low',
      evidenceSummary: map['evidence_summary'] as String? ?? '',
      policyStatus: map['policy_status'] as String? ?? 'unavailable',
      termsStatus: map['terms_status'] as String? ?? 'unavailable',
      excludedDocuments:
          (map['excluded_documents'] as List<dynamic>?)
                  ?.map((e) => e.toString())
                  .toList() ??
              const <String>[],
    );
  }

  final String packageName;
  final String appName;
  final int score;
  final String level;
  final List<AssessmentRiskItem> items;
  final List<AssessmentFinding> findings;
  final List<AssessmentRecommendation> recommendations;
  final bool policyAvailable;
  final String aiStatus;
  final String summary;
  final String? aiModel;
  final String? aiSummary;
  final String? aiReason;

  /// Evidence confidence from the backend: 'high', 'medium', 'low'.
  final String evidenceConfidence;
  final String evidenceSummary;
  final String policyStatus;
  final String termsStatus;
  final List<String> excludedDocuments;

  String get evidenceConfidenceLabel {
    switch (evidenceConfidence) {
      case 'high':
        return 'Evidence: complete';
      case 'medium':
        return 'Evidence: partial';
      case 'low':
      default:
        return 'Evidence: limited';
    }
  }

  RiskLevel get riskLevel {
    switch (level) {
      case 'Moderate':
        return RiskLevel.moderate;
      case 'High':
        return RiskLevel.high;
      case 'Critical':
        return RiskLevel.critical;
      case 'Low':
      default:
        return RiskLevel.low;
    }
  }

  /// Plain-language AI status for the UI.
  String get aiStatusLabel {
    switch (aiStatus) {
      case 'available':
        return 'Gemini analysis included';
      case 'not_consented':
        return 'Gemini analysis was not run — you did not approve it';
      case 'disabled':
        return 'Gemini is not set up on the backend — local analysis only';
      case 'unavailable':
      default:
        return 'Gemini was unavailable — local analysis only';
    }
  }
}

class AssessmentRiskItem {
  const AssessmentRiskItem({
    required this.permission,
    required this.category,
    required this.granted,
    required this.section,
    required this.policyNote,
    this.permissions = const <String>[],
  });

  factory AssessmentRiskItem.fromMap(Map<String, dynamic> map) {
    final rawPermissions = map['permissions'];
    return AssessmentRiskItem(
      permission: map['permission'] as String? ?? '',
      category: map['category'] as String? ?? '',
      granted: map['granted'] as bool? ?? false,
      section: map['section'] as String? ?? 'green',
      policyNote: map['policyNote'] as String? ?? '',
      permissions:
          rawPermissions is List
              ? rawPermissions.map((e) => e.toString()).toList()
              : const <String>[],
    );
  }

  final String permission;
  final String category;
  final bool granted;
  final String section;
  final String policyNote;

  /// All permissions in this capability group.
  final List<String> permissions;
}
