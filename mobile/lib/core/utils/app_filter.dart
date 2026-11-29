import '../../data/models/installed_app.dart';

/// Pure, testable search logic. No platform channel, no UI.
/// Matches on app name or package name, case-insensitive.
/// An empty query returns the full list unchanged.
List<InstalledApp> filterApps(List<InstalledApp> apps, String query) {
  final trimmed = query.trim().toLowerCase();
  if (trimmed.isEmpty) {
    return List<InstalledApp>.unmodifiable(apps);
  }
  return apps
      .where(
        (app) =>
            app.appName.toLowerCase().contains(trimmed) ||
            app.packageName.toLowerCase().contains(trimmed),
      )
      .toList();
}
