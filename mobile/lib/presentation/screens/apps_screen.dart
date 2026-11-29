import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../data/models/installed_app.dart';
import '../../data/repositories/app_repository.dart';
import '../load_state.dart';
import '../widgets/app_list_tile.dart';
import '../widgets/state_widgets.dart';

enum AppFilter { user, system, all }

extension AppFilterLabel on AppFilter {
  String get label {
    switch (this) {
      case AppFilter.user:
        return 'Your apps';
      case AppFilter.system:
        return 'System apps';
      case AppFilter.all:
        return 'All apps';
    }
  }
}

/// Apps tab. Your apps are shown by default; system apps are one
/// tap away. The list is lazy (ListView.builder) and icons load
/// lazily per visible row (Part B), so 422+ apps do not freeze the UI.
class AppsScreen extends StatefulWidget {
  const AppsScreen({
    super.key,
    required this.apps,
    required this.state,
    required this.errorMessage,
    required this.repository,
    required this.onRetry,
    required this.onRefresh,
    required this.onAppTapped,
  });

  final List<InstalledApp> apps;
  final AppLoadState state;
  final String? errorMessage;
  final AppRepository repository;
  final VoidCallback onRetry;
  final VoidCallback onRefresh;
  final Future<void> Function(InstalledApp app) onAppTapped;

  @override
  State<AppsScreen> createState() => _AppsScreenState();
}

class _AppsScreenState extends State<AppsScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';
  AppFilter _filter = AppFilter.user;

  @override
  void initState() {
    super.initState();
    _searchController.addListener(() {
      // Only rebuild when the query actually changes, and only this
      // tab — the other tabs are not rebuilt.
      final next = _searchController.text;
      if (next != _query) setState(() => _query = next);
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<InstalledApp> get _visibleApps {
    Iterable<InstalledApp> filtered = widget.apps;
    switch (_filter) {
      case AppFilter.user:
        filtered = filtered.where((a) => !a.isSystemApp);
        break;
      case AppFilter.system:
        filtered = filtered.where((a) => a.isSystemApp);
        break;
      case AppFilter.all:
        break;
    }
    return widget.repository.search(filtered.toList(), _query);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Apps'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Refresh apps',
            onPressed: widget.state == AppLoadState.loading
                ? null
                : widget.onRefresh,
          ),
        ],
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    switch (widget.state) {
      case AppLoadState.loading:
        return const LoadingState(message: 'Loading your apps…');
      case AppLoadState.error:
        return ErrorState(
          message: widget.errorMessage ?? 'Unknown error.',
          onRetry: widget.onRetry,
        );
      case AppLoadState.unsupported:
        return const EmptyState(
          title: 'This phone is not supported',
          message:
              'PrivacyLens needs Android 8.0 or later. This phone reported '
              'a lower version.',
        );
      case AppLoadState.loaded:
        return _buildLoaded();
    }
  }

  Widget _buildLoaded() {
    final visible = _visibleApps;
    final userCount = widget.apps.where((a) => !a.isSystemApp).length;
    final systemCount = widget.apps.where((a) => a.isSystemApp).length;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
          child: TextField(
            controller: _searchController,
            decoration: const InputDecoration(
              hintText: 'Search apps by name',
              prefixIcon: Icon(Icons.search),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: SegmentedButton<AppFilter>(
            segments: <ButtonSegment<AppFilter>>[
              ButtonSegment<AppFilter>(
                value: AppFilter.user,
                label: Text('Your apps ($userCount)'),
              ),
              ButtonSegment<AppFilter>(
                value: AppFilter.system,
                label: Text('System ($systemCount)'),
              ),
              ButtonSegment<AppFilter>(
                value: AppFilter.all,
                label: Text('All (${widget.apps.length})'),
              ),
            ],
            selected: <AppFilter>{_filter},
            onSelectionChanged: (Set<AppFilter> selected) {
              setState(() => _filter = selected.first);
            },
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Text(
              '${visible.length} apps shown',
              style: const TextStyle(
                color: AppTheme.textMuted,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
        Expanded(
          child:
              widget.apps.isEmpty
                  ? const EmptyState(
                    title: 'No apps visible',
                    message:
                        'Android did not return any visible installed apps. '
                        'This can happen under package-visibility rules. '
                        'Tap Refresh to try again.',
                  )
                  : visible.isEmpty
                  ? EmptyState(
                    title:
                        _query.isEmpty
                            ? 'No ${_filter.label.toLowerCase()} to show'
                            : 'No apps match “$_query”',
                    message:
                        _query.isEmpty
                            ? 'Try another filter.'
                            : 'Try a different name.',
                  )
                  : ListView.builder(
                    // Lazy rendering: only visible rows are built.
                    // addAutomaticKeepAlives is false so off-screen
                    // rows (and their icon requests) are released.
                    addAutomaticKeepAlives: false,
                    addRepaintBoundaries: true,
                    itemCount: visible.length,
                    itemBuilder: (context, index) {
                      final app = visible[index];
                      return AppListTile(
                        key: ValueKey<String>(app.packageName),
                        app: app,
                        repository: widget.repository,
                        onTap: () => widget.onAppTapped(app),
                      );
                    },
                  ),
        ),
        const Padding(
          padding: EdgeInsets.fromLTRB(16, 4, 16, 12),
          child: Text(
            'Tap an app to check it. You will be asked first — nothing is checked without your permission.',
            style: TextStyle(color: AppTheme.textMuted, fontSize: 12),
            textAlign: TextAlign.center,
          ),
        ),
      ],
    );
  }
}
