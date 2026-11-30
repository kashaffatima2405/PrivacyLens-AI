import '../../core/utils/app_filter.dart';
import '../models/installed_app.dart';
import '../models/notification_channel_state.dart';
import '../models/permission_result.dart';
import '../services/app_events_service.dart';
import '../services/app_icon_cache.dart';
import '../services/app_scanner_service.dart';
import '../services/monitoring_service.dart';
import '../models/monitoring_status.dart';

/// Repository boundary between the UI and the native scanner.
/// The screens depend on this class, not directly on MethodChannel,
/// so the channel can be mocked in tests.
///
/// Part B caching: the installed-app list is cached in memory.
/// [loadInstalledApps] returns the cached list unless
/// [forceRefresh] is true. Refresh clears both the list cache and
/// the icon cache, so a newly installed, updated, or removed app
/// is reflected and no stale icon is shown.
class AppRepository {
  AppRepository({
    AppScannerService? service,
    MonitoringService? monitoringService,
    AppIconCache? iconCache,
    AppEventsService? eventsService,
  }) : _service = service ?? AppScannerService(),
       _monitoring = monitoringService ?? MonitoringService(),
       _iconCache = iconCache ?? AppIconCache(service: service),
       _events = eventsService ?? AppEventsService();

  final AppScannerService _service;
  final MonitoringService _monitoring;
  final AppIconCache _iconCache;
  final AppEventsService _events;

  AppIconCache get iconCache => _iconCache;
  MonitoringService get monitoring => _monitoring;

  /// Install / update / remove events from the native receiver.
  Stream<AppEvent> get appEvents => _events.events;

  List<InstalledApp>? _cachedApps;
  DateTime? _cachedAt;

  /// Cached list, or null when nothing has been loaded yet.
  List<InstalledApp>? get cachedApps => _cachedApps;

  Future<List<InstalledApp>> loadInstalledApps({
    bool forceRefresh = false,
  }) async {
    if (!forceRefresh && _cachedApps != null) {
      return List<InstalledApp>.unmodifiable(_cachedApps!);
    }
    // Icons are NOT loaded here (Part B). Rows load them lazily.
    final apps = await _service.getInstalledApps(includeIcons: false);
    _cachedApps = apps;
    _cachedAt = DateTime.now();
    return List<InstalledApp>.unmodifiable(apps);
  }

  Future<List<InstalledApp>> refreshInstalledApps() async {
    _cachedApps = null;
    _cachedAt = null;
    _iconCache.clear();
    return loadInstalledApps(forceRefresh: true);
  }

  DateTime? get cacheTime => _cachedAt;

  List<InstalledApp> search(List<InstalledApp> apps, String query) {
    return filterApps(apps, query);
  }

  Future<PermissionResult> inspectPermissions(String packageName) {
    return _service.getAppPermissions(packageName);
  }

  Future<Map<String, dynamic>> deviceInfo() {
    return _service.getDeviceInfo();
  }

  Future<String?> loadIcon(String packageName) {
    return _iconCache.load(packageName);
  }

  Future<bool> openAppSettings(String packageName) {
    return _service.openAppSettings(packageName);
  }

  Future<bool> openUrl(String url) {
    return _service.openUrl(url);
  }

  // --- Monitoring (Phase 2) ---

  Future<MonitoringStatus> monitoringStatus() => _monitoring.getStatus();

  Future<NotificationChannelState?> notificationChannelState() =>
      _monitoring.notificationChannelState();

  Future<bool> openNotificationSettings() =>
      _monitoring.openNotificationSettings();

  Future<void> recordScanDecision(String packageName) =>
      _monitoring.recordScanDecision(packageName);

  Future<bool> setMonitoringEnabled(bool enabled) =>
      _monitoring.setMonitoringEnabled(enabled);

  Future<bool> requestNotificationPermission() =>
      _monitoring.requestNotificationPermission();

  Future<List<InstalledApp>> checkNewAppsNow() =>
      _monitoring.checkNewAppsNow();

  Future<void> resetMonitoringBaseline() => _monitoring.resetBaseline();

  Future<void> ensureMonitoringWork() => _monitoring.ensureMonitoringWork();

  Future<String?> pendingScanPackage() => _monitoring.getPendingScanPackage();
}
