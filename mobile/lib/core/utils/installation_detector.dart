/// Pure, testable new-install detection.
/// This is the same rule the Kotlin snapshot code uses, so the Dart
/// tests and the native code agree:
/// - A package in [current] but not in [previousSnapshot] is NEW,
///   unless it was already notified about.
/// - A package in both, with a different version, is an UPDATE —
///   never a new install, and never notified.
/// - A package in [previousSnapshot] but not in [current] was removed.
/// - The snapshot is updated to [current] after every check; the
///   caller is responsible for persisting it.
class AppSnapshotEntry {
  const AppSnapshotEntry({required this.packageName, this.versionName});

  final String packageName;
  final String? versionName;

  @override
  bool operator ==(Object other) =>
      other is AppSnapshotEntry &&
      other.packageName == packageName &&
      other.versionName == versionName;

  @override
  int get hashCode => Object.hash(packageName, versionName);
}

class DetectionResult {
  const DetectionResult({
    required this.newApps,
    required this.updatedApps,
    required this.removedApps,
  });

  /// Truly new installs that have not been notified about yet.
  final List<AppSnapshotEntry> newApps;

  /// Same package, different version — an update, not a new install.
  final List<AppSnapshotEntry> updatedApps;

  /// In the old snapshot, gone from the current list.
  final List<AppSnapshotEntry> removedApps;
}

DetectionResult detectNewApps({
  required List<AppSnapshotEntry> previousSnapshot,
  required List<AppSnapshotEntry> current,
  required Set<String> alreadyNotified,
}) {
  final previousByPackage = <String, AppSnapshotEntry>{
    for (final entry in previousSnapshot) entry.packageName: entry,
  };
  final currentByPackage = <String, AppSnapshotEntry>{
    for (final entry in current) entry.packageName: entry,
  };

  final newApps = <AppSnapshotEntry>[];
  final updatedApps = <AppSnapshotEntry>[];
  for (final entry in current) {
    final previous = previousByPackage[entry.packageName];
    if (previous == null) {
      if (!alreadyNotified.contains(entry.packageName)) {
        newApps.add(entry);
      }
    } else if (previous.versionName != entry.versionName) {
      updatedApps.add(entry);
    }
  }

  final removedApps = previousSnapshot
      .where((entry) => !currentByPackage.containsKey(entry.packageName))
      .toList();

  return DetectionResult(
    newApps: newApps,
    updatedApps: updatedApps,
    removedApps: removedApps,
  );
}
