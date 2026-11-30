import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/l10n/app_language.dart';
import '../../core/l10n/app_strings.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/insights.dart';
import '../../core/utils/risk_scorer.dart';
import '../../data/models/installed_app.dart';
import '../../data/models/monitoring_status.dart';
import '../../data/models/scan_record.dart';
import '../../data/services/scan_history_service.dart';
import '../../data/services/voice_controller.dart';
import '../../core/utils/voice_summary.dart';
import '../load_state.dart';
import '../widgets/brand_painters.dart';
import '../widgets/app_icon_image.dart';
import '../widgets/state_widgets.dart';
import '../widgets/visual_widgets.dart';

/// Home — Privacy Command Center (Premium §5).
///
/// The first screen communicates the essentials within five
/// seconds: brand, monitoring state, privacy overview from real
/// scans, one Start button, three numbers, four quick actions,
/// and the latest real scans. No long greetings, no paragraphs.
class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.apps,
    required this.state,
    required this.errorMessage,
    required this.deviceLabel,
    required this.monitoring,
    required this.onRetry,
    required this.onRefresh,
    required this.onViewApps,
    required this.onGoToSettings,
    required this.onGoToScanner,
    required this.onGoToInsights,
    required this.onOpenRadar,
    required this.onAskLens,
    required this.onAppTapped,
    required this.voiceController,
  });

  final List<InstalledApp> apps;
  final AppLoadState state;
  final String? errorMessage;
  final String? deviceLabel;
  final MonitoringStatus? monitoring;
  final VoidCallback onRetry;
  final VoidCallback onRefresh;
  final VoidCallback onViewApps;
  final VoidCallback onGoToSettings;
  final VoidCallback onGoToScanner;
  final VoidCallback onGoToInsights;
  final VoidCallback onOpenRadar;
  final VoidCallback onAskLens;
  final void Function(InstalledApp app) onAppTapped;
  final VoiceController voiceController;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final ScanHistoryService _history = ScanHistoryService();
  InsightsSummary? _insights;

  @override
  void initState() {
    super.initState();
    _loadInsights();
  }

  Future<void> _loadInsights() async {
    final records = await _history.getRecords();
    if (mounted) setState(() => _insights = summarizeScans(records));
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: appLanguageNotifier,
      builder: (context, _) {
        final lang = appLanguageNotifier.value;
        String ui(String key) => AppStrings.ui(key, lang);
        return Scaffold(
          body: SafeArea(
            child: switch (widget.state) {
              AppLoadState.loading => const LoadingState(
                message: 'Loading your apps…',
              ),
              AppLoadState.error => ErrorState(
                message: widget.errorMessage ?? 'Could not load apps.',
                onRetry: widget.onRetry,
              ),
              AppLoadState.unsupported => ErrorState(
                message: 'PrivacyLens needs Android 12 or newer.',
                onRetry: widget.onRetry,
              ),
              AppLoadState.loaded => RefreshIndicator(
                onRefresh: () async => widget.onRefresh(),
                child: _CommandCenter(
                  apps: widget.apps,
                  monitoring: widget.monitoring,
                  insights: _insights,
                  deviceLabel: widget.deviceLabel,
                  language: lang,
                  ui: ui,
                  voiceController: widget.voiceController,
                  onViewApps: widget.onViewApps,
                  onGoToSettings: widget.onGoToSettings,
                  onGoToScanner: widget.onGoToScanner,
                  onGoToInsights: widget.onGoToInsights,
                  onOpenRadar: widget.onOpenRadar,
                  onAskLens: widget.onAskLens,
                  onAppTapped: widget.onAppTapped,
                ),
              ),
            },
          ),
        );
      },
    );
  }
}

class _CommandCenter extends StatelessWidget {
  const _CommandCenter({
    required this.apps,
    required this.monitoring,
    required this.insights,
    required this.deviceLabel,
    required this.language,
    required this.ui,
    required this.voiceController,
    required this.onViewApps,
    required this.onGoToSettings,
    required this.onGoToScanner,
    required this.onGoToInsights,
    required this.onOpenRadar,
    required this.onAskLens,
    required this.onAppTapped,
  });

  final List<InstalledApp> apps;
  final MonitoringStatus? monitoring;
  final InsightsSummary? insights;
  final String? deviceLabel;
  final AppLanguage language;
  final String Function(String key) ui;
  final VoiceController voiceController;
  final VoidCallback onViewApps;
  final VoidCallback onGoToSettings;
  final VoidCallback onGoToScanner;
  final VoidCallback onGoToInsights;
  final VoidCallback onOpenRadar;
  final VoidCallback onAskLens;
  final void Function(InstalledApp app) onAppTapped;

  @override
  Widget build(BuildContext context) {
    final scanned = insights?.totalScanned ?? 0;
    final needsAttention = insights?.needsAttentionCount ?? 0;
    final average = insights?.averageScore ?? 0;
    final monitoringOn = monitoring?.enabled ?? false;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: <Widget>[
        _Header(
          monitoringOn: monitoringOn,
          language: language,
          onGoToSettings: onGoToSettings,
        ),
        const SizedBox(height: 14),
        _HeroCard(
          monitoringOn: monitoringOn,
          scanned: scanned,
          average: average,
          needsAttention: needsAttention,
          totalApps: apps.length,
          language: language,
          ui: ui,
          voiceController: voiceController,
          onStartScan: onViewApps,
          onOpenRadar: onOpenRadar,
        ),
        const SizedBox(height: 14),
        Row(
          children: <Widget>[
            Expanded(
              child: StatCard(
                label: ui('installedApps'),
                value: '${apps.length}',
                icon: Icons.apps,
                color: AppTheme.electricCyan,
                onTap: onViewApps,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: StatCard(
                label: ui('reviewedApps'),
                value: '$scanned',
                icon: Icons.fact_check_outlined,
                color: AppTheme.neonTurquoise,
                onTap: onGoToInsights,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: StatCard(
                label: ui('needsAttention'),
                value: '$needsAttention',
                icon: Icons.warning_amber_outlined,
                color:
                    needsAttention > 0
                        ? AppTheme.riskHigh
                        : AppTheme.riskLow,
                onTap: onGoToInsights,
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        SectionHeader(title: ui('quickActions')),
        const SizedBox(height: 10),
        GridView.count(
          crossAxisCount: 4,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          childAspectRatio: 0.82,
          children: <Widget>[
            _QuickAction(
              icon: Icons.radar,
              label: ui('privacyRadar'),
              onTap: onOpenRadar,
            ),
            _QuickAction(
              icon: Icons.document_scanner_outlined,
              label: ui('scanDocument'),
              onTap: onGoToScanner,
            ),
            _QuickAction(
              icon: Icons.smart_toy_outlined,
              label: ui('askLens'),
              onTap: onAskLens,
            ),
            _QuickAction(
              icon: Icons.assessment_outlined,
              label: ui('privacyReport'),
              onTap: onGoToInsights,
            ),
          ],
        ),
        const SizedBox(height: 18),
        SectionHeader(title: ui('recentScans')),
        const SizedBox(height: 10),
        _RecentScans(
          apps: apps,
          ui: ui,
          onAppTapped: onAppTapped,
          onGoToApps: onViewApps,
        ),
        const SizedBox(height: 18),
        const _ValueCards(),
      ],
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.monitoringOn,
    required this.language,
    required this.onGoToSettings,
  });

  final bool monitoringOn;
  final AppLanguage language;
  final VoidCallback onGoToSettings;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        const LogoWidget(size: 42),
        const SizedBox(width: 10),
        const Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                'PrivacyLens AI',
                style: TextStyle(
                  color: AppTheme.textPrimary,
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
              Text(
                'See the Risk. Hear the Truth. Stay in Control.',
                style: TextStyle(
                  color: AppTheme.textSecondary,
                  fontSize: 10,
                ),
              ),
            ],
          ),
        ),
        _LanguageButton(language: language),
        const SizedBox(width: 6),
        IconButton(
          icon: Icon(
            monitoringOn
                ? Icons.notifications_active_outlined
                : Icons.notifications_off_outlined,
            color:
                monitoringOn
                    ? AppTheme.neonTurquoise
                    : AppTheme.textSecondary,
          ),
          tooltip:
              monitoringOn
                  ? AppStrings.ui('monitoringOn', language)
                  : AppStrings.ui('monitoringOff', language),
          onPressed: onGoToSettings,
        ),
      ],
    );
  }
}

class _LanguageButton extends StatelessWidget {
  const _LanguageButton({required this.language});

  final AppLanguage language;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<AppLanguage>(
      icon: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: AppTheme.cardSurface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppTheme.border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const Icon(Icons.language, size: 16, color: AppTheme.textSecondary),
            const SizedBox(width: 4),
            Text(
              language == AppLanguage.english
                  ? 'EN'
                  : language == AppLanguage.urdu
                  ? 'اردو'
                  : 'Roman',
              style: const TextStyle(
                color: AppTheme.textPrimary,
                fontWeight: FontWeight.w600,
                fontSize: 12,
              ),
            ),
          ],
        ),
      ),
      tooltip: 'Language',
      onSelected: (lang) => appLanguageNotifier.value = lang,
      itemBuilder:
          (context) => <PopupMenuEntry<AppLanguage>>[
            for (final lang in AppLanguage.values)
              PopupMenuItem<AppLanguage>(
                value: lang,
                child: Text(lang.label),
              ),
          ],
    );
  }
}

class _HeroCard extends StatelessWidget {
  const _HeroCard({
    required this.monitoringOn,
    required this.scanned,
    required this.average,
    required this.needsAttention,
    required this.totalApps,
    required this.language,
    required this.ui,
    required this.voiceController,
    required this.onStartScan,
    required this.onOpenRadar,
  });

  final bool monitoringOn;
  final int scanned;
  final int average;
  final int needsAttention;
  final int totalApps;
  final AppLanguage language;
  final String Function(String key) ui;
  final VoiceController voiceController;
  final VoidCallback onStartScan;
  final VoidCallback onOpenRadar;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: AppTheme.glassDecoration(radius: 24),
      padding: const EdgeInsets.all(18),
      child: Column(
        children: <Widget>[
          Row(
            children: <Widget>[
              ShieldHero(size: 110, monitoringOn: monitoringOn),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color:
                            monitoringOn
                                ? AppTheme.riskLow.withValues(alpha: 0.15)
                                : AppTheme.riskUnknown.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        monitoringOn
                            ? ui('monitoringOn')
                            : ui('monitoringOff'),
                        style: TextStyle(
                          color:
                              monitoringOn
                                  ? AppTheme.riskLow
                                  : AppTheme.textSecondary,
                          fontWeight: FontWeight.w600,
                          fontSize: 12,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      ui('privacyOverview'),
                      style: const TextStyle(
                        color: AppTheme.textPrimary,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      scanned == 0
                          ? '$totalApps apps on this phone — none checked yet.'
                          : '$scanned checked · average $average/100'
                              '${needsAttention > 0 ? ' · $needsAttention need attention' : ' · all clear so far'}',
                      style: const TextStyle(
                        color: AppTheme.textSecondary,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: <Widget>[
              Expanded(
                child: _GradientButton(
                  label: ui('startScan'),
                  icon: Icons.shield_outlined,
                  onTap: () {
                    HapticFeedback.lightImpact();
                    onStartScan();
                  },
                ),
              ),
              const SizedBox(width: 10),
              _ListenOverviewButton(
                totalApps: totalApps,
                scanned: scanned,
                average: average,
                needsAttention: needsAttention,
                language: language,
                voiceController: voiceController,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _GradientButton extends StatelessWidget {
  const _GradientButton({
    required this.label,
    required this.icon,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 48,
        decoration: BoxDecoration(
          gradient: AppTheme.brandGradient,
          borderRadius: BorderRadius.circular(14),
          boxShadow: <BoxShadow>[
            BoxShadow(
              color: AppTheme.violet.withValues(alpha: 0.35),
              blurRadius: 14,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        alignment: Alignment.center,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            Icon(icon, color: Colors.white, size: 20),
            const SizedBox(width: 8),
            Text(
              label,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w700,
                fontSize: 15,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ListenOverviewButton extends StatelessWidget {
  const _ListenOverviewButton({
    required this.totalApps,
    required this.scanned,
    required this.average,
    required this.needsAttention,
    required this.language,
    required this.voiceController,
  });

  final int totalApps;
  final int scanned;
  final int average;
  final int needsAttention;
  final AppLanguage language;
  final VoiceController voiceController;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: voiceController,
      builder: (context, _) {
        final speaking = voiceController.isSpeaking;
        return GestureDetector(
          onTap: () async {
            HapticFeedback.lightImpact();
            if (speaking || voiceController.isPaused) {
              await voiceController.stop();
              return;
            }
            final summary = buildOverviewVoiceSummary(
              totalApps: totalApps,
              scannedCount: scanned,
              averageScore: average,
              needsAttentionCount: needsAttention,
              language: language.explanation,
            );
            final started = await voiceController.speak(
              summary,
              language: language.explanation,
              label: 'Phone overview',
            );
            if (!started && context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Voice output is not available right now.'),
                ),
              );
            }
          },
          child: Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: AppTheme.cardSurfaceLight,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppTheme.border),
            ),
            child: Icon(
              speaking ? Icons.stop : Icons.volume_up_outlined,
              color:
                  speaking ? AppTheme.riskHigh : AppTheme.neonTurquoise,
            ),
          ),
        );
      },
    );
  }
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        HapticFeedback.lightImpact();
        onTap();
      },
      child: Container(
        decoration: AppTheme.cardDecoration(),
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                gradient: AppTheme.brandGradient,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: Colors.white, size: 20),
            ),
            const SizedBox(height: 6),
            Text(
              label,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AppTheme.textPrimary,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RecentScans extends StatelessWidget {
  const _RecentScans({
    required this.apps,
    required this.ui,
    required this.onAppTapped,
    required this.onGoToApps,
  });

  final List<InstalledApp> apps;
  final String Function(String key) ui;
  final void Function(InstalledApp app) onAppTapped;
  final VoidCallback onGoToApps;

  @override
  Widget build(BuildContext context) {
    final history = ScanHistoryService();
    return FutureBuilder(
      future: history.getRecords(),
      builder: (context, snapshot) {
        final records = snapshot.data ?? const <ScanRecord>[];
        final seen = <String>{};
        final shown = <ScanRecord>[];
        for (final record in records) {
          if (seen.contains(record.packageName)) continue;
          seen.add(record.packageName);
          shown.add(record);
          if (shown.length >= 3) break;
        }
        if (shown.isEmpty) {
          return Container(
            padding: const EdgeInsets.all(16),
            decoration: AppTheme.cardDecoration(),
            child: Row(
              children: <Widget>[
                const Icon(
                  Icons.radar,
                  color: AppTheme.electricCyan,
                  size: 28,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    ui('noScansYet'),
                    style: const TextStyle(color: AppTheme.textSecondary),
                  ),
                ),
                TextButton(
                  onPressed: onGoToApps,
                  child: Text(ui('checkAnApp')),
                ),
              ],
            ),
          );
        }
        return Column(
          children:
              shown.map((record) {
                final app = apps
                    .where((a) => a.packageName == record.packageName)
                    .firstOrNull;
                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: AppIconImage(
                    packageName: record.packageName,
                    appName: record.appName,
                    size: 42,
                    iconBase64: app?.iconBase64,
                  ),
                  title: Text(
                    record.appName,
                    style: const TextStyle(color: AppTheme.textPrimary),
                  ),
                  subtitle: Text(
                    '${record.level.label} exposure',
                    style: const TextStyle(color: AppTheme.textSecondary),
                  ),
                  trailing: Text(
                    '${record.score}',
                    style: TextStyle(
                      color: AppTheme.colorForLevel(record.level.label),
                      fontWeight: FontWeight.bold,
                      fontSize: 18,
                    ),
                  ),
                  onTap: app == null ? null : () => onAppTapped(app),
                );
              }).toList(),
        );
      },
    );
  }
}

class _ValueCards extends StatelessWidget {
  const _ValueCards();

  @override
  Widget build(BuildContext context) {
    return const Column(
      children: <Widget>[
        ValueCard(
          icon: Icons.visibility_outlined,
          title: 'See the Risk',
          line: 'A real exposure score for every app you check — from its actual permissions and its real policy.',
        ),
        SizedBox(height: 10),
        ValueCard(
          icon: Icons.hearing_outlined,
          title: 'Hear the Truth',
          line: 'Lens reads the result aloud in English or Urdu, plainly — including what is still unknown.',
        ),
        SizedBox(height: 10),
        ValueCard(
          icon: Icons.shield_outlined,
          title: 'Stay in Control',
          line: 'Nothing is scanned or sent without your permission. You decide; PrivacyLens explains.',
        ),
      ],
    );
  }
}
