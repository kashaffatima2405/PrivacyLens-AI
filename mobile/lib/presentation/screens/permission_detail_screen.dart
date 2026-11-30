import 'package:flutter/material.dart';

import '../../core/errors/app_exception.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/permission_categorizer.dart';
import '../../core/utils/risk_scorer.dart';
import '../../data/models/app_permission.dart';
import '../../data/models/installed_app.dart';
import '../../data/models/permission_result.dart';
import '../../data/repositories/app_repository.dart';
import '../screens/assessment_screen.dart';
import 'xray_screen.dart';
import '../screens/policy_discovery_screen.dart';
import '../screens/risk_dashboard_screen.dart';
import '../widgets/permission_tile.dart';
import '../widgets/state_widgets.dart';
import '../widgets/visual_widgets.dart';

/// Permission inspection result, rewritten for ordinary users
/// (Phase 4 report redesign).
///
/// This screen is only reached after the user tapped "Check this app"
/// in the consent dialog. It shows real PackageManager data:
/// - Total requested, currently granted, and not granted.
/// - Permissions that need the user's runtime approval (dangerous).
/// - Normal permissions, granted automatically by Android.
/// - System-managed permissions (signature), where verifiable.
/// - Sensitive permissions currently granted.
///
/// It never claims the user personally granted a permission:
/// Android reports only that a permission is currently granted.
/// PrivacyLens cannot verify who turned it on, or when — that is
/// stated on the screen.
///
/// Permissions are grouped by human-readable category by default;
/// exact Android permission names are inside Advanced details.
/// The privacy report (score + dashboard) and the full AI
/// assessment are one tap away.
class PermissionDetailScreen extends StatefulWidget {
  const PermissionDetailScreen({
    super.key,
    required this.app,
    required this.repository,
  });

  final InstalledApp app;
  final AppRepository repository;

  @override
  State<PermissionDetailScreen> createState() => _PermissionDetailScreenState();
}

class _PermissionDetailScreenState extends State<PermissionDetailScreen> {
  PermissionResult? _result;
  String? _errorMessage;
  String? _settingsError;
  bool _loading = true;
  bool _openingSettings = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _errorMessage = null;
    });
    try {
      final result = await widget.repository.inspectPermissions(
        widget.app.packageName,
      );
      if (!mounted) return;
      setState(() {
        _result = result;
        _loading = false;
      });
    } on AppScannerException catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.message;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Could not read permissions: $e';
        _loading = false;
      });
    }
  }

  Future<void> _openAppSettings() async {
    setState(() {
      _openingSettings = true;
      _settingsError = null;
    });
    try {
      final opened = await widget.repository.openAppSettings(
        widget.app.packageName,
      );
      if (!mounted) return;
      if (!opened) {
        setState(
          () =>
              _settingsError =
                  'Could not open Android settings for this app. '
                  'Open Settings > Apps > ${widget.app.appName} > Permissions yourself.',
        );
      }
    } on AppScannerException catch (e) {
      if (!mounted) return;
      setState(() => _settingsError = e.message);
    } finally {
      if (mounted) setState(() => _openingSettings = false);
    }
  }

  void _openReport() {
    final result = _result;
    if (result == null) return;
    // Local score, permissions only (no policy yet — the full
    // assessment compares with the policy). Missing evidence is
    // shown as unknown, never as safe.
    final score = scorePermissions(result.permissions);
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder:
            (_) => RiskDashboardScreen(
              app: widget.app,
              permissions: result,
              score: score,
              repository: widget.repository,
            ),
      ),
    );
  }

  void _openAssessment() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder:
            (_) => AssessmentScreen(
              app: widget.app,
              repository: widget.repository,
            ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.app.appName)),
      body:
          _loading
              ? const LoadingState(message: 'Reading what this app can do…')
              : _errorMessage != null
              ? ErrorState(message: _errorMessage!, onRetry: _load)
              : _buildResult(),
    );
  }

  Widget _buildResult() {
    final result = _result!;
    if (result.permissions.isEmpty) {
      return Column(
        children: [
          Expanded(
            child: EmptyState(
              title: 'This app asks for no permissions',
              message:
                  '${result.appName} does not ask Android for any '
                  'permissions that PrivacyLens can see. That is a real '
                  'result — it does not mean the app collects no data by '
                  'other means.',
            ),
          ),
          _settingsButton(),
          _discoveryButton(),
        ],
      );
    }

    final grouped = groupPermissions(result.permissions);
    return ListView(
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    result.appName,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(
                    result.packageName,
                    style: const TextStyle(
                      color: AppTheme.textMuted,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 12),
                  // Visual summary: four numbers, no paragraph.
                  Row(
                    children: [
                      Expanded(
                        child: StatCard(
                          label: 'Total asked for',
                          value: '${result.totalCount}',
                          icon: Icons.list_alt_outlined,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: StatCard(
                          label: 'Currently allowed',
                          value: '${result.grantedCount}',
                          icon: Icons.check_circle_outline,
                          color: AppTheme.tealBright,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: StatCard(
                          label: 'Not allowed',
                          value: '${result.deniedCount}',
                          icon: Icons.block_outlined,
                          color: AppTheme.textMuted,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: StatCard(
                          label: 'Sensitive allowed',
                          value: '${result.dangerousGrantedCount}',
                          icon: Icons.warning_amber_outlined,
                          color:
                              result.dangerousGrantedCount > 0
                                  ? AppTheme.warning
                                  : AppTheme.success,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      Chip(
                        label: Text(
                          '${result.runtimeCount} need your approval',
                        ),
                      ),
                      Chip(
                        label: Text(
                          '${result.normalGrantedCount} auto-allowed by Android',
                        ),
                      ),
                      Chip(
                        label: Text(
                          '${result.systemManagedGrantedCount} managed by Android',
                        ),
                      ),
                      if (result.foregroundServiceCount > 0)
                        Chip(
                          label: Text(
                            '${result.foregroundServiceGrantedCount} foreground-service',
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  ExpansionTile(
                    title: const Text(
                      'What do these numbers mean?',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              '“Currently allowed” means Android says this permission is on right now. PrivacyLens cannot tell whether you, the app, or Android turned it on, or when — so it never says you personally allowed it.',
                              style: TextStyle(
                                color: AppTheme.textMuted,
                                fontSize: 13,
                              ),
                            ),
                            if (result.foregroundServiceCount > 0) ...[
                              const SizedBox(height: 8),
                              const Text(
                                '“Foreground-service capabilities” let the app keep running in the background for a task. They do not by themselves give it microphone, camera, or location access — a microphone or location permission is only real access when it appears as a separate runtime permission above.',
                                style: TextStyle(
                                  color: AppTheme.textMuted,
                                  fontSize: 13,
                                ),
                              ),
                            ],
                            const SizedBox(height: 8),
                            const Text(
                              '“Sensitive permissions” are the ones that can access private things, like your camera, location, or contacts. A sensitive permission can be allowed or not allowed. Asking for one does not mean an app is unsafe — many useful apps need them to work.',
                              style: TextStyle(
                                color: AppTheme.textMuted,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ElevatedButton.icon(
                onPressed: _openReport,
                icon: const Icon(Icons.shield_outlined),
                label: const Text('View privacy report'),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder:
                          (_) => XRayScreen(
                            app: widget.app,
                            permissions: result.sortedForDisplay,
                            repository: widget.repository,
                          ),
                    ),
                  );
                },
                icon: const Icon(Icons.phone_android_outlined),
                label: const Text('Privacy X-Ray'),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: _openAssessment,
                icon: const Icon(Icons.psychology_outlined),
                label: const Text('Run full AI assessment'),
              ),
              const Text(
                'The full assessment checks the privacy policy and uses '
                'Gemini AI. It asks your permission first.',
                style: TextStyle(color: AppTheme.textMuted, fontSize: 12),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
        ...grouped.entries.map(
          (entry) => _CategorySection(
            category: entry.key,
            permissions: entry.value,
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
          child: Card(
            child: ExpansionTile(
              title: const Text(
                'Advanced details',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              subtitle: const Text(
                'Exact Android permission names, for reference.',
                style: TextStyle(color: AppTheme.textMuted, fontSize: 12),
              ),
              children:
                  result.sortedForDisplay
                      .map(
                        (p) => ListTile(
                          dense: true,
                          title: Text(
                            p.name,
                            style: const TextStyle(
                              fontSize: 12,
                              fontFamily: 'monospace',
                            ),
                          ),
                          subtitle: Text(
                            '${p.protectionLevel} · ${p.granted ? 'currently allowed' : 'not allowed'}',
                            style: const TextStyle(
                              color: AppTheme.textMuted,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      )
                      .toList(),
            ),
          ),
        ),
        const Padding(
          padding: EdgeInsets.fromLTRB(16, 8, 16, 4),
          child: Text(
            'PrivacyLens does not change permissions itself. Use the '
            'button below to open this app\u2019s Android settings and '
            'review or change them yourself.',
            style: TextStyle(color: AppTheme.textMuted, fontSize: 13),
            textAlign: TextAlign.center,
          ),
        ),
        _settingsButton(),
        _discoveryButton(),
        const SizedBox(height: 16),
      ],
    );
  }

  Widget _discoveryButton() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          OutlinedButton.icon(
            onPressed:
                _result == null
                    ? null
                    : () {
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder:
                              (_) => PolicyDiscoveryScreen(
                                app: widget.app,
                                permissions: _result!,
                              ),
                        ),
                      );
                    },
            icon: const Icon(Icons.policy_outlined),
            label: const Text('Find Privacy Policy and Terms'),
          ),
          const Text(
            'Looks up this app\'s official Privacy Policy, Terms and '
            'Data Safety on the Play Store. It asks your permission first '
            'and only sends this app\'s name and package name.',
            style: TextStyle(color: AppTheme.textMuted, fontSize: 12),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _settingsButton() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ElevatedButton.icon(
            onPressed: _openingSettings ? null : _openAppSettings,
            icon:
                _openingSettings
                    ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                    : const Icon(Icons.settings_outlined),
            label: const Text('Open this app in Android settings'),
          ),
          if (_settingsError != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                _settingsError!,
                style: const TextStyle(color: AppTheme.danger, fontSize: 13),
                textAlign: TextAlign.center,
              ),
            ),
        ],
      ),
    );
  }
}

class _CategorySection extends StatelessWidget {
  const _CategorySection({required this.category, required this.permissions});

  final PermissionCategory category;
  final List<AppPermission> permissions;

  @override
  Widget build(BuildContext context) {
    final granted = permissions.where((p) => p.granted).length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: Row(
            children: [
              Icon(category.icon, color: AppTheme.tealBright),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  category.title,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Text(
                '$granted of ${permissions.length} allowed',
                style: const TextStyle(
                  color: AppTheme.textMuted,
                  fontSize: 13,
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
          child: Text(
            category.explanation,
            style: const TextStyle(color: AppTheme.textMuted, fontSize: 13),
          ),
        ),
        ...permissions.map(
          (permission) => PermissionTile(permission: permission),
        ),
      ],
    );
  }
}
