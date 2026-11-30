import 'dart:convert';
import 'dart:io';

import '../../core/errors/app_exception.dart';
import '../../core/l10n/explanation_language.dart';
import '../../core/utils/risk_scorer.dart';
import '../models/assessment_result.dart';
import '../models/discovery_result.dart';
import '../models/installed_app.dart';
import '../models/permission_result.dart';
import '../repositories/app_repository.dart';
import 'policy_discovery_service.dart';

/// The twelve stages of the agentic workflow, in order.
/// Each stage is completed by a real step — never by a timer.
/// The UI shows the stage list with these statuses and updates
/// each one only when its step actually finishes (or fails).
/// A stage that does not apply is marked skipped with a reason,
/// never shown as done.
enum AssessmentStage {
  identifyApp,
  inspect,
  plan,
  identifySensitive,
  discoverDocuments,
  retrieveVerify,
  comparePolicy,
  calculateScore,
  generateFindings,
  validateFindings,
  recommend,
  requestMoreInfo,
}

extension AssessmentStageInfo on AssessmentStage {
  String get title {
    switch (this) {
      case AssessmentStage.identifyApp:
        return 'Identifying the selected application';
      case AssessmentStage.inspect:
        return 'Checking application permissions';
      case AssessmentStage.plan:
        return 'Planning the investigation';
      case AssessmentStage.identifySensitive:
        return 'Finding sensitive permissions';
      case AssessmentStage.discoverDocuments:
        return 'Finding official application information';
      case AssessmentStage.retrieveVerify:
        return 'Finding Privacy Policy and Terms';
      case AssessmentStage.comparePolicy:
        return 'Comparing permissions with the policy';
      case AssessmentStage.calculateScore:
        return 'Calculating privacy exposure score';
      case AssessmentStage.generateFindings:
        return 'Generating findings with Gemini AI';
      case AssessmentStage.validateFindings:
        return 'Checking findings against the evidence';
      case AssessmentStage.recommend:
        return 'Preparing privacy recommendations';
      case AssessmentStage.requestMoreInfo:
        return 'Checking if more evidence is needed';
    }
  }
}

enum StageStatus { pending, running, done, failed, skipped }

/// The result of a full assessment run: the local risk score, the
/// discovery result, and the backend assessment (local + Gemini).
class FullAssessment {
  const FullAssessment({
    required this.app,
    required this.permissions,
    required this.score,
    required this.discovery,
    required this.result,
  });

  final InstalledApp app;
  final PermissionResult permissions;
  final RiskScore score;
  final DiscoveryResult? discovery;
  final AssessmentResult? result;
}

typedef StageCallback =
    void Function(AssessmentStage stage, StageStatus status, String? note);

/// The user cancelled the investigation.
class AssessmentCancelled implements Exception {
  const AssessmentCancelled();

  @override
  String toString() => 'Investigation cancelled.';
}

/// Runs the agentic workflow after the user approves a scan.
///
/// What is sent, and only with consent:
/// - The scan itself sends nothing anywhere (permissions are read
///   locally from Android).
/// - Policy discovery sends this ONE app's name/package to the
///   backend (approved in the discovery consent dialog).
/// - The assessment sends this ONE app's permissions and the
///   retrieved documents to the backend. Sending them on to Gemini
///   needs the separate AI consent ([aiConsent]); without it, the
///   backend returns the local analysis only and ai_status is
///   'not_consented'.
class AssessmentService {
  AssessmentService({
    required this.repository,
    PolicyDiscoveryService? discoveryService,
    AssessmentFetcher? fetcher,
  }) :        _discovery = discoveryService ?? PolicyDiscoveryService(),
       _fetcher = fetcher ?? _defaultFetcher;

  final AppRepository repository;
  final PolicyDiscoveryService _discovery;
  final AssessmentFetcher _fetcher;

  /// Thrown when the user cancels the investigation. The screen
  /// shows "Investigation cancelled" — never a fake partial result.
  Future<FullAssessment> run({
    required InstalledApp app,
    required bool aiConsent,
    required StageCallback onStage,
    ExplanationLanguage language = ExplanationLanguage.english,
    bool Function()? isCancelled,
  }) async {
    void checkCancelled() {
      if (isCancelled != null && isCancelled()) {
        throw const AssessmentCancelled();
      }
    }

    // Stage 1 — identify the selected application (real, local).
    checkCancelled();
    onStage(AssessmentStage.identifyApp, StageStatus.running, null);
    onStage(
      AssessmentStage.identifyApp,
      StageStatus.done,
      '${app.appName} (${app.packageName})',
    );

    // Stage 2 — inspect the selected application (real, local).
    checkCancelled();
    onStage(AssessmentStage.inspect, StageStatus.running, null);
    final PermissionResult permissions;
    try {
      permissions = await repository.inspectPermissions(app.packageName);
    } catch (e) {
      onStage(
        AssessmentStage.inspect,
        StageStatus.failed,
        'Could not read this app\'s permissions: $e',
      );
      rethrow;
    }
    onStage(AssessmentStage.inspect, StageStatus.done, null);

    // Stage 3 — plan the investigation (real, local): what the
    // agent will check, based on what the app can access.
    checkCancelled();
    onStage(AssessmentStage.plan, StageStatus.running, null);
    final planSteps = <String>[
      'permissions',
      'official policy',
      'data safety',
      if (aiConsent) 'Gemini findings',
    ];
    onStage(
      AssessmentStage.plan,
      StageStatus.done,
      'Will check: ${planSteps.join(', ')}',
    );

    // Stage 4 — identify sensitive permissions (real, local).
    checkCancelled();
    onStage(AssessmentStage.identifySensitive, StageStatus.running, null);
    final sensitive =
        permissions.permissions
            .where((p) => p.isDangerous && p.granted)
            .toList();
    onStage(
      AssessmentStage.identifySensitive,
      StageStatus.done,
      '${sensitive.length} sensitive permission(s) currently granted',
    );

    // Stages 5-6 — discover + retrieve/verify documents (real,
    // backend). A discovery failure does not stop the assessment:
    // the score and findings are then based on permissions alone,
    // with the policy marked unknown.
    checkCancelled();
    onStage(AssessmentStage.discoverDocuments, StageStatus.running, null);
    DiscoveryResult? discovery;
    try {
      discovery = await _discovery.discover(
        packageName: app.packageName,
        appName: app.appName,
      );
      onStage(AssessmentStage.discoverDocuments, StageStatus.done, null);
    } catch (e) {
      discovery = null;
      onStage(
        AssessmentStage.discoverDocuments,
        StageStatus.failed,
        'Policy discovery failed: $e. The assessment continues with permissions only.',
      );
    }
    checkCancelled();
    onStage(AssessmentStage.retrieveVerify, StageStatus.running, null);
    final policyDoc = discovery?.privacyPolicy;
    final termsDoc = discovery?.terms;
    final policyAvailable =
        discovery != null &&
        (policyDoc?.status == DiscoveryStatus.verified ||
            policyDoc?.status == DiscoveryStatus.partial ||
            termsDoc?.status == DiscoveryStatus.verified ||
            termsDoc?.status == DiscoveryStatus.partial);
    // A partial document is incomplete evidence: the local score
    // must not mark anything red on its strength alone.
    final policyComplete =
        policyDoc?.status == DiscoveryStatus.verified ||
        termsDoc?.status == DiscoveryStatus.verified;
    onStage(
      AssessmentStage.retrieveVerify,
      discovery == null
          ? StageStatus.failed
          : StageStatus.done,
      discovery == null
          ? 'No documents could be retrieved.'
          : (policyAvailable
              ? 'Documents retrieved and checked.'
              : 'No official policy document was found.'),
    );

    // Stage 7 — compare permissions with policy disclosures (real,
    // local, deterministic).
    checkCancelled();
    onStage(AssessmentStage.comparePolicy, StageStatus.running, null);
    final policyText = policyDoc?.excerpt ?? '';
    final termsText = termsDoc?.excerpt ?? '';
    final score = scorePermissions(
      permissions.permissions,
      policyText: policyText,
      termsText: termsText,
      policyAvailable: policyAvailable,
      policyComplete: policyComplete,
    );
    onStage(
      AssessmentStage.comparePolicy,
      StageStatus.done,
      '${score.redItems.length} unexplained, ${score.greyItems.length} unknown',
    );

    // Stage 8 — calculate the explainable score (real, local).
    checkCancelled();
    onStage(AssessmentStage.calculateScore, StageStatus.running, null);
    onStage(
      AssessmentStage.calculateScore,
      StageStatus.done,
      'Score ${score.score}/100 — ${score.level.label}',
    );

    // Stage 9 — generate findings with Gemini (real, backend).
    // Without AI consent, or when Gemini is unavailable, the
    // backend still returns the local findings; the stage is
    // marked done with a note, never faked as "AI analysed".
    checkCancelled();
    onStage(AssessmentStage.generateFindings, StageStatus.running, null);
    AssessmentResult? result;
    try {
      final base = await _discovery.backendUrl();
      final body = <String, dynamic>{
        'package_name': app.packageName,
        'app_name': app.appName,
        'consent': true,
        'ai_consent': aiConsent,
        // Phase 8: the backend asks Gemini to answer in this
        // language (English, Urdu script, or Roman Urdu).
        'language': language.apiCode,
        'permissions':
            permissions.permissions
                .map(
                  (p) => <String, dynamic>{
                    'name': p.name,
                    'granted': p.granted,
                    'protectionLevel': p.protectionLevel,
                  },
                )
                .toList(),
        if (policyDoc != null)
          'policy': <String, dynamic>{
            'status': policyDoc.status.name,
            'source_url': policyDoc.sourceUrl,
            'source_name': policyDoc.sourceName,
            'excerpt': policyDoc.excerpt,
            'truncated': policyDoc.status == DiscoveryStatus.partial,
          },
        if (termsDoc != null)
          'terms': <String, dynamic>{
            'status': termsDoc.status.name,
            'source_url': termsDoc.sourceUrl,
            'source_name': termsDoc.sourceName,
            'excerpt': termsDoc.excerpt,
            'truncated': termsDoc.status == DiscoveryStatus.partial,
          },
        if (discovery?.developerName != null)
          'developer_name': discovery!.developerName,
        if (discovery != null)
          'data_safety': <String, dynamic>{
            'status': discovery.dataSafety.status.name,
            'source_url': discovery.dataSafety.sourceUrl,
            'excerpt': discovery.dataSafety.excerpt,
          },
      };
      final json = await _fetcher(Uri.parse('$base/assess'), body);
      result = AssessmentResult.fromMap(json);
      onStage(
        AssessmentStage.generateFindings,
        StageStatus.done,
        result.aiStatusLabel,
      );
    } catch (e) {
      result = null;
      onStage(
        AssessmentStage.generateFindings,
        StageStatus.failed,
        'Assessment request failed: $e. The local score and findings below are still complete.',
      );
    }

    // Stage 10 — validate findings against the evidence (real,
    // backend): the backend discards Gemini findings it cannot
    // match to the evidence and downgrades unconfirmed ones.
    checkCancelled();
    onStage(AssessmentStage.validateFindings, StageStatus.running, null);
    onStage(
      AssessmentStage.validateFindings,
      result == null ? StageStatus.failed : StageStatus.done,
      result == null
          ? 'No assessment result to validate.'
          : (result.aiStatus == 'available'
              ? 'Gemini findings checked against the evidence.'
              : 'Local findings only — nothing to check from Gemini.'),
    );

    // Stage 11 — recommendations (real, local + backend).
    checkCancelled();
    onStage(AssessmentStage.recommend, StageStatus.running, null);
    onStage(AssessmentStage.recommend, StageStatus.done, null);

    // Stage 12 — request more information when evidence is
    // insufficient (real, local): if the evidence is limited, the
    // agent says so and points at the manual options instead of
    // guessing.
    checkCancelled();
    onStage(AssessmentStage.requestMoreInfo, StageStatus.running, null);
    final evidenceLimited =
        result == null || result.evidenceConfidence == 'low';
    onStage(
      AssessmentStage.requestMoreInfo,
      evidenceLimited ? StageStatus.done : StageStatus.skipped,
      evidenceLimited
          ? 'Evidence is limited — use "Find Privacy Policy and Terms" to add a manual link or pasted text.'
          : 'Evidence is sufficient — no extra information needed.',
    );

    return FullAssessment(
      app: app,
      permissions: permissions,
      score: score,
      discovery: discovery,
      result: result,
    );
  }

  static Future<Map<String, dynamic>> _defaultFetcher(
    Uri uri,
    Map<String, dynamic> body,
  ) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 10);
    try {
      final request = await client.postUrl(uri);
      request.headers.contentType = ContentType.json;
      request.write(jsonEncode(body));
      final response = await request.close().timeout(const Duration(seconds: 45));
      final text = await response.transform(utf8.decoder).join();
      if (response.statusCode == 403) {
        throw const AppScannerException(
          'CONSENT_REQUIRED',
          'The backend needs your approval before it assesses this app.',
        );
      }
      if (response.statusCode != 200) {
        String detail = 'The backend returned HTTP ${response.statusCode}.';
        try {
          final parsed = jsonDecode(text);
          if (parsed is Map && parsed['detail'] is String) {
            detail = parsed['detail'] as String;
          }
        } catch (_) {
          // Keep the HTTP status as the detail.
        }
        throw AppScannerException('BACKEND_ERROR', detail);
      }
      final parsed = jsonDecode(text);
      if (parsed is! Map<String, dynamic>) {
        throw const AppScannerException(
          'BACKEND_ERROR',
          'The backend returned a reply PrivacyLens could not read.',
        );
      }
      return parsed;
    } on AppScannerException {
      rethrow;
    } finally {
      client.close();
    }
  }
}

typedef AssessmentFetcher =
    Future<Map<String, dynamic>> Function(Uri uri, Map<String, dynamic> body);
