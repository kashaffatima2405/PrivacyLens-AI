import 'package:flutter_test/flutter_test.dart';
import 'package:privacylens/core/utils/installation_detector.dart';

void main() {
  group('detectNewApps', () {
    const previous = <AppSnapshotEntry>[
      AppSnapshotEntry(packageName: 'com.example.old', versionName: '1.0'),
      AppSnapshotEntry(packageName: 'com.example.updating', versionName: '1.0'),
    ];

    test('a package not in the snapshot is new', () {
      final result = detectNewApps(
        previousSnapshot: previous,
        current: <AppSnapshotEntry>[
          ...previous,
          const AppSnapshotEntry(
            packageName: 'com.example.new',
            versionName: '1.0',
          ),
        ],
        alreadyNotified: <String>{},
      );
      expect(result.newApps.map((e) => e.packageName), <String>[
        'com.example.new',
      ]);
      expect(result.updatedApps, isEmpty);
      expect(result.removedApps, isEmpty);
    });

    test('a version change is an update, never a new install', () {
      final result = detectNewApps(
        previousSnapshot: previous,
        current: const <AppSnapshotEntry>[
          AppSnapshotEntry(packageName: 'com.example.old', versionName: '1.0'),
          AppSnapshotEntry(
            packageName: 'com.example.updating',
            versionName: '2.0',
          ),
        ],
        alreadyNotified: <String>{},
      );
      expect(result.newApps, isEmpty);
      expect(result.updatedApps.map((e) => e.packageName), <String>[
        'com.example.updating',
      ]);
    });

    test('an already-notified package is never reported again (no duplicates)', () {
      final result = detectNewApps(
        previousSnapshot: <AppSnapshotEntry>[],
        current: const <AppSnapshotEntry>[
          AppSnapshotEntry(packageName: 'com.example.new', versionName: '1.0'),
        ],
        alreadyNotified: <String>{'com.example.new'},
      );
      expect(result.newApps, isEmpty);
    });

    test('a removed package is reported as removed, not new', () {
      final result = detectNewApps(
        previousSnapshot: previous,
        current: const <AppSnapshotEntry>[
          AppSnapshotEntry(packageName: 'com.example.old', versionName: '1.0'),
        ],
        alreadyNotified: <String>{},
      );
      expect(result.removedApps.map((e) => e.packageName), <String>[
        'com.example.updating',
      ]);
      expect(result.newApps, isEmpty);
    });

    test('empty snapshot on first run reports everything as new — '
        'so the app must baseline first, never call this directly', () {
      // This documents why enabling monitoring takes a baseline
      // snapshot first. The test pins the behaviour so a future
      // change cannot silently start notifying for all 422 apps.
      final result = detectNewApps(
        previousSnapshot: <AppSnapshotEntry>[],
        current: const <AppSnapshotEntry>[
          AppSnapshotEntry(packageName: 'com.example.a', versionName: '1.0'),
          AppSnapshotEntry(packageName: 'com.example.b', versionName: '1.0'),
        ],
        alreadyNotified: <String>{},
      );
      expect(result.newApps, hasLength(2));
    });

    test('same version, same package is neither new nor updated', () {
      final result = detectNewApps(
        previousSnapshot: previous,
        current: previous,
        alreadyNotified: <String>{},
      );
      expect(result.newApps, isEmpty);
      expect(result.updatedApps, isEmpty);
      expect(result.removedApps, isEmpty);
    });
  });
}
