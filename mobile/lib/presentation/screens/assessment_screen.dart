import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../../core/l10n/app_strings.dart';
import '../../core/l10n/explanation_language.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/permission_categorizer.dart';
import '../../core/utils/recommendations.dart';
import '../../core/utils/risk_scorer.dart';
import '../../core/utils/transformation.dart';
import '../../core/utils/voice_summary.dart';
import '../../data/models/installed_app.dart';
import '../../data/repositories/app_repository.dart';
import '../../data/services/assessment_service.dart';
import '../../data/services/preferences_service.dart';
import '../../data/services/scan_history_service.dart';
import '../../data/services/voice_controller.dart';
import '../../data/services/voice_service.dart';
import '../widgets/ai_consent_dialog.dart';
import '../widgets/lens_avatar.dart';
import '../widgets/app_icon_image.dart';
import '../widgets/privacy_passport.dart';
import '../widgets/state_widgets.dart';
import '../widgets/visual_widgets.dart';
import 'risk_dashboard_screen.dart';
import 'xray_screen.dart';

/// Full agentic assessment for one app (Premium §10, §12).
///
/// The investigation is a VISUAL experience now: a central
/// animated Lens, nine visual stages (the twelve internal stages
/// are preserved and shown inside each visual stage's details),
/// real progress, and a Cancel button. No simulated percentages.
///
/// The result is visual-first: app icon, big animated gauge,
/// one-line verdict, evidence confidence, Listen/Stop, top three
/// concerns, and one recommended action — with Permission Access,
/// Policy Evidence, AI Insights, Recommended Actions, and Privacy
/// Transformation as compact sections. Evidence lives behind
/// "View details".
///
/// Flow: AI consent dialog first (Gemini / local-only / cancel),
/// then the service runs the workflow. If the backend could not
/// be reached, the local score is still shown and the failure is
/// stated plainly.
class AssessmentScreen extends StatefulWidget {
  const AssessmentScreen({
    super.key,
    required this.app,
    required this.repository,
  });

  final InstalledApp app;
  final AppRepository repository;

  @override
  State<AssessmentScreen> createState() => _AssessmentScreenState();
}

/// One visual stage = one or more internal stages. The internal
/// twelve are preserved; the screen groups them so the user sees
/// nine clear steps (Premium §10).
class _VisualStage {
  const _VisualStage(this.title, this.internal);

  final String title;
  final List<AssessmentStage> internal;
}

const List<_VisualStage> _visualStages = <_VisualStage>[
  _VisualStage('Identify application', <AssessmentStage>[
    AssessmentStage.identifyApp,
  ]),
  _VisualStage('Inspect permissions', <AssessmentStage>[
    AssessmentStage.inspect,
    AssessmentStage.plan,
    AssessmentStage.identifySensitive,
  ]),
  _VisualStage('Find official documents', <AssessmentStage>[
    AssessmentStage.discoverDocuments,
  ]),
  _VisualStage('Verify sources', <AssessmentStage>[
    AssessmentStage.retrieveVerify,
  ]),
  _VisualStage('Compare evidence', <AssessmentStage>[
    AssessmentStage.comparePolicy,
  ]),
  _VisualStage('Calculate exposure', <AssessmentStage>[
    AssessmentStage.calculateScore,
  ]),
  _VisualStage('Consult Gemini', <AssessmentStage>[
    AssessmentStage.generateFindings,
  ]),
  _VisualStage('Validate findings', <AssessmentStage>[
    AssessmentStage.validateFindings,
  ]),
  _VisualStage('Prepare recommendations', <AssessmentStage>[
    AssessmentStage.recommend,
    AssessmentStage.requestMoreInfo,
  ]),
];

class _AssessmentScreenState extends State<AssessmentScreen> {
  final Map<AssessmentStage, StageStatus> _stages = {
    for (final stage in AssessmentStage.values) stage: StageStatus.pending,
  };
  final Map<AssessmentStage, String?> _notes = {};
  final PreferencesService _prefs = PreferencesService();
  final VoiceService _voice = VoiceService();
  final ScanHistoryService _history = ScanHistoryService();
  final GlobalKey _passportKey = GlobalKey();
  FullAssessment? _assessment;
  TransformationResult? _transformation;
  String? _errorMessage;
  bool _started = false;
  bool _cancelled = false;
  bool _cancelRequested = false;
  ExplanationLanguage _language = ExplanationLanguage.english;
  bool _voiceEnabled = true;
  String? _voiceNote;
  bool _passportExpanded = false;

  @override
  void initState() {
    super.initState();
    _loadPrefs();
    WidgetsBinding.instance.addPostFrameCallback((_) => _askConsent());
  }

  @override
  void dispose() {
    // Closing a report stops its audio (Premium §13).
    sharedVoiceController.stop();
    super.dispose();
  }

  Future<void> _loadPrefs() async {
    final language = await _prefs.getLanguage();
    final voiceEnabled = await _prefs.isVoiceEnabled();
    if (!mounted) return;
    setState(() {
      _language = language;
      _voiceEnabled = voiceEnabled;
    });
  }

  Future<void> _askConsent() async {
    if (_started || !mounted) return;
    final choice = await showAiConsentDialog(context, widget.app);
    if (!mounted) return;
    if (choice == null) {
      Navigator.of(context).pop();
      return;
    }
    _started = true;
    await _run(choice);
  }

  Future<void> _run(bool aiConsent) async {
    final service = AssessmentService(repository: widget.repository);
    try {
      final result = await service.run(
        app: widget.app,
        aiConsent: aiConsent,
        language: _language,
        isCancelled: () => _cancelRequested,
        onStage: (stage, status, note) {
          if (!mounted) return;
          setState(() {
            _stages[stage] = status;
            _notes[stage] = note;
          });
        },
      );
      if (!mounted) return;
      setState(() => _assessment = result);
      // Before/After: keep the previous record for this app, then
      // record the new scan, then compare the two.
      final existing = await _history.getRecords();
      final previous =
          existing
              .where((r) => r.packageName == widget.app.packageName)
              .firstOrNull;
      await _history.recordFromScore(
        appName: widget.app.appName,
        packageName: widget.app.packageName,
        score: result.score,
      );
      if (previous != null && mounted) {
        final updated = await _history.getRecords();
        final current =
            updated
                .where((r) => r.packageName == widget.app.packageName)
                .firstOrNull;
        if (current != null && mounted) {
          setState(
            () =>
                _transformation = compareScans(
                  previous: previous,
                  current: current,
                ),
          );
        }
      }
    } on AssessmentCancelled {
      if (!mounted) return;
      setState(() => _cancelled = true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage = 'The assessment could not run: $e');
    }
  }

  Future<void> _listen(ExplanationLanguage language) async {
    if (_assessment == null) return;
    final controller = sharedVoiceController;
    if (controller.isSpeaking || controller.isPaused) {
      await controller.stop();
      return;
    }
    final assessment = _assessment!;
    final result = assessment.result;
    final categories = <PermissionCategory>{};
    for (final item in assessment.score.items) {
      if (item.permission.granted &&
          item.permission.isDangerous &&
          item.category.isSensitive) {
        categories.add(item.category);
      }
    }
    final text = buildVoiceSummary(
      appName: widget.app.appName,
      score: result?.score ?? assessment.score.score,
      level: assessment.score.level,
      grantedSensitiveCategories: categories.toList(),
      policyAvailable: assessment.score.policyAvailable,
      policyExplainsSensitive: assessment.score.orangeItems.isNotEmpty,
      language: language,
    );
    var speakLanguage = language;
    if (language == ExplanationLanguage.urdu &&
        await _voice.languageAvailability(language) == 'missingData') {
      speakLanguage = ExplanationLanguage.romanUrdu;
      if (mounted) {
        setState(
          () =>
              _voiceNote =
                  'Urdu voice is not installed on this phone, so this is spoken in Roman Urdu. Install an Urdu voice in Android’s text-to-speech settings for natural Urdu.',
        );
      }
    }
    await controller.speak(
      text,
      language: speakLanguage,
      label: widget.app.appName,
    );
  }

  Future<void> _exportPassport() async {
    final boundary =
        _passportKey.currentContext?.findRenderObject()
            as RenderRepaintBoundary?;
    if (boundary == null) return;
    final image = await boundary.toImage(pixelRatio: 2.5);
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    final bytes = byteData?.buffer.asUint8List();
    if (bytes == null || !mounted) return;
    // Review BEFORE sharing: show exactly what will be saved.
    final confirmed = await showDialog<bool>(
      context: context,
      builder:
          (context) => AlertDialog(
            title: const Text('Export privacy passport'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Image.memory(bytes, height: 220, fit: BoxFit.contain),
                const SizedBox(height: 12),
                const Text(
                  'This image contains only this app’s name, exposure score, and scan date. It does not include your full app list or any personal data.',
                ),
              ],
            ),
            actions: <Widget>[
              TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                onPressed: () => Navigator.of(context).pop(true),
                child: const Text('Save image'),
              ),
            ],
          ),
    );
    if (confirmed != true || !mounted) return;
    final name =
        'privacylens-passport-${widget.app.packageName}-${DateTime.now().millisecondsSinceEpoch}.png';
    final saved = await _voice.saveImage(name, bytes);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          saved != null
              ? 'Passport saved to Pictures/PrivacyLens.'
              : 'Could not save the image on this phone.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Assessment — ${widget.app.appName}')),
      body:
          _errorMessage != null
              ? ErrorState(message: _errorMessage!, onRetry: _askConsent)
              : _cancelled
              ? _CancelledState(onRetry: _retry)
              : _assessment == null
              ? _buildStages()
              : _buildResult(),
    );
  }

  void _retry() {
    setState(() {
      _cancelled = false;
      _cancelRequested = false;
      _started = false;
      _errorMessage = null;
      for (final stage in AssessmentStage.values) {
        _stages[stage] = StageStatus.pending;
      }
    });
    _askConsent();
  }

  StageStatus _visualStatus(_VisualStage visual) {
    var anyRunning = false;
    var anyFailed = false;
    var allDone = true;
    for (final stage in visual.internal) {
      final status = _stages[stage] ?? StageStatus.pending;
      if (status == StageStatus.running) anyRunning = true;
      if (status == StageStatus.failed) anyFailed = true;
      if (status != StageStatus.done && status != StageStatus.skipped) {
        allDone = false;
      }
    }
    if (anyFailed) return StageStatus.failed;
    if (anyRunning) return StageStatus.running;
    if (allDone) return StageStatus.done;
    return StageStatus.pending;
  }

  Widget _buildStages() {
    final doneCount =
        _visualStages.where((v) => _visualStatus(v) == StageStatus.done).length;
    final running =
        _visualStages.any((v) => _visualStatus(v) == StageStatus.running);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: <Widget>[
        Center(
          child: LensAvatar(
            size: 120,
            state:
                running ? LensState.investigating : LensState.thinking,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          running
              ? 'Lens is investigating ${widget.app.appName}…'
              : 'Preparing the investigation…',
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: AppTheme.textPrimary,
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Step $doneCount of ${_visualStages.length} complete. Each step shows its real result — nothing here is simulated.',
          textAlign: TextAlign.center,
          style: const TextStyle(color: AppTheme.textSecondary, fontSize: 13),
        ),
        const SizedBox(height: 16),
        LinearProgressIndicator(
          value: doneCount / _visualStages.length,
          backgroundColor: AppTheme.cardSurfaceLight,
          valueColor: const AlwaysStoppedAnimation<Color>(
            AppTheme.neonTurquoise,
          ),
        ),
        const SizedBox(height: 16),
        ..._visualStages.map((visual) {
          final status = _visualStatus(visual);
          final IconData icon;
          final Color color;
          switch (status) {
            case StageStatus.done:
              icon = Icons.check_circle;
              color = AppTheme.success;
            case StageStatus.running:
              icon = Icons.hourglass_top;
              color = AppTheme.neonTurquoise;
            case StageStatus.failed:
              icon = Icons.error_outline;
              color = AppTheme.danger;
            case StageStatus.skipped:
              icon = Icons.remove_circle_outline;
              color = AppTheme.textSecondary;
            case StageStatus.pending:
              icon = Icons.radio_button_unchecked;
              color = AppTheme.textSecondary;
          }
          return Card(
            child: ExpansionTile(
              leading:
                  status == StageStatus.running
                      ? const SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                      : Icon(icon, color: color),
              title: Text(visual.title),
              subtitle: Text(
                status == StageStatus.done
                    ? 'Done'
                    : status == StageStatus.running
                    ? 'Running…'
                    : status == StageStatus.failed
                    ? 'Failed — see details'
                    : status == StageStatus.skipped
                    ? 'Skipped'
                    : 'Waiting',
                style: const TextStyle(fontSize: 12),
              ),
              children:
                  visual.internal
                      .map(
                        (stage) => ListTile(
                          dense: true,
                          title: Text(
                            stage.title,
                            style: const TextStyle(fontSize: 13),
                          ),
                          subtitle:
                              _notes[stage] != null
                                  ? Text(
                                    _notes[stage]!,
                                    style: const TextStyle(fontSize: 12),
                                  )
                                  : null,
                          trailing: Text(
                            (_stages[stage] ?? StageStatus.pending).name,
                            style: const TextStyle(
                              color: AppTheme.textSecondary,
                              fontSize: 11,
                            ),
                          ),
                        ),
                      )
                      .toList(),
            ),
          );
        }),
        const SizedBox(height: 16),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            icon: const Icon(Icons.cancel_outlined),
            label: const Text('Cancel investigation'),
            onPressed: () {
              setState(() => _cancelRequested = true);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Cancelling…')),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildResult() {
    final assessment = _assessment!;
    final result = assessment.result;
    final displayScore = result?.score ?? assessment.score.score;
    final displayLevel = result?.level ?? assessment.score.level.label;
    final verdictKey =
        assessment.score.level == RiskLevel.low
            ? 'verdictLow'
            : assessment.score.level == RiskLevel.moderate
            ? 'verdictModerate'
            : assessment.score.level == RiskLevel.high
            ? 'verdictHigh'
            : 'verdictCritical';
    final verdict = AppStrings.get(verdictKey, _language);
    final findings = result?.findings ?? const [];
    final concerns =
        findings
            .where(
              (f) =>
                  (f.severity == 'high' || f.severity == 'medium') &&
                  (f.kind == 'confirmed' || f.kind == 'potential'),
            )
            .take(3)
            .toList();
    final recommendations = buildRecommendations(
      assessment.score,
      policyUrl: assessment.discovery?.privacyPolicy.sourceUrl,
    );
    final policyUrl = assessment.discovery?.privacyPolicy.sourceUrl;
    final evidenceByCategory = <PermissionCategory, String>{};
    for (final item in assessment.score.items) {
      evidenceByCategory[item.category] =
          assessment.score.policyAvailable ? 'verified' : 'unknown';
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: <Widget>[
        // 1. First viewport: icon, name, gauge, verdict, confidence.
        Container(
          decoration: AppTheme.glassDecoration(radius: 24),
          padding: const EdgeInsets.all(18),
          child: Column(
            children: <Widget>[
              Row(
                children: <Widget>[
                  AppIconImage(
                    packageName: widget.app.packageName,
                    appName: widget.app.appName,
                    size: 56,
                    iconBase64: widget.app.iconBase64,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      widget.app.appName,
                      style: const TextStyle(
                        color: AppTheme.textPrimary,
                        fontSize: 19,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              AnimatedScoreRing(
                score: displayScore,
                levelLabel: displayLevel,
                size: 170,
              ),
              const SizedBox(height: 8),
              Text(
                verdict,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: AppTheme.textPrimary,
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 6),
              if (result != null)
                Chip(
                  label: Text(result.evidenceConfidenceLabel),
                  backgroundColor: AppTheme.cardSurfaceLight,
                ),
              const SizedBox(height: 4),
              Text(
                '${assessment.score.grantedDangerousCount} sensitive permission(s) currently allowed.',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: AppTheme.textSecondary,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        // 2. Listen / Stop (shared VoiceController).
        if (_voiceEnabled) ...<Widget>[
          ListenableBuilder(
            listenable: sharedVoiceController,
            builder: (context, _) {
              final speaking =
                  sharedVoiceController.isSpeaking ||
                  sharedVoiceController.isPaused;
              return Row(
                children: <Widget>[
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _listen(_language),
                      icon: Icon(
                        speaking
                            ? Icons.stop_circle_outlined
                            : Icons.volume_up_outlined,
                      ),
                      label: Text(
                        speaking
                            ? AppStrings.get('stopListening', _language)
                            : AppStrings.get('listen', _language),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed:
                          () => _listen(
                            _language == ExplanationLanguage.urdu
                                ? ExplanationLanguage.english
                                : ExplanationLanguage.urdu,
                          ),
                      icon: const Icon(Icons.translate_outlined),
                      label: Text(
                        _language == ExplanationLanguage.urdu
                            ? AppStrings.get('listenEnglish', _language)
                            : AppStrings.get('listenUrdu', _language),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
          if (_voiceNote != null) ...<Widget>[
            const SizedBox(height: 6),
            Text(
              _voiceNote!,
              style: const TextStyle(
                color: AppTheme.textSecondary,
                fontSize: 12,
              ),
            ),
          ],
          const SizedBox(height: 12),
        ],
        // 3. Top three concerns.
        SectionHeader(title: AppStrings.get('needsAction', _language)),
        const SizedBox(height: 8),
        if (concerns.isEmpty)
          Container(
            decoration: AppTheme.cardDecoration(),
            padding: const EdgeInsets.all(14),
            child: const Text(
              'No specific concerns found. The score above is based on the permissions this app currently has.',
              style: TextStyle(color: AppTheme.textSecondary),
            ),
          )
        else
          ...concerns.map(
            (finding) => Card(
              child: ListTile(
                leading: Icon(
                  finding.severity == 'high'
                      ? Icons.warning_amber
                      : Icons.info_outline,
                  color:
                      finding.severity == 'high'
                          ? AppTheme.danger
                          : AppTheme.warning,
                ),
                title: Text(finding.title),
                subtitle: Text(
                  finding.detail,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: Text(
                  finding.isGemini ? 'Gemini' : 'Local',
                  style: const TextStyle(
                    color: AppTheme.textSecondary,
                    fontSize: 11,
                  ),
                ),
              ),
            ),
          ),
        const SizedBox(height: 16),
        // 4. Recommended action.
        if (recommendations.isNotEmpty) ...<Widget>[
          SectionHeader(title: AppStrings.get('whatToDo', _language)),
          const SizedBox(height: 8),
          Card(
            child: ListTile(
              leading: const Icon(Icons.check_circle_outline),
              title: Text(recommendations.first.title),
            ),
          ),
          const SizedBox(height: 8),
          BigActionButton(
            icon: Icons.shield_outlined,
            label: AppStrings.get('reviewPermissions', _language),
            primary: true,
            onPressed:
                () => widget.repository.openAppSettings(
                  widget.app.packageName,
                ),
          ),
          const SizedBox(height: 8),
        ],
        // 5. Permission Access (+ X-Ray).
        SectionHeader(title: 'Permission Access'),
        const SizedBox(height: 8),
        Container(
          decoration: AppTheme.cardDecoration(),
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                '${assessment.score.grantedDangerousCount} sensitive permissions allowed · '
                '${assessment.score.items.length} requested in total.',
                style: const TextStyle(color: AppTheme.textPrimary),
              ),
              const SizedBox(height: 10),
              Row(
                children: <Widget>[
                  Expanded(
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.remove_red_eye_outlined),
                      label: const Text('Privacy X-Ray'),
                      onPressed:
                          () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder:
                                  (_) => XRayScreen(
                                    app: widget.app,
                                    permissions:
                                        assessment.permissions.permissions,
                                    repository: widget.repository,
                                    evidenceByCategory: evidenceByCategory,
                                  ),
                            ),
                          ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.dashboard_outlined),
                      label: const Text('Full report'),
                      onPressed:
                          () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder:
                                  (_) => RiskDashboardScreen(
                                    app: widget.app,
                                    permissions: assessment.permissions,
                                    score: assessment.score,
                                    repository: widget.repository,
                                    policyUrl: policyUrl,
                                  ),
                            ),
                          ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        // 6. Policy Evidence.
        SectionHeader(title: 'Policy Evidence'),
        const SizedBox(height: 8),
        if (result != null)
          Container(
            decoration: AppTheme.cardDecoration(),
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  result.evidenceSummary,
                  style: const TextStyle(color: AppTheme.textPrimary),
                ),
                const SizedBox(height: 6),
                Text(
                  'Policy: ${result.policyStatus} · Terms: ${result.termsStatus}',
                  style: const TextStyle(
                    color: AppTheme.textSecondary,
                    fontSize: 12,
                  ),
                ),
                if (result.excludedDocuments.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 6),
                  for (final excluded in result.excludedDocuments)
                    Text(
                      'Not used as evidence — $excluded',
                      style: const TextStyle(
                        color: AppTheme.warning,
                        fontSize: 12,
                      ),
                    ),
                ],
              ],
            ),
          )
        else
          const Text(
            'The backend could not be reached, so only the local score is shown.',
            style: TextStyle(color: AppTheme.textSecondary),
          ),
        const SizedBox(height: 16),
        // 7. AI Insights.
        if (result?.aiSummary != null)
          AiCard(
            title: AppStrings.get('aiSays', _language),
            summary: result!.aiSummary!,
          )
        else
          AiCard(
            title: AppStrings.get('aiSays', _language),
            summary:
                result?.aiStatusLabel ??
                'The backend could not be reached, so only the local score is shown.',
          ),
        const SizedBox(height: 16),
        // 8. Privacy Transformation + Passport.
        if (_transformation != null && _transformation!.improved) ...<Widget>[
          SectionHeader(title: 'Privacy Transformation'),
          const SizedBox(height: 8),
          _TransformationCard(transformation: _transformation!),
          const SizedBox(height: 16),
        ],
        SectionHeader(title: 'Privacy Passport'),
        const SizedBox(height: 8),
        _PassportSection(
          passportKey: _passportKey,
          app: widget.app,
          assessment: assessment,
          transformation: _transformation,
          expanded: _passportExpanded,
          onToggleEvidence:
              () => setState(() => _passportExpanded = !_passportExpanded),
          onExport: _exportPassport,
        ),
        const SizedBox(height: 16),
        // 9. Evidence & full findings behind "View details".
        if (result != null) ...<Widget>[
          ExpansionTile(
            title: const Text(
              'Evidence & details',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
            subtitle: Text(
              result.evidenceSummary,
              style: const TextStyle(
                color: AppTheme.textSecondary,
                fontSize: 12,
              ),
            ),
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    if (result.aiReason != null) ...<Widget>[
                      Text(
                        result.aiReason!,
                        style: const TextStyle(
                          color: AppTheme.textSecondary,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                    const Text(
                      'All findings',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 4),
                    ...findings.map(
                      (finding) => Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Text(
                          '• ${finding.title} (${finding.kind}, ${finding.severity}) — ${finding.detail}',
                          style: const TextStyle(fontSize: 13),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
        const SizedBox(height: 8),
        BigActionButton(
          icon: Icons.refresh,
          label: AppStrings.get('rescan', _language),
          onPressed: () {
            setState(() {
              _assessment = null;
              _transformation = null;
              _started = false;
              _cancelRequested = false;
              _errorMessage = null;
              for (final stage in AssessmentStage.values) {
                _stages[stage] = StageStatus.pending;
              }
            });
            _askConsent();
          },
        ),
        const SizedBox(height: 16),
      ],
    );
  }
}

class _CancelledState extends StatelessWidget {
  const _CancelledState({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const Icon(
              Icons.cancel_outlined,
              size: 64,
              color: AppTheme.textSecondary,
            ),
            const SizedBox(height: 16),
            const Text(
              'Investigation cancelled',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            const Text(
              'Nothing was scanned after you cancelled. You can run the investigation again any time.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppTheme.textSecondary),
            ),
            const SizedBox(height: 20),
            ElevatedButton(onPressed: onRetry, child: const Text('Run again')),
          ],
        ),
      ),
    );
  }
}

class _TransformationCard extends StatelessWidget {
  const _TransformationCard({required this.transformation});

  final TransformationResult transformation;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: AppTheme.cardDecoration(),
      padding: const EdgeInsets.all(16),
      child: Column(
        children: <Widget>[
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: <Widget>[
              _BeforeAfter(
                label: 'Before',
                score: transformation.before.score,
                color: AppTheme.textSecondary,
              ),
              const Icon(Icons.arrow_forward, color: AppTheme.neonTurquoise),
              _BeforeAfter(
                label: 'After',
                score: transformation.after.score,
                color: AppTheme.riskLow,
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: AppTheme.riskLow.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  '−${transformation.delta} points',
                  style: const TextStyle(
                    color: AppTheme.riskLow,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (transformation.categoriesRemoved.isNotEmpty)
            Text(
              'Access removed: ${transformation.categoriesRemoved.map((c) => c.title).join(', ')}.',
              style: const TextStyle(color: AppTheme.textPrimary, fontSize: 13),
            ),
          if (transformation.remainingConcerns.isNotEmpty)
            Text(
              'Still granted: ${transformation.remainingConcerns.map((c) => c.title).join(', ')}.',
              style: const TextStyle(color: AppTheme.textSecondary, fontSize: 13),
            ),
          const SizedBox(height: 4),
          const Text(
            'A lower score means less access — it is not a guarantee of safety.',
            style: TextStyle(color: AppTheme.textSecondary, fontSize: 11),
          ),
        ],
      ),
    );
  }
}

class _BeforeAfter extends StatelessWidget {
  const _BeforeAfter({
    required this.label,
    required this.score,
    required this.color,
  });

  final String label;
  final int score;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: <Widget>[
        Text(label, style: const TextStyle(color: AppTheme.textSecondary, fontSize: 12)),
        Text(
          '$score',
          style: TextStyle(
            color: color,
            fontSize: 28,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }
}

class _PassportSection extends StatelessWidget {
  const _PassportSection({
    required this.passportKey,
    required this.app,
    required this.assessment,
    required this.transformation,
    required this.expanded,
    required this.onToggleEvidence,
    required this.onExport,
  });

  final GlobalKey passportKey;
  final InstalledApp app;
  final FullAssessment assessment;
  final TransformationResult? transformation;
  final bool expanded;
  final VoidCallback onToggleEvidence;
  final VoidCallback onExport;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder(
      future: ScanHistoryService().getRecords(),
      builder: (context, snapshot) {
        final records = snapshot.data ?? const [];
        final record = records
            .where((r) => r.packageName == app.packageName)
            .firstOrNull;
        if (record == null) {
          return const Text(
            'The passport will appear after this scan is recorded.',
            style: TextStyle(color: AppTheme.textSecondary),
          );
        }
        return RepaintBoundary(
          key: passportKey,
          child: PrivacyPassportCard(
            record: record,
            transformation: transformation,
            showEvidence: expanded,
            onToggleEvidence: onToggleEvidence,
            onExport: onExport,
          ),
        );
      },
    );
  }
}
