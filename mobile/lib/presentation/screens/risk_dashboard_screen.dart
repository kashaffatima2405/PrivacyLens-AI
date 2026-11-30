import 'package:flutter/material.dart';

import '../../core/l10n/explanation_language.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/permission_categorizer.dart';
import '../../core/utils/recommendations.dart';
import '../../core/utils/risk_scorer.dart';
import '../../core/utils/voice_summary.dart';
import '../../data/models/installed_app.dart';
import '../../data/models/permission_result.dart';
import '../../data/repositories/app_repository.dart';
import '../../data/services/preferences_service.dart';
import '../../data/services/voice_controller.dart';
import '../../data/services/voice_service.dart';
import '../widgets/visual_widgets.dart';
import 'assessment_screen.dart';

/// Privacy risk dashboard for one app (Phase 4).
///
/// - Circular privacy exposure score, 0-100.
/// - Overall risk level: Low, Moderate, High, or Critical.
/// - Red: high-risk access requiring attention.
/// - Orange: potential privacy concerns.
/// - Green: low-risk access.
/// - Grey: unknown or insufficient evidence.
///
/// The score is deterministic and evidence-based — never random.
/// It is NOT a probability of hacking or data theft: it measures
/// how much sensitive access the app currently has, and whether
/// its policy explains that access. Missing evidence stays
/// unknown (grey), never safe and never malicious.
///
/// Every permission card explains: what the app can access, why
/// it may be sensitive, whether it is currently granted, whether
/// the policy explains its purpose, and what the user can do.
/// Technical details (exact Android names) appear only inside
/// each card's expandable details.
class RiskDashboardScreen extends StatelessWidget {
  const RiskDashboardScreen({
    super.key,
    required this.app,
    required this.permissions,
    required this.score,
    required this.repository,
    this.policyUrl,
  });

  final InstalledApp app;
  final PermissionResult permissions;
  final RiskScore score;
  final AppRepository repository;
  final String? policyUrl;

  Color get _levelColor {
    switch (score.level) {
      case RiskLevel.low:
        return AppTheme.success;
      case RiskLevel.moderate:
        return AppTheme.warning;
      case RiskLevel.high:
        return Colors.orange;
      case RiskLevel.critical:
        return AppTheme.danger;
    }
  }

  @override
  Widget build(BuildContext context) {
    final recommendations = buildRecommendations(
      score,
      policyUrl: policyUrl,
    );
    return Scaffold(
      appBar: AppBar(title: Text('Privacy report — ${app.appName}')),
      body: ListView(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  children: [
                    ScoreRing(
                      score: score.score,
                      levelLabel: score.level.label,
                      size: 150,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      score.level.label,
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.bold,
                        color: _levelColor,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      score.level.explanation,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: AppTheme.textMuted,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Privacy exposure score: ${score.score} out of 100. '
                      'This is not a chance of being hacked — it measures '
                      'how much private access this app currently has. '
                      '${score.grantedDangerousCount} sensitive permission(s) '
                      'are currently allowed.',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: AppTheme.textMuted,
                        fontSize: 12,
                      ),
                    ),
                    if (!score.policyAvailable)
                      const Padding(
                        padding: EdgeInsets.only(top: 8),
                        child: Text(
                          'No privacy policy was checked yet, so some access '
                          'is shown as Unknown. Run the full AI assessment '
                          'to compare with the app\u2019s policy.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: AppTheme.textMuted,
                            fontSize: 12,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: _ListenRow(app: app, score: score),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: OutlinedButton.icon(
              onPressed:
                  () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder:
                          (_) => AssessmentScreen(
                            app: app,
                            repository: repository,
                          ),
                    ),
                  ),
              icon: const Icon(Icons.psychology_outlined),
              label: const Text('Run full AI assessment'),
            ),
          ),
          _Section(
            title: 'Needs attention',
            subtitle:
                'Allowed sensitive access that the policy does not explain.',
            color: AppTheme.danger,
            items: score.redItems,
            repository: repository,
            app: app,
          ),
          _Section(
            title: 'Potential concern',
            subtitle:
                'Allowed sensitive access that the policy mentions, but is still sensitive.',
            color: Colors.orange,
            items: score.orangeItems,
            repository: repository,
            app: app,
          ),
          _Section(
            title: 'Low risk',
            subtitle:
                'Access the app does not currently have, or that Android allows automatically.',
            color: AppTheme.success,
            items: score.greenItems,
            repository: repository,
            app: app,
          ),
          _Section(
            title: 'Unknown',
            subtitle:
                'Allowed sensitive access with no policy to check against. Not safe, not unsafe — unknown.',
            color: AppTheme.textMuted,
            items: score.greyItems,
            repository: repository,
            app: app,
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Text(
              'What you can do',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          ...recommendations.map(
            (rec) => _RecommendationCard(
              recommendation: rec,
              repository: repository,
              app: app,
              policyUrl: policyUrl,
            ),
          ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }
}

/// Listen row (Phase 8): speaks the concise voice summary in
/// the user's explanation language, or in the other language.
/// Handles the missing-Urdu-voice case by falling back to Roman
/// Urdu and saying so.
class _ListenRow extends StatefulWidget {
  const _ListenRow({required this.app, required this.score});

  final InstalledApp app;
  final RiskScore score;

  @override
  State<_ListenRow> createState() => _ListenRowState();
}

/// Listen / Stop through the shared VoiceController, so speech
/// here obeys the same rules as everywhere else: one voice at a
/// time, Stop from any screen, no overlap.
class _ListenRowState extends State<_ListenRow> {
  final PreferencesService _prefs = PreferencesService();
  final VoiceService _voice = VoiceService();
  ExplanationLanguage _language = ExplanationLanguage.english;
  bool _voiceEnabled = true;
  String? _note;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final language = await _prefs.getLanguage();
    final enabled = await _prefs.isVoiceEnabled();
    if (!mounted) return;
    setState(() {
      _language = language;
      _voiceEnabled = enabled;
    });
  }

  Future<void> _listen(ExplanationLanguage language) async {
    final controller = sharedVoiceController;
    if (controller.isSpeaking || controller.isPaused) {
      await controller.stop();
      return;
    }
    final categories = <PermissionCategory>{};
    for (final item in widget.score.items) {
      if (item.permission.granted &&
          item.permission.isDangerous &&
          item.category.isSensitive) {
        categories.add(item.category);
      }
    }
    final text = buildVoiceSummary(
      appName: widget.app.appName,
      score: widget.score.score,
      level: widget.score.level,
      grantedSensitiveCategories: categories.toList(),
      policyAvailable: widget.score.policyAvailable,
      policyExplainsSensitive: widget.score.orangeItems.isNotEmpty,
      language: language,
    );
    if (!await _voice.isTtsAvailable()) {
      if (mounted) {
        setState(
          () => _note = 'Voice output is not available on this phone.',
        );
      }
      return;
    }
    var speakLanguage = language;
    if (language == ExplanationLanguage.urdu &&
        await _voice.languageAvailability(language) == 'missingData') {
      speakLanguage = ExplanationLanguage.romanUrdu;
      if (mounted) {
        setState(
          () =>
              _note =
                  'Urdu voice is not installed on this phone, so this is spoken in Roman Urdu.',
        );
      }
    }
    final started = await controller.speak(
      text,
      language: speakLanguage,
      label: 'Privacy report',
    );
    if (!started && mounted) {
      setState(() => _note = 'Voice output could not start on this phone.');
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_voiceEnabled) return const SizedBox.shrink();
    return Column(
      children: [
        ListenableBuilder(
          listenable: sharedVoiceController,
          builder: (context, _) {
            final speaking =
                sharedVoiceController.isSpeaking ||
                sharedVoiceController.isPaused;
            return Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _listen(_language),
                    icon: Icon(
                      speaking
                          ? Icons.stop_circle_outlined
                          : Icons.volume_up_outlined,
                    ),
                    label: Text(speaking ? 'Stop' : 'Listen'),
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
                          ? 'Listen in English'
                          : 'Listen in Urdu',
                    ),
                  ),
                ),
              ],
            );
          },
        ),
        if (_note != null) ...[
          const SizedBox(height: 6),
          Text(
            _note!,
            style: const TextStyle(color: AppTheme.textMuted, fontSize: 12),
          ),
        ],
      ],
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({
    required this.title,
    required this.subtitle,
    required this.color,
    required this.items,
    required this.repository,
    required this.app,
  });

  final String title;
  final String subtitle;
  final Color color;
  final List<RiskItem> items;
  final AppRepository repository;
  final InstalledApp app;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 12,
                    height: 12,
                    decoration: BoxDecoration(
                      color: color,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '$title (${items.length})',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                subtitle,
                style: const TextStyle(
                  color: AppTheme.textMuted,
                  fontSize: 12,
                ),
              ),
              const SizedBox(height: 8),
              ...items.map(
                (item) => _RiskCard(
                  item: item,
                  repository: repository,
                  app: app,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RiskCard extends StatelessWidget {
  const _RiskCard({
    required this.item,
    required this.repository,
    required this.app,
  });

  final RiskItem item;
  final AppRepository repository;
  final InstalledApp app;

  @override
  Widget build(BuildContext context) {
    final permission = item.permission;
    final category = item.category;
    return Card(
      elevation: 0,
      color: AppTheme.navySurfaceLight,
      child: ExpansionTile(
        title: Text(
          category.title,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Text(
          permission.granted
              ? 'Currently allowed'
              : 'Not allowed right now',
          style: const TextStyle(color: AppTheme.textMuted, fontSize: 12),
        ),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _fact('What it can access', category.explanation),
                _fact('Why it may be sensitive', category.whySensitive),
                _fact(
                  'Currently allowed',
                  permission.granted
                      ? 'Yes — Android says this permission is on right now. PrivacyLens cannot tell who turned it on, or when.'
                      : 'No — the app cannot use this access right now.',
                ),
                _fact('Policy explains it', item.policyNote),
                _fact('What you can do', category.actionHint),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: () => repository.openAppSettings(app.packageName),
                  icon: const Icon(Icons.settings_outlined, size: 18),
                  label: const Text('Open in Android settings'),
                ),
                const SizedBox(height: 4),
                Text(
                  'Exact name: ${permission.name} (${permission.protectionLevel})',
                  style: const TextStyle(
                    color: AppTheme.textMuted,
                    fontSize: 11,
                    fontFamily: 'monospace',
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _fact(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: 12,
            ),
          ),
          Text(value, style: const TextStyle(fontSize: 13)),
        ],
      ),
    );
  }
}

class _RecommendationCard extends StatelessWidget {
  const _RecommendationCard({
    required this.recommendation,
    required this.repository,
    required this.app,
    required this.policyUrl,
  });

  final PrivacyRecommendation recommendation;
  final AppRepository repository;
  final InstalledApp app;
  final String? policyUrl;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
      child: Card(
        child: ListTile(
          leading: const Icon(Icons.check_circle_outline),
          title: Text(recommendation.title),
          subtitle: Text(recommendation.detail),
          trailing: const Icon(Icons.arrow_forward_ios, size: 14),
          onTap: () async {
            if (recommendation.action == 'policy' && policyUrl != null) {
              await repository.openUrl(policyUrl!);
            } else {
              await repository.openAppSettings(app.packageName);
            }
          },
        ),
      ),
    );
  }
}
