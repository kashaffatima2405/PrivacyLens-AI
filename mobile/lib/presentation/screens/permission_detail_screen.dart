import 'package:flutter/material.dart';

import '../../core/errors/app_exception.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/permission_categorizer.dart';
import '../../data/models/app_permission.dart';
import '../../data/models/installed_app.dart';
import '../../data/models/permission_result.dart';
import '../../data/repositories/app_repository.dart';
import '../screens/policy_discovery_screen.dart';
import '../widgets/permission_tile.dart';
import '../widgets/state_widgets.dart';

/// Permission inspection result, in plain language.
/// This screen is only reached after the user tapped "Check this app"
/// in the consent dialog. It shows real PackageManager data, grouped
/// into understandable categories. It is NOT a risk report and it
/// never calls an app safe or unsafe — Gemini and policy comparison
/// are not part of this release.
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
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _summaryChip(
                        '${result.totalCount} total permissions',
                        AppTheme.tealBright,
                      ),
                      _summaryChip(
                        '${result.grantedCount} permissions granted',
                        AppTheme.success,
                      ),
                      _summaryChip(
                        '${result.deniedCount} permissions not granted',
                        AppTheme.textMuted,
                      ),
                      _summaryChip(
                        '${result.dangerousGrantedCount} sensitive permissions granted',
                        result.dangerousGrantedCount > 0
                            ? AppTheme.warning
                            : AppTheme.success,
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    '“Sensitive permissions” are the ones that can access '
                    'private things, like your camera, location, or contacts. '
                    'A sensitive permission can be granted or not granted — '
                    'the numbers above can overlap. Asking for one does not '
                    'mean an app is unsafe. Many useful apps need them to work.',
                    style: TextStyle(color: AppTheme.textMuted, fontSize: 13),
                  ),
                ],
              ),
            ),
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
                            '${p.protectionLevel} · ${p.granted ? 'granted' : 'not granted'}',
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

  Widget _summaryChip(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Text(
        label,
        style: TextStyle(color: color, fontWeight: FontWeight.w600),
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
