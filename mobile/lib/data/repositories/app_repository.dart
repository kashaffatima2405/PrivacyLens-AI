import '../../core/utils/app_filter.dart';
import '../models/installed_app.dart';
import '../models/permission_result.dart';
import '../services/app_scanner_service.dart';

/// Repository boundary between the UI and the native scanner.
/// The screens depend on this class, not directly on MethodChannel,
/// so the channel can be mocked in tests.
class AppRepository {
  AppRepository({AppScannerService? service})
    : _service = service ?? AppScannerService();

  final AppScannerService _service;

  Future<List<InstalledApp>> loadInstalledApps() {
    return _service.getInstalledApps();
  }

  List<InstalledApp> search(List<InstalledApp> apps, String query) {
    return filterApps(apps, query);
  }

  Future<PermissionResult> inspectPermissions(String packageName) {
    return _service.getAppPermissions(packageName);
  }

  Future<Map<String, dynamic>> deviceInfo() {
    return _service.getDeviceInfo();
  }
}
