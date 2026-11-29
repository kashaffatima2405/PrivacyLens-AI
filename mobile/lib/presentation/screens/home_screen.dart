import 'package:flutter/material.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/models/installed_app.dart';
import '../../../data/repositories/app_repository.dart';
import '../widgets/app_list_tile.dart';
import '../widgets/consent_dialog.dart';
import '../widgets/state_widgets.dart';
import 'permission_detail_screen.dart';

enum _HomeState { loading, loaded, error, unsupported }

/// Phase 1 home screen: real installed apps, search, and consent.
/// No scan happens from this screen — tapping an app only asks
/// for consent. Tapping Cancel does nothing.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, AppRepository? repository})
    : _repository = repository;

  final AppRepository? _repository;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late final AppRepository _repository;
  final TextEditingController _searchController = TextEditingController();

  List<InstalledApp> _allApps = <InstalledApp>[];
  String _query = '';
  String? _errorMessage;
  String? _deviceLabel;
  _HomeState _state = _HomeState.loading;

  @override
  void initState() {
    super.initState();
    _repository = widget._repository ?? AppRepository();
    _searchController.addListener(() {
      setState(() => _query = _searchController.text);
    });
    _load();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _state = _HomeState.loading;
      _errorMessage = null;
    });
    try {
      // Unsupported-device check first, using real device info.
      final device = await _repository.deviceInfo();
      final sdkInt = device['sdkInt'] as int? ?? 0;
      final model = device['model'] as String? ?? '';
      final manufacturer = device['manufacturer'] as String? ?? '';
      _deviceLabel =
          model.isNotEmpty ? '$manufacturer $model · Android SDK $sdkInt' : null;
      if (sdkInt != 0 && sdkInt < AppConstants.minSupportedSdk) {
        setState(() => _state = _HomeState.unsupported);
        return;
      }
      final apps = await _repository.loadInstalledApps();
      if (!mounted) return;
      setState(() {
        _allApps = apps;
        _state = _HomeState.loaded;
      });
    } on AppScannerException catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.message;
        _state = _HomeState.error;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Could not load installed apps: $e';
        _state = _HomeState.error;
      });
    }
  }

  List<InstalledApp> get _visibleApps =>
      _repository.search(_allApps, _query);

  Future<void> _onAppTapped(InstalledApp app) async {
    // Consent gate: no permission inspection until Scan Now.
    final consented = await showScanConsentDialog(context, app);
    if (!consented || !mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder:
            (_) => PermissionDetailScreen(app: app, repository: _repository),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'PrivacyLens AI',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 20),
            ),
            Text(
              'Phase 1 · Installed apps & permissions',
              style: TextStyle(color: AppTheme.textMuted, fontSize: 12),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Reload installed apps',
            onPressed: _state == _HomeState.loading ? null : _load,
          ),
        ],
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    switch (_state) {
      case _HomeState.loading:
        return const LoadingState(message: 'Loading installed apps…');
      case _HomeState.error:
        return ErrorState(
          message: _errorMessage ?? 'Unknown error.',
          onRetry: _load,
        );
      case _HomeState.unsupported:
        return EmptyState(
          title: 'Device not supported',
          message:
              'PrivacyLens Phase 1 needs Android ${AppConstants.minSupportedSdk} '
              '(Android 8.0) or later. This device reported a lower SDK level.',
        );
      case _HomeState.loaded:
        return _buildLoaded();
    }
  }

  Widget _buildLoaded() {
    final visible = _visibleApps;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
          child: TextField(
            controller: _searchController,
            decoration: const InputDecoration(
              hintText: 'Search by app name or package name',
              prefixIcon: Icon(Icons.search),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppTheme.navySurface,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFF1E3A5F)),
            ),
            child: Text(
              AppConstants.visibilityNotice,
              style: const TextStyle(color: AppTheme.textMuted, fontSize: 12),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: Row(
            children: [
              Text(
                '${visible.length} of ${_allApps.length} apps',
                style: const TextStyle(
                  color: AppTheme.textMuted,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const Spacer(),
              if (_deviceLabel != null)
                Flexible(
                  child: Text(
                    _deviceLabel!,
                    style: const TextStyle(
                      color: AppTheme.textMuted,
                      fontSize: 11,
                    ),
                    textAlign: TextAlign.right,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
          ),
        ),
        Expanded(
          child:
              _allApps.isEmpty
                  ? const EmptyState(
                    title: 'No apps visible',
                    message:
                        'Android did not return any visible installed apps. '
                        'This can happen under package-visibility rules when '
                        'QUERY_ALL_PACKAGES is not granted. Tap Refresh to try again.',
                  )
                  : visible.isEmpty
                  ? EmptyState(
                    title: 'No apps match “$_query”',
                    message: 'Try a different app name or package name.',
                  )
                  : ListView.builder(
                    itemCount: visible.length,
                    itemBuilder: (context, index) {
                      final app = visible[index];
                      return AppListTile(
                        app: app,
                        onTap: () => _onAppTapped(app),
                      );
                    },
                  ),
        ),
        const Padding(
          padding: EdgeInsets.fromLTRB(16, 4, 16, 12),
          child: Text(
            'Tap an app to ask for consent first. No app is scanned without it.',
            style: TextStyle(color: AppTheme.textMuted, fontSize: 12),
            textAlign: TextAlign.center,
          ),
        ),
      ],
    );
  }
}
