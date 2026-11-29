# Performance — Part B

## What the real-device logs showed (Phase 1, SM-A065F, Android 16)

- `Skipped 145 frames`
- `Skipped 30 frames`
- Repeated `BLASTBufferQueue` errors
- `SurfaceSyncGroup` transaction timeouts

These are symptoms, not a diagnosis by themselves. A skipped frame means the main thread was busy for more than 16 ms while a frame was due. The logs alone do not prove which piece of work caused it — that needs profiling (see "Still needs profiling" below). The most likely cause, by inspection of the Phase 1 code, was the app-list load:

1. `getInstalledApps()` in Kotlin decoded a 96 px PNG icon for **every** installed app (422 on the test phone) and Base64-encoded all of them into **one** MethodChannel message (several MB).
2. Dart then decoded all 422 Base64 strings and built 422 `Image.memory` widgets at once, even though only ~10 rows are visible.
3. The list was re-queried every time the home screen was rebuilt.

That is a large, synchronous burst of work on the main thread (channel deserialisation, image decoding, layout) — exactly the pattern that produces 100+ skipped frames and buffer-queue pressure.

## Optimisations implemented in Phase 2

1. **Lazy icons (the main fix).** `getInstalledApps()` now defaults to `includeIcons: false` — metadata only, no icon decoding in the list call. Each visible row loads its own icon once via `getAppIcon(packageName)` (Kotlin, background thread) through `AppIconCache`. Off-screen rows never request an icon.
2. **Icon cache.** `AppIconCache` (max 200 entries, oldest evicted first) deduplicates in-flight requests for the same package. Refresh clears it, so a changed or removed app never shows a stale icon.
3. **Metadata cache.** `AppRepository` caches the installed-app list in memory. `AppShell` loads it once and shares it across Home / Apps / Settings — switching tabs does not re-query PackageManager. Refresh is explicit (`refreshInstalledApps()`), and clears both caches.
4. **Lazy list rendering.** `AppsScreen` uses `ListView.builder` with `addAutomaticKeepAlives: false` (off-screen rows and their icon requests are released) and `addRepaintBoundaries: true`.
5. **Fewer rebuilds.** Search input only calls `setState` when the query text actually changes. The dashboard and the list do not share a single `setState` — each tab owns its own state.
6. **Background thread preserved.** All PackageManager work (list, permissions, icons, snapshot) already ran on a background thread in Phase 1 and still does. Results are posted to the main thread only.
7. **No log suppression.** Nothing in this change hides, filters, or downgrades logs. `Skipped frames`, `BLASTBufferQueue`, and `SurfaceSyncGroup` messages are still emitted by the platform if they happen, so a regression will still be visible in `adb logcat`.

## What was NOT done (deliberately)

- No `RepaintBoundary` wrapping of every row beyond the builder default, no `cacheExtent` tuning, and no icon downscaling below 96 px — those are profiling-driven tweaks, not guesses.
- No `flutter run --profile` or Android Studio Profiler run was done here (no Flutter / Android SDK on this machine).
- The version lookup (`getPackageInfo` per app) was kept, on the background thread, because removing it would have dropped real version data from the list. If profiling shows it is a bottleneck, the next step is to read the version lazily too — not to remove it silently.

## Still needs real-device profiling

These cannot be answered from the logs alone and must be measured on the SM-A065F:

1. **Frame timing after the fix:** run `flutter run --profile`, scroll the Apps list fast, and record `adb logcat` — count `Skipped` frames and compare with the Phase 1 numbers (145 / 30).
2. **List load time:** time from tapping Refresh to the list appearing, with 422 apps.
3. **Memory:** check in Android Studio Profiler whether the 200-icon cache grows memory noticeably on a 12 GB phone with 1.3 GB free at scan time (the C: drive state is separate; RAM is the constraint here).
4. **BLASTBufferQueue / SurfaceSyncGroup:** if those errors persist after the icon fix, they point at a Surface / compositor issue (e.g. a heavy first frame while the Flutter engine warms up), not at the list — record the exact error text and the frame count at that moment.
5. **WorkManager check cost:** the 15-minute snapshot comparison reads the app list without icons; confirm in logcat that it does not wake the UI or cause a frame skip while the app is in the foreground.

If the profile run still shows >50 skipped frames on first load, the next step is to page the list (load metadata in chunks) — that is not implemented yet, because it changes the list contract and needs a measured reason first.
