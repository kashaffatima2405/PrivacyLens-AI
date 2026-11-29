import 'package:flutter/material.dart';

import '../core/constants/app_constants.dart';
import '../core/errors/app_exception.dart';
import '../data/models/installed_app.dart';
import '../data/models/monitoring_status.dart';
import '../data/repositories/app_repository.dart';
import '../presentation/load_state.dart';
import '../presentation/screens/apps_screen.dart';
import '../presentation/screens/home_screen.dart';
import '../presentation/screens/settings_screen.dart';
import '../presentation/widgets/consent_dialog.dart';
import 'screens/permission_detail_screen.dart';

/// Bottom navigation shell: Home / Apps / Settings.
///
/// The app list is loaded ONCE here and shared by all tabs, so
/// switching tabs never re-queries PackageManager. Refresh is
/// explicit (pull the Refresh button) and clears the caches.
class AppShell extends StatefulWidget {
  const AppShell({super.key, required this.repository});

  final AppRepository repository;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> with WidgetsBindingObserver {
  int _tabIndex = 0;
  List<InstalledApp> _allApps = <InstalledApp>[];
  String? _errorMessage;
  String? _deviceLabel;
  MonitoringStatus? _monitoring;
  AppLoadState _state = AppLoadState.loading;
  bool _resumeCheckRunning = false;

  AppRepository get _repository => widget.repository;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Phase 3 fix: the missing app-resume check. Every time the
    // app comes back to the foreground, compare the installed
    // list with the snapshot and alert for any new app the
    // broadcast or WorkManager missed. This runs AFTER the list
    // load (which never touches the snapshot), so a refresh can
    // never mark a new app as seen before notification processing.
    if (state == AppLifecycleState.resumed) {
      _runResumeCheck();
    }
  }

  /// Snapshot comparison on resume. Does nothing when monitoring
  /// is off. Shows the consent dialog for a newly found app, and
  /// also re-checks for a pending Scan Now tap.
  Future<void> _runResumeCheck() async {
    if (_resumeCheckRunning || _state != AppLoadState.loaded) return;
    _resumeCheckRunning = true;
    try {
      await _repository.ensureMonitoringWork();
      final found = await _repository.checkNewAppsNow();
      if (found.isNotEmpty && mounted) {
        // Refresh the list so the new app is visible, then offer
        // the consent dialog for the first newly found app.
        final apps = await _repository.refreshInstalledApps();
        if (!mounted) return;
        setState(() => _allApps = apps);
        await _onAppTapped(found.first);
      } else {
        await _handlePendingScan();
      }
      final status = await _repository.monitoringStatus();
      if (mounted) setState(() => _monitoring = status);
    } catch (_) {
      // Resume check is best-effort; a failure here must not
      // break the app. Settings > Diagnostics shows the last
      // successful check and any delivery error.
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
      // Phase 3: after the first load, run the snapshot comparison
      // immediately (in case an app was installed while PrivacyLens
      // was closed) and re-schedule the periodic check if needed.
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

  /// A notification's Scan Now action opens the app with a pending
  /// package. Show the normal consent dialog for that app.
  /// Unlike Phase 2, this is NOT once-only: a notification can be
  /// tapped while the app is already open, so every resume
  /// re-checks for a new pending package. The native side clears
  /// the pending package after read, so the same tap is never
  /// handled twice.
  Future<void> _handlePendingScan() async {
    final packageName = await _repository.pendingScanPackage();
    if (packageName == null || !mounted) return;
    final match = _allApps.where((a) => a.packageName == packageName);
    if (match.isEmpty) return;
    await _onAppTapped(match.first);
  }

  Future<void> _onAppTapped(InstalledApp app) async {
    final consented = await showScanConsentDialog(context, app);
    if (!consented || !mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder:
            (_) => PermissionDetailScreen(app: app, repository: _repository),
      ),
    );
  }

  void _goToTab(int index) => setState(() => _tabIndex = index);

  Future<void> _onMonitoringChanged() async {
    try {
      final status = await _repository.monitoringStatus();
      if (mounted) setState(() => _monitoring = status);
    } catch (_) {
      // Monitoring status is best-effort on the dashboard; the
      // Settings screen shows the full error if it fails there.
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: _buildTab(),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _tabIndex,
        onTap: _goToTab,
        items: const <BottomNavigationBarItem>[
          BottomNavigationBarItem(
            icon: Icon(Icons.home_outlined),
            activeIcon: Icon(Icons.home),
            label: 'Home',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.apps_outlined),
            activeIcon: Icon(Icons.apps),
            label: 'Apps',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.settings_outlined),
            activeIcon: Icon(Icons.settings),
            label: 'Settings',
          ),
        ],
      ),
    );
  }

  Widget _buildTab() {
    switch (_tabIndex) {
      case 0:
        return HomeScreen(
          apps: _allApps,
          state: _state,
          errorMessage: _errorMessage,
          deviceLabel: _deviceLabel,
          monitoring: _monitoring,
          onRetry: () => _load(forceRefresh: true),
          onRefresh: () => _load(forceRefresh: true),
          onViewApps: () => _goToTab(1),
          onGoToSettings: () => _goToTab(2),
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
      default:
        return SettingsScreen(
          repository: _repository,
          deviceLabel: _deviceLabel,
          onMonitoringChanged: _onMonitoringChanged,
        );
    }
  }
}
