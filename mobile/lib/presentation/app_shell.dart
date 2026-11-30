import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/constants/app_constants.dart';
import '../core/errors/app_exception.dart';
import '../core/l10n/app_language.dart';
import '../core/l10n/app_strings.dart';
import '../core/l10n/explanation_language.dart';
import '../core/theme/app_theme.dart';
import '../core/utils/insights.dart';
import '../core/utils/voice_commands.dart';
import '../core/utils/voice_summary.dart';
import '../data/models/installed_app.dart';
import '../data/models/monitoring_status.dart';
import '../data/repositories/app_repository.dart';
import '../data/services/app_events_service.dart';
import '../data/services/preferences_service.dart';
import '../data/services/scan_history_service.dart';
import '../data/services/voice_controller.dart';
import '../presentation/load_state.dart';
import '../presentation/screens/apps_screen.dart';
import '../presentation/screens/home_screen.dart';
import '../presentation/screens/insights_screen.dart';
import '../presentation/screens/radar_screen.dart';
import '../presentation/screens/scanner_screen.dart';
import '../presentation/screens/settings_screen.dart';
import '../presentation/widgets/consent_dialog.dart';
import '../presentation/widgets/lens_panel.dart';
import '../presentation/widgets/voice_player_bar.dart';
import 'screens/permission_detail_screen.dart';

/// Bottom navigation shell (Premium §4): Home / Apps / Scan /
/// Insights / Settings, with Scan as the prominent central
/// glowing circular action in a floating rounded bar.
///
/// The app list is loaded ONCE here and shared by all tabs, so
/// switching tabs never re-queries PackageManager. Refresh is
/// explicit (pull the Refresh button) and clears the caches.
///
/// Home and Insights are recreated on every visit (via [_tabVisit]
/// in their keys) so their scan-history and language data are
/// always fresh — a scan finished on another tab shows up
/// immediately when the user comes back.
///
/// Lens, the assistant, is reachable from every tab through the
/// floating Lens button — no extra navigation destination.
/// The shared [VoiceController] lives here: its settings are
/// loaded once, backgrounding the app stops playback, and the
/// persistent player bar sits above the navigation bar.
class AppShell extends StatefulWidget {
  const AppShell({super.key, required this.repository});

  final AppRepository repository;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> with WidgetsBindingObserver {
  int _tabIndex = 0;
  int _tabVisit = 0;
  List<InstalledApp> _allApps = <InstalledApp>[];
  String? _errorMessage;
  String? _deviceLabel;
  MonitoringStatus? _monitoring;
  AppLoadState _state = AppLoadState.loading;
  bool _resumeCheckRunning = false;
  StreamSubscription<AppEvent>? _eventsSubscription;
  Timer? _refreshDebounce;
  final PreferencesService _prefs = PreferencesService();
  final ScanHistoryService _history = ScanHistoryService();

  AppRepository get _repository => widget.repository;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _eventsSubscription = _repository.appEvents.listen(
      _onAppEvent,
      onError: (_) {},
    );
    sharedVoiceController.loadSettings();
    _loadLanguageAndTheme();
    _load();
  }

  Future<void> _loadLanguageAndTheme() async {
    final langCode = await _prefs.getAppLanguageCode();
    if (langCode != null) {
      appLanguageNotifier.value = appLanguageFromCode(langCode);
    }
    final theme = await _prefs.getThemeMode();
    if (theme == 'light') {
      appThemeModeNotifier.value = ThemeMode.light;
    }
    // Persist language changes made anywhere (Home switch, Lens
    // panel, Settings) — one listener, no prop-drilling.
    appLanguageNotifier.addListener(_persistLanguage);
  }

  Future<void> _persistLanguage() async {
    final language = appLanguageNotifier.value;
    await _prefs.setAppLanguageCode(language.code);
    await _prefs.setLanguage(language.explanation);
  }

  void _onAppEvent(AppEvent event) {
    if (_state != AppLoadState.loaded) return;
    _refreshDebounce?.cancel();
    _refreshDebounce = Timer(const Duration(milliseconds: 500), () async {
      if (!mounted) return;
      try {
        final apps = await _repository.refreshInstalledApps();
        if (!mounted) return;
        setState(() => _allApps = apps);
      } catch (_) {
        // Refresh is best-effort; the resume check is the fallback.
      }
    });
  }

  @override
  void dispose() {
    _eventsSubscription?.cancel();
    _refreshDebounce?.cancel();
    appLanguageNotifier.removeListener(_persistLanguage);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Backgrounding the app stops playback (Premium §13).
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      sharedVoiceController.stop();
    }
    if (state == AppLifecycleState.resumed) {
      _runResumeCheck();
    }
  }

  Future<void> _runResumeCheck() async {
    if (_resumeCheckRunning || _state != AppLoadState.loaded) return;
    _resumeCheckRunning = true;
    try {
      await _repository.ensureMonitoringWork();
      final found = await _repository.checkNewAppsNow();
      if (found.isNotEmpty && mounted) {
        final apps = await _repository.refreshInstalledApps();
        if (!mounted) return;
        setState(() => _allApps = apps);
      }
      await _handlePendingScan();
      final status = await _repository.monitoringStatus();
      if (mounted) setState(() => _monitoring = status);
    } catch (_) {
      // Resume check is best-effort; Settings > Diagnostics shows
      // the last successful check and any delivery error.
    } finally {
      _resumeCheckRunning = false;
    }
  }

  Future<void> _load({bool forceRefresh = false}) async {
    if (forceRefresh) {
      setState(() => _state = AppLoadState.loading);
    } else {
      setState(() {
        _state = AppLoadState.loading;
        _errorMessage = null;
      });
    }
    try {
      final device = await _repository.deviceInfo();
      final sdkInt = device['sdkInt'] as int? ?? 0;
      final model = device['model'] as String? ?? '';
      final manufacturer = device['manufacturer'] as String? ?? '';
      _deviceLabel =
          model.isNotEmpty
              ? '$manufacturer $model · Android $sdkInt'
              : null;
      if (sdkInt != 0 && sdkInt < AppConstants.minSupportedSdk) {
        setState(() => _state = AppLoadState.unsupported);
        return;
      }
      final apps =
          forceRefresh
              ? await _repository.refreshInstalledApps()
              : await _repository.loadInstalledApps();
      MonitoringStatus? monitoring;
      try {
        monitoring = await _repository.monitoringStatus();
      } catch (_) {
        monitoring = MonitoringStatus.disabled();
      }
      if (!mounted) return;
      setState(() {
        _allApps = apps;
        _monitoring = monitoring;
        _state = AppLoadState.loaded;
      });
      await _repository.ensureMonitoringWork();
      await _runResumeCheck();
      await _handlePendingScan();
    } on AppScannerException catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.message;
        _state = AppLoadState.error;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Could not load installed apps: $e';
        _state = AppLoadState.error;
      });
    }
  }

  Future<void> _handlePendingScan() async {
    final packageName = await _repository.pendingScanPackage();
    if (packageName == null || !mounted) return;
    final match = _allApps.where((a) => a.packageName == packageName);
    if (match.isEmpty) return;
    await _onAppTapped(match.first);
  }

  Future<void> _onAppTapped(InstalledApp app) async {
    final consented = await showScanConsentDialog(context, app);
    await _repository.recordScanDecision(app.packageName);
    if (!consented || !mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder:
            (_) => PermissionDetailScreen(app: app, repository: _repository),
      ),
    );
  }

  void _openRadar() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder:
            (_) => RadarScreen(
              apps: _allApps,
              onAppTapped: _onAppTapped,
              onGoToApps: () => _goToTab(1),
            ),
      ),
    );
  }

  Future<void> _openLensPanel() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.cardSurface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder:
          (context) => LensPanel(
            voiceController: sharedVoiceController,
            onCommand: _onVoiceCommand,
            onLanguageChanged: (language) {
              appLanguageNotifier.value = language;
            },
          ),
    );
  }

  /// Resolves a spoken app name against the real installed apps.
  /// Returns every match; the caller asks the user to choose when
  /// there is more than one, and says so honestly when there are
  /// none. Nothing is guessed.
  List<InstalledApp> _resolveApp(String query) {
    final normalized = query.toLowerCase().replaceAll(' ', '');
    if (normalized.isEmpty) return <InstalledApp>[];
    return _allApps.where((app) {
      final name = app.appName.toLowerCase().replaceAll(' ', '');
      final package = app.packageName.toLowerCase();
      return name.contains(normalized) || package.contains(normalized);
    }).toList();
  }

  Future<void> _onVoiceCommand(
    ParsedVoiceCommand parsed,
    String heardText,
  ) async {
    switch (parsed.command) {
      case VoiceCommand.stopSpeaking:
        await sharedVoiceController.stop();
      case VoiceCommand.openScanner:
        _goToTab(2);
      case VoiceCommand.openInsights:
        _goToTab(3);
      case VoiceCommand.goHome:
        _goToTab(0);
      case VoiceCommand.scanThisApp:
        _goToTab(1);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Choose an app to scan.'),
              duration: Duration(seconds: 3),
            ),
          );
        }
      case VoiceCommand.scanNamedApp:
        final matches = _resolveApp(parsed.appQuery);
        if (matches.isEmpty) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  'I could not find an app called “${parsed.appQuery}” on this phone.',
                ),
              ),
            );
          }
        } else if (matches.length == 1) {
          await _onAppTapped(matches.first);
        } else {
          // Ask the user to choose — never guess between matches.
          if (!mounted) return;
          final chosen = await showModalBottomSheet<InstalledApp>(
            context: context,
            backgroundColor: AppTheme.cardSurface,
            shape: const RoundedRectangleBorder(
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            ),
            builder:
                (context) => SafeArea(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      const Padding(
                        padding: EdgeInsets.all(16),
                        child: Text(
                          'Which app did you mean?',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      for (final app in matches)
                        ListTile(
                          title: Text(app.appName),
                          subtitle: Text(app.packageName),
                          onTap: () => Navigator.of(context).pop(app),
                        ),
                    ],
                  ),
                ),
          );
          if (chosen != null) await _onAppTapped(chosen);
        }
      case VoiceCommand.showNeedsAttention:
        _goToTab(3);
      case VoiceCommand.explainReport:
        await _explainLatestReport();
      case VoiceCommand.explainUrdu:
      case VoiceCommand.explainEnglish:
        final language =
            parsed.command == VoiceCommand.explainUrdu
                ? AppLanguage.urdu
                : AppLanguage.english;
        appLanguageNotifier.value = language;
        _goToTab(0);
        final confirmation =
            language == AppLanguage.urdu
                ? 'اب وضاحتیں اردو میں ہوں گی۔'
                : 'Explanations will now be in English.';
        await sharedVoiceController.speak(
          confirmation,
          language: language.explanation,
          label: 'Language',
        );
      case VoiceCommand.readSummary:
        final records = await _history.getRecords();
        final insights = summarizeScans(records);
        final language = appLanguageNotifier.value.explanation;
        final summary = buildOverviewVoiceSummary(
          totalApps: _allApps.length,
          scannedCount: insights.totalScanned,
          averageScore: insights.averageScore,
          needsAttentionCount: insights.needsAttentionCount,
          language: language,
        );
        await sharedVoiceController.speak(
          summary,
          language: language,
          label: 'Phone overview',
        );
      case VoiceCommand.unknown:
        break;
    }
  }

  /// "Explain my privacy report": speaks the most recent scan's
  /// summary, or says honestly that nothing has been scanned yet.
  Future<void> _explainLatestReport() async {
    final records = await _history.getRecords();
    final language = appLanguageNotifier.value.explanation;
    if (records.isEmpty) {
      await sharedVoiceController.speak(
        language == ExplanationLanguage.urdu
            ? 'ابھی کوئی ایپ چیک نہیں کی گئی۔ پہلے کوئی ایپ اسکین کریں۔'
            : 'No app has been checked yet. Scan an app first.',
        language: language,
        label: 'Lens',
      );
      return;
    }
    final latest = records.first;
    final summary = buildVoiceSummary(
      appName: latest.appName,
      score: latest.score,
      level: latest.level,
      grantedSensitiveCategories: latest.grantedSensitiveCategories,
      policyAvailable: latest.policyAvailable,
      policyExplainsSensitive: latest.policyAvailable,
      language: language,
    );
    await sharedVoiceController.speak(
      summary,
      language: language,
      label: latest.appName,
    );
  }

  void _goToTab(int index) => setState(() {
    _tabIndex = index;
    _tabVisit++;
  });

  Future<void> _onMonitoringChanged() async {
    try {
      final status = await _repository.monitoringStatus();
      if (mounted) setState(() => _monitoring = status);
    } catch (_) {
      // Monitoring status is best-effort on the dashboard.
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: appLanguageNotifier,
      builder: (context, _) {
        final lang = appLanguageNotifier.value;
        return Directionality(
          textDirection: lang.textDirection,
          child: Scaffold(
            body: Stack(
              children: <Widget>[
                _buildTab(),
                Positioned(
                  right: 16,
                  bottom: 108,
                  child: _LensFab(onTap: _openLensPanel),
                ),
              ],
            ),
            bottomNavigationBar: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                VoicePlayerBar(controller: sharedVoiceController),
                _PremiumNavBar(
                  currentIndex: _tabIndex,
                  language: lang,
                  onTap: _goToTab,
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildTab() {
    switch (_tabIndex) {
      case 0:
        return HomeScreen(
          key: ValueKey('home-$_tabVisit'),
          apps: _allApps,
          state: _state,
          errorMessage: _errorMessage,
          deviceLabel: _deviceLabel,
          monitoring: _monitoring,
          onRetry: () => _load(forceRefresh: true),
          onRefresh: () => _load(forceRefresh: true),
          onViewApps: () => _goToTab(1),
          onGoToSettings: () => _goToTab(4),
          onGoToScanner: () => _goToTab(2),
          onGoToInsights: () => _goToTab(3),
          onOpenRadar: _openRadar,
          onAskLens: _openLensPanel,
          onAppTapped: _onAppTapped,
          voiceController: sharedVoiceController,
        );
      case 1:
        return AppsScreen(
          apps: _allApps,
          state: _state,
          errorMessage: _errorMessage,
          repository: _repository,
          onRetry: () => _load(forceRefresh: true),
          onRefresh: () => _load(forceRefresh: true),
          onAppTapped: _onAppTapped,
        );
      case 2:
        return ScannerScreen(repository: _repository);
      case 3:
        return InsightsScreen(
          key: ValueKey('insights-$_tabVisit'),
          onGoToApps: () => _goToTab(1),
        );
      case 4:
      default:
        return SettingsScreen(
          repository: _repository,
          deviceLabel: _deviceLabel,
          onMonitoringChanged: _onMonitoringChanged,
        );
    }
  }
}

class _LensFab extends StatelessWidget {
  const _LensFab({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        HapticFeedback.lightImpact();
        onTap();
      },
      child: Container(
        width: 56,
        height: 56,
        decoration: BoxDecoration(
          gradient: AppTheme.brandGradient,
          shape: BoxShape.circle,
          boxShadow: <BoxShadow>[
            BoxShadow(
              color: AppTheme.violet.withValues(alpha: 0.45),
              blurRadius: 16,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: const Icon(Icons.smart_toy_outlined, color: Colors.white, size: 26),
      ),
    );
  }
}

/// Floating rounded navigation bar (Premium §4). Scan is the
/// prominent central circular action with a glowing cyan-violet
/// gradient; the other four destinations sit beside it.
class _PremiumNavBar extends StatelessWidget {
  const _PremiumNavBar({
    required this.currentIndex,
    required this.language,
    required this.onTap,
  });

  final int currentIndex;
  final AppLanguage language;
  final void Function(int index) onTap;

  @override
  Widget build(BuildContext context) {
    String ui(String key) => AppStrings.ui(key, language);
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 14),
      height: 72,
      decoration: AppTheme.glassDecoration(radius: 28),
      child: Row(
        children: <Widget>[
          _NavItem(
            icon: Icons.home_outlined,
            activeIcon: Icons.home,
            label: ui('navHome'),
            selected: currentIndex == 0,
            onTap: () => onTap(0),
          ),
          _NavItem(
            icon: Icons.apps_outlined,
            activeIcon: Icons.apps,
            label: ui('navApps'),
            selected: currentIndex == 1,
            onTap: () => onTap(1),
          ),
          _ScanNavItem(selected: currentIndex == 2, onTap: () => onTap(2)),
          _NavItem(
            icon: Icons.insights_outlined,
            activeIcon: Icons.insights,
            label: ui('navInsights'),
            selected: currentIndex == 3,
            onTap: () => onTap(3),
          ),
          _NavItem(
            icon: Icons.settings_outlined,
            activeIcon: Icons.settings,
            label: ui('navSettings'),
            selected: currentIndex == 4,
            onTap: () => onTap(4),
          ),
        ],
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final IconData activeIcon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color =
        selected ? AppTheme.neonTurquoise : AppTheme.textSecondary;
    return Expanded(
      child: GestureDetector(
        onTap: () {
          HapticFeedback.lightImpact();
          onTap();
        },
        behavior: HitTestBehavior.opaque,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            Icon(selected ? activeIcon : icon, color: color, size: 24),
            const SizedBox(height: 3),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: color,
                fontSize: 11,
                fontWeight:
                    selected ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ScanNavItem extends StatelessWidget {
  const _ScanNavItem({required this.selected, required this.onTap});

  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: () {
          HapticFeedback.lightImpact();
          onTap();
        },
        behavior: HitTestBehavior.opaque,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            Transform.translate(
              offset: const Offset(0, -14),
              child: Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  gradient: AppTheme.brandGradient,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: AppTheme.background,
                    width: 3,
                  ),
                  boxShadow: <BoxShadow>[
                    BoxShadow(
                      color: AppTheme.violet.withValues(alpha: 0.5),
                      blurRadius: 16,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: const Icon(
                  Icons.document_scanner,
                  color: Colors.white,
                  size: 26,
                ),
              ),
            ),
            Transform.translate(
              offset: const Offset(0, -10),
              child: Text(
                'Scan',
                style: TextStyle(
                  color:
                      selected
                          ? AppTheme.neonTurquoise
                          : AppTheme.textSecondary,
                  fontSize: 11,
                  fontWeight:
                      selected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
