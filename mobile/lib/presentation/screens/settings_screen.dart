import 'package:flutter/material.dart';

import '../../core/constants/app_constants.dart';
import '../../core/errors/app_exception.dart';
import '../../core/theme/app_theme.dart';
import '../../data/models/monitoring_status.dart';
import '../../data/repositories/app_repository.dart';
import '../widgets/monitoring_onboarding_dialog.dart';

/// Settings: new-app alerts, notification permission, limits,
/// and about. Every control here does something real — there are
/// no placeholder buttons.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({
    super.key,
    required this.repository,
    required this.deviceLabel,
    required this.onMonitoringChanged,
  });

  final AppRepository repository;
  final String? deviceLabel;
  final VoidCallback onMonitoringChanged;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  MonitoringStatus? _status;
  String? _error;
  String? _notice;
  bool _loading = true;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _loadStatus();
  }

  Future<void> _loadStatus() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final status = await widget.repository.monitoringStatus();
      if (!mounted) return;
      setState(() {
        _status = status;
        _loading = false;
      });
    } on AppScannerException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _status = MonitoringStatus.disabled();
        _loading = false;
      });
    }
  }

  Future<void> _onToggle(bool enabled) async {
    if (_busy) return;
    if (enabled) {
      // Onboarding first: the user must understand what monitoring
      // does before it is turned on.
      final accepted = await showMonitoringOnboardingDialog(context);
      if (!accepted || !mounted) return;
    }
    setState(() {
      _busy = true;
      _notice = null;
      _error = null;
    });
    try {
      final result = await widget.repository.setMonitoringEnabled(enabled);
      final status = await widget.repository.monitoringStatus();
      if (!mounted) return;
      setState(() {
        _status = status;
        _notice =
            result == enabled
                ? (enabled
                    ? 'New app alerts are on. Apps already on your phone will not be reported as new.'
                    : 'New app alerts are off. Background checks have stopped.')
                : 'Monitoring did not change. Please try again.';
      });
      widget.onMonitoringChanged();
    } on AppScannerException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _requestNotificationPermission() async {
    setState(() {
      _busy = true;
      _notice = null;
      _error = null;
    });
    try {
      final granted =
          await widget.repository.requestNotificationPermission();
      final status = await widget.repository.monitoringStatus();
      if (!mounted) return;
      setState(() {
        _status = status;
        _notice =
            granted
                ? 'Notifications are allowed. You will see new app alerts.'
                : 'Notifications are still off. Open Android Settings > Apps > PrivacyLens AI > Notifications to allow them.';
      });
    } on AppScannerException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _checkNow() async {
    setState(() {
      _busy = true;
      _notice = null;
      _error = null;
    });
    try {
      final found = await widget.repository.checkNewAppsNow();
      final status = await widget.repository.monitoringStatus();
      if (!mounted) return;
      setState(() {
        _status = status;
        _notice =
            found.isEmpty
                ? 'No new apps found. Your list is up to date.'
                : found.length == 1
                ? 'Found 1 new app: ${found.first.appName}. A notification was shown.'
                : 'Found ${found.length} new apps. Notifications were shown for each one.';
      });
      widget.onMonitoringChanged();
    } on AppScannerException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _resetBaseline() async {
    setState(() {
      _busy = true;
      _notice = null;
      _error = null;
    });
    try {
      await widget.repository.resetMonitoringBaseline();
      final status = await widget.repository.monitoringStatus();
      if (!mounted) return;
      setState(() {
        _status = status;
        _notice =
            'Done. The apps on your phone now are treated as already seen, so they will not be reported as new.';
      });
    } on AppScannerException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body:
          _loading
              ? const Center(
                child: CircularProgressIndicator(color: AppTheme.tealPrimary),
              )
              : ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  if (_error != null)
                    _MessageCard(message: _error!, isError: true),
                  if (_notice != null) _MessageCard(message: _notice!),
                  if (_error != null || _notice != null)
                    const SizedBox(height: 12),
                  const Text(
                    'New app alerts',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Get a message when a new app is installed, so you can check it if you want to.',
                    style: TextStyle(color: AppTheme.textMuted),
                  ),
                  const SizedBox(height: 12),
                  Card(
                    child: SwitchListTile(
                      title: const Text(
                        'Tell me about new apps',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        (_status?.enabled ?? false)
                            ? 'On — PrivacyLens watches for new installs.'
                            : 'Off — no background checks run.',
                      ),
                      value: _status?.enabled ?? false,
                      onChanged: _busy ? null : _onToggle,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(
                                Icons.notifications_outlined,
                                color: AppTheme.tealBright,
                              ),
                              const SizedBox(width: 8),
                              const Expanded(
                                child: Text(
                                  'Notifications',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w600,
                                    fontSize: 16,
                                  ),
                                ),
                              ),
                              Text(
                                (_status?.notificationsGranted ?? false)
                                    ? 'Allowed'
                                    : (_status?.notificationsPermissionNeeded ??
                                            false)
                                    ? 'Not allowed'
                                    : 'Allowed by Android',
                                style: const TextStyle(
                                  color: AppTheme.textMuted,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          const Text(
                            'Alerts need notification permission on Android 13 and later. Without it, PrivacyLens cannot show you a message when a new app arrives.',
                            style: TextStyle(color: AppTheme.textMuted),
                          ),
                          const SizedBox(height: 12),
                          SizedBox(
                            width: double.infinity,
                            child: OutlinedButton(
                              onPressed:
                                  _busy
                                      ? null
                                      : _requestNotificationPermission,
                              child: const Text('Allow notifications'),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Check now',
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 16,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Compare your apps with the last check and show a message for any new app. This does not check any app\u2019s permissions.',
                            style: const TextStyle(color: AppTheme.textMuted),
                          ),
                          const SizedBox(height: 12),
                          SizedBox(
                            width: double.infinity,
                            child: OutlinedButton.icon(
                              onPressed: _busy ? null : _checkNow,
                              icon: const Icon(Icons.search),
                              label: const Text('Check for new apps now'),
                            ),
                          ),
                          const SizedBox(height: 8),
                          SizedBox(
                            width: double.infinity,
                            child: TextButton(
                              onPressed: _busy ? null : _resetBaseline,
                              child: const Text(
                                'Mark all current apps as already seen',
                              ),
                            ),
                          ),
                          if (_status != null)
                            Padding(
                              padding: const EdgeInsets.only(top: 8),
                              child: Text(
                                'Apps remembered: ${_status!.snapshotCount} · '
                                'Already notified about: ${_status!.notifiedCount}',
                                style: const TextStyle(
                                  color: AppTheme.textFaint,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  const MonitoringLimitationsCard(),
                  const SizedBox(height: 16),
                  const Text(
                    'About & limits',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'PrivacyLens AI — Phase 2',
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          if (widget.deviceLabel != null)
                            Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Text(
                                widget.deviceLabel!,
                                style: const TextStyle(
                                  color: AppTheme.textMuted,
                                ),
                              ),
                            ),
                          const SizedBox(height: 8),
                          const Text(
                            'Your app list is kept only on this phone. It is never sent anywhere.',
                            style: TextStyle(color: AppTheme.textMuted),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            AppConstants.visibilityNotice,
                            style: const TextStyle(
                              color: AppTheme.textMuted,
                              fontSize: 13,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            AppConstants.noMaliciousClaim,
                            style: const TextStyle(
                              color: AppTheme.textMuted,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
    );
  }
}

class _MessageCard extends StatelessWidget {
  const _MessageCard({required this.message, this.isError = false});

  final String message;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color:
            isError
                ? AppTheme.danger.withValues(alpha: 0.15)
                : AppTheme.tealPrimary.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isError ? AppTheme.danger : AppTheme.tealPrimary,
        ),
      ),
      child: Text(message),
    );
  }
}
