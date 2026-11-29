import 'package:flutter/material.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/app_theme.dart';
import '../../data/models/installed_app.dart';
import '../../data/models/monitoring_status.dart';
import '../load_state.dart';
import '../widgets/state_widgets.dart';

/// Home dashboard for ordinary users. Plain language, big cards,
/// no technical jargon. Shows real counts from the loaded app list
/// — nothing is invented, and no app is called safe or unsafe here.
class HomeScreen extends StatelessWidget {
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

  int get _userCount => apps.where((a) => !a.isSystemApp).length;
  int get _systemCount => apps.where((a) => a.isSystemApp).length;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('PrivacyLens AI'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Refresh apps',
            onPressed: state == AppLoadState.loading ? null : onRefresh,
          ),
        ],
      ),
      body: _buildBody(context),
    );
  }

  Widget _buildBody(BuildContext context) {
    switch (state) {
      case AppLoadState.loading:
        return const LoadingState(message: 'Checking your apps…');
      case AppLoadState.error:
        return ErrorState(
          message: errorMessage ?? 'Unknown error.',
          onRetry: onRetry,
        );
      case AppLoadState.unsupported:
        return EmptyState(
          title: 'This phone is not supported',
          message:
              'PrivacyLens needs Android ${AppConstants.minSupportedSdk} '
              '(Android 8.0) or later. This phone reported a lower version.',
        );
      case AppLoadState.loaded:
        return _buildDashboard(context);
    }
  }

  Widget _buildDashboard(BuildContext context) {
    final monitoringEnabled = monitoring?.enabled ?? false;
    return RefreshIndicator(
      onRefresh: () async => onRefresh(),
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'Your phone at a glance',
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 4),
          Text(
            'See what your apps can access. You decide what to check.',
            style: const TextStyle(color: AppTheme.textMuted, fontSize: 15),
          ),
          if (deviceLabel != null) ...[
            const SizedBox(height: 8),
            Text(
              deviceLabel!,
              style: const TextStyle(color: AppTheme.textFaint, fontSize: 12),
            ),
          ],
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _StatCard(
                  label: 'All apps',
                  value: '${apps.length}',
                  icon: Icons.apps,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _StatCard(
                  label: 'Your apps',
                  value: '$_userCount',
                  icon: Icons.person_outline,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _StatCard(
                  label: 'System apps',
                  value: '$_systemCount',
                  icon: Icons.phone_android_outlined,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        monitoringEnabled
                            ? Icons.notifications_active_outlined
                            : Icons.notifications_off_outlined,
                        color:
                            monitoringEnabled
                                ? AppTheme.tealBright
                                : AppTheme.textMuted,
                      ),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Text(
                          'New app alerts',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color:
                              monitoringEnabled
                                  ? AppTheme.tealPrimary.withValues(alpha: 0.2)
                                  : AppTheme.navySurfaceLight,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          monitoringEnabled ? 'On' : 'Off',
                          style: TextStyle(
                            color:
                                monitoringEnabled
                                    ? AppTheme.tealBright
                                    : AppTheme.textMuted,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    monitoringEnabled
                        ? 'PrivacyLens will tell you when a new app is installed, so you can check it if you want to.'
                        : 'Turn on alerts in Settings and PrivacyLens will tell you when a new app is installed. Nothing is checked automatically.',
                    style: const TextStyle(color: AppTheme.textMuted),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton(
                      onPressed: onGoToSettings,
                      child: Text(
                        monitoringEnabled
                            ? 'Manage alerts in Settings'
                            : 'Turn on new app alerts',
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'How it works',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 12),
                  _StepRow(
                    number: '1',
                    text: 'Pick an app from your Apps list.',
                  ),
                  _StepRow(
                    number: '2',
                    text:
                        'Choose “Check this app” only if you want to. Nothing happens without your say-so.',
                  ),
                  _StepRow(
                    number: '3',
                    text:
                        'See, in plain words, what the app can access — and open its Android settings to change it yourself.',
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: onViewApps,
              icon: const Icon(Icons.apps),
              label: const Text('View all your apps'),
            ),
          ),
          const SizedBox(height: 16),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppTheme.navySurface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFF1E3A5F)),
            ),
            child: Text(
              AppConstants.noMaliciousClaim,
              style: const TextStyle(color: AppTheme.textMuted, fontSize: 13),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            AppConstants.visibilityNotice,
            style: const TextStyle(color: AppTheme.textFaint, fontSize: 12),
          ),
        ],
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.label,
    required this.value,
    required this.icon,
  });

  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
        child: Column(
          children: [
            Icon(icon, color: AppTheme.tealBright, size: 28),
            const SizedBox(height: 8),
            Text(
              value,
              style: const TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: const TextStyle(color: AppTheme.textMuted, fontSize: 13),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

class _StepRow extends StatelessWidget {
  const _StepRow({required this.number, required this.text});

  final String number;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 28,
            height: 28,
            decoration: const BoxDecoration(
              color: AppTheme.tealPrimary,
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: Text(
              number,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(child: Text(text, style: const TextStyle(fontSize: 15))),
        ],
      ),
    );
  }
}
