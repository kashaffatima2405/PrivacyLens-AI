# Test results — Phase 2

## Phase 1 results reported by Muhammad (on his SM-A065F, Android 16, API 36)

- `flutter analyze`: zero errors, zero warnings, one informational lint.
- `flutter test`: all 17 tests passed (the Phase 1 suite — 4 test files).
- APK build and installation successful. Dart VM debugging connection successful.
- 422 installed applications detected dynamically. System applications identified correctly.
- Scan consent workflow working. Real permission inspection working.
- One tested application displayed 67 requested, 56 granted, 11 not granted, and 14 dangerous permissions.

## Phase 2 results actually obtained HERE (this Linux VM, 2026-11-28 ~16:55 PKT)

Flutter 3.47.2 was downloaded here for this verification (Flutter 3.47.2, Dart 3.13.2, DevTools 2.60.0 — same versions as your laptop). No Android SDK exists here, so no APK build and no real-device run were possible here.

### `flutter analyze` — 0 errors, 0 warnings, 1 info issue

```
Analyzing mobile...
   info • Use an initializing formal to assign a parameter to a field.
          Try using an initialing formal ('this._repository') to initialize
          the field • lib/app.dart:13:7 • prefer_initializing_formals
1 issue found. (ran in 13.1s)
```

This is the same single info lint as your Phase 1 report — it is in `PrivacyLensApp`'s constructor (`AppRepository? repository` assigned to the private `_repository` field; an initializing formal cannot be used because the parameter is public and the field is private). It is not an error and it does not block a build. It is left as-is so the code does not change for a lint.

`flutter analyze` exits with code 1 when any info issue exists — that is the tool's behaviour, not a failure of the code.

### `flutter test` — 46 passed, 0 failed (after one real fix, see below)

```
00:06 +46: All tests passed!
```

Per-file counts (9 test files, 46 tests total):

| Test file | Tests | Result |
|---|---|---|
| `models_test.dart` | 7 | passed |
| `app_filter_test.dart` | 5 | passed |
| `app_scanner_service_test.dart` | 6 | passed |
| `widget_test.dart` | 3 | passed |
| `consent_test.dart` | 3 | passed |
| `installation_detector_test.dart` | 6 | passed |
| `monitoring_service_test.dart` | 6 | passed |
| `permission_categorizer_test.dart` | 7 | passed |
| `app_icon_cache_test.dart` | 3 | passed |

### A real failure found and fixed here — disclosed, not hidden

The first full run here was **43 passed, 3 failed**: all 3 tests in `app_icon_cache_test.dart` timed out after 30 seconds each. The cause was in `AppIconCache.load()`: its `.then(...).whenComplete(...)` future chain never completed under `flutter_test`'s mock binary messenger, so `await cache.load(...)` hung. The channel itself was fine (calling `getAppIcon()` directly passed), and the cache logic (dedup, eviction, null-miss) was correct — only the future chaining was at fault.

Fix applied in this ZIP: `load()` was rewritten to plain `async`/`await` with a `try`/`finally` that removes the in-flight entry, and a null icon is now cached as a real miss (`containsKey` check) instead of being re-requested on every scroll. After the fix, the full suite was re-run here: **46 passed, 0 failed** (output above). This is why the icon-cache code in this ZIP looks different from the first Phase 2 draft — the change is in `mobile/lib/data/services/app_icon_cache.dart` only.

### Backend — re-run here, passed

Command (in `backend/`, fresh venv, Python 3.12.3):

```
pip install -r requirements-dev.txt
pip check
python -m pytest tests -v
```

Result: `pip check`: No broken requirements found. **pytest: 4 passed, 1 warning in 0.32s** (the same starlette/anyio DeprecationWarning in the test client library, not in PrivacyLens code).

### Static verification run here

- All Dart imports resolve: **66 OK, 0 bad**; no `../../../` in `lib/`.
- All 12 MethodChannel methods are present in both `AppConstants` (Dart) and `AppScannerPlugin.kt` (Kotlin).
- Kotlin brace balance: all 6 `.kt` files balanced; no TODO/FIXME in Dart or Kotlin.
- Build config: NDK 28.2.13676358 pinned, WorkManager 2.10.0, `INTERNET` + `POST_NOTIFICATIONS` + `QUERY_ALL_PACKAGES` in the manifest, `NewAppReceiver` registered, monitoring off by default, baseline on enable, WorkManager 15-minute interval. **40/40 checks passed** (see the verification script output in the delivery message).

### Note on `flutter pub get`

Running `flutter pub get` here auto-updated `mobile/analysis_options.yaml`, adding an `analyzer: exclude: [build/**, android/**]` block. That change was made by the Flutter tool, not by hand, and is included in this ZIP. It also created `pubspec.lock` (included) and `.dart_tool/` / `build/` (excluded from the ZIP).

## NOT run here — must be run on your laptop / phone

- `flutter run` / APK build — no Android SDK here. Kotlin compilation was NOT run here; the Kotlin was checked by reading and by the static checks above, not by compiling.
- Real-device checks — NOT run here: the frame-skipping measurement (`flutter run --profile` + `adb logcat`), the notification end-to-end test (install a new app, tap Check this app / Not now), the update-is-not-new test, and the force-stop test. Use `docs/PHASE2_TESTING_CHECKLIST.md` and record the actual numbers.
- The WorkManager periodic check (15 minutes) was NOT observed running here — it needs a real device with the app installed.

Do NOT treat Phase 2 as fully tested until you have run the checklist in `docs/PHASE2_TESTING_CHECKLIST.md` on your laptop and phone and recorded the results there.

## Phase 1 correction (v2) — kept in this ZIP

1. **Import fix:** `../../../core/` → `../../core/` and `../../../data/` → `../../data/` in 6 files, 17 imports. All relative imports in `lib/` now resolve (66 OK, 0 bad in Phase 2).
2. **Gradle wrapper:** `gradlew`, `gradlew.bat`, `gradle-wrapper.jar` (Gradle 8.14.0, official repo; jar verified, `GradleWrapperMain` present).
3. **SDK paths:** `flutter.sdk=C:\\flutter`, `sdk.dir=E:\\Sdk`.

## What to paste back if something fails

- The exact command you ran, the full error output, and `flutter doctor -v` for any Flutter/Android failure.
- For a phone failure: the app name, what you tapped, what you saw, and the matching Settings > Apps > Permissions screen for the same app.
- For a notification failure: whether monitoring was on, whether notifications were allowed, and whether the app had been force-stopped.
