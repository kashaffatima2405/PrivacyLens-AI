import 'package:flutter/material.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/models/installed_app.dart';
import '../../../data/models/permission_result.dart';
import '../../../data/repositories/app_repository.dart';
import '../widgets/permission_tile.dart';
import '../widgets/state_widgets.dart';

/// Permission inspection result. This screen is only reached after
/// the user tapped "Scan Now" in the consent dialog.
/// It shows real PackageManager data: requested vs granted, with
/// dangerous permissions highlighted. It is NOT a risk report —
/// Gemini and policy comparison are Phase 2, and are not claimed here.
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
  bool _loading = true;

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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.app.appName)),
      body:
          _loading
              ? const LoadingState(message: 'Reading permissions…')
              : _errorMessage != null
              ? ErrorState(message: _errorMessage!, onRetry: _load)
              : _buildResult(),
    );
  }

  Widget _buildResult() {
    final result = _result!;
    if (result.permissions.isEmpty) {
      return EmptyState(
        title: 'No permissions requested',
        message:
            '${result.appName} does not request any Android permissions '
            'that PackageManager reports. That is a valid result — it does '
            'not mean the app collects no data by other means.',
      );
    }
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
                        '${result.grantedCount} granted',
                        AppTheme.success,
                      ),
                      _summaryChip(
                        '${result.deniedCount} not granted',
                        AppTheme.textMuted,
                      ),
                      _summaryChip(
                        '${result.dangerousGrantedCount} dangerous granted',
                        result.dangerousGrantedCount > 0
                            ? AppTheme.danger
                            : AppTheme.success,
                      ),
                      _summaryChip(
                        '${result.totalCount} requested',
                        AppTheme.tealBright,
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Granted dangerous permissions are the ones that can '
                    'access private data at runtime. This screen shows '
                    'what Android reports — it does not judge whether '
                    'each permission is justified. That comparison is Phase 2.',
                    style: TextStyle(color: AppTheme.textMuted, fontSize: 12),
                  ),
                ],
              ),
            ),
          ),
        ),
        ...result.sortedForDisplay.map(
          (permission) => PermissionTile(permission: permission),
        ),
        const SizedBox(height: 16),
      ],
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
