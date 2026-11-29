# PrivacyLens AI — Phase 2

> **Phase 2, 2026-11-28.** Phase 1 was verified by Muhammad on his Samsung SM-A065F (Android 16, API 36): `flutter analyze` zero errors / zero warnings / one info lint, `flutter test` 17 tests passed, APK built and installed, 422 apps detected, consent and permission inspection working. This ZIP keeps all of that working and adds the Phase 2 work below. No Gemini, no live screen capture.
>
> **Your local corrections are preserved:** Java 21 (not Java 25) to run Gradle, NDK 28.2.13676358 pinned in `app/build.gradle.kts`, Android SDK `E:\Sdk`, Flutter `C:\flutter`, and `android.permission.INTERNET` in `AndroidManifest.xml` for Dart VM debugging.

## What Phase 2 adds

**Part A — UI for ordinary users**
- Bottom navigation: Home (dashboard) / Apps / Settings.
- Home shows real counts: all apps, your apps, system apps — plus new-app alert status.
- Apps tab shows **your apps by default**, with filters for System apps and All apps, search, refresh, loading and empty states.
- Permission screen uses plain words: Total permissions, Permissions granted, Permissions not granted, Sensitive permissions. Permissions are grouped (Camera, Microphone, Location, Contacts, Photos & files, Notifications, Phone, Messages, Calendar, Body sensors, Internet, Other) based strictly on the real permission name, with a plain explanation of what each one allows and whether it is allowed.
- Raw Android permission names live in an expandable **Advanced details** section.
- The screen explains that sensitive permissions can be granted or not granted (the numbers overlap) and that asking for a sensitive permission does **not** mean an app is unsafe or malicious.
- **Open this app in Android settings** button opens the app's system settings so you can review or revoke permissions yourself. PrivacyLens never changes another app's permissions.

**Part B — Performance (the skipped frames)**
- The list no longer loads 422 icons in one call. Icons load lazily, one visible row at a time, and are cached (max 200, oldest evicted first). Refresh clears the cache.
- App metadata is cached in memory; tabs do not re-query PackageManager when you switch between them. Refresh is explicit.
- List uses lazy `ListView.builder` with no keep-alive for off-screen rows.
- All PackageManager work stays on a background thread in Kotlin. **No logs are suppressed** — if frames are still skipped, the logs will still show it. See `docs/PERFORMANCE.md` for what was done and what still needs real-device profiling (Android Studio Profiler / `flutter run --profile`).

**Part C — Proactive new-app monitoring (off by default)**
- Disabled by default. Turning it on shows an onboarding screen first, explaining what it detects and that everything stays on your phone.
- Detection uses three layers: (1) Android install broadcasts (`PACKAGE_ADDED` / `REPLACED` / `REMOVED`), (2) a persistent local snapshot compared on every app resume / manual check, (3) WorkManager periodic check every 15 minutes (Android's minimum).
- When a new app is found, a real notification shows its name with **Check this app** and **Not now**. Check this app opens PrivacyLens and shows the normal consent dialog for that app. Not now dismisses it and scans nothing.
- Updates are not reported as new installs. A package already notified about is never notified again. Enabling monitoring takes a baseline snapshot first, so the 422 apps already on your phone are never reported as new.
- Settings can turn monitoring off (stops the periodic work and cancels notifications), allow notifications (Android 13+ permission), check for new apps now, and mark all current apps as already seen.
- No permission inspection and no data transmission happen before you approve a scan. App metadata stays on the device.

**Not in Phase 2:** Gemini integration, policy / Terms discovery, risk reports, live screen capture / OCR. Do not expect those buttons or screens — they do not exist yet.

## Project structure

```
privacylens/
  mobile/                  # Flutter app (Flutter 3.47.2, Dart 3.13.2)
    lib/
      main.dart
      app.dart
      core/
        constants/app_constants.dart   # MethodChannel contract
        errors/app_exception.dart
        theme/app_theme.dart           # dark navy / teal, accessible
        utils/
          app_filter.dart              # pure search logic
          permission_categorizer.dart  # permission -> plain group
          permission_explainer.dart    # plain explanation per permission
          installation_detector.dart   # pure new-install detection
      data/
        models/                        # InstalledApp, AppPermission, PermissionResult, MonitoringStatus
        services/
          app_scanner_service.dart     # MethodChannel wrapper
          app_icon_cache.dart          # lazy icon cache (Part B)
          monitoring_service.dart      # monitoring channel wrapper
        repositories/app_repository.dart  # list cache + monitoring
      presentation/
        app_shell.dart                 # Home / Apps / Settings, loads apps once
        load_state.dart
        screens/
          home_screen.dart             # dashboard
          apps_screen.dart             # Your / System / All filters
          settings_screen.dart         # monitoring, notifications, limits
          permission_detail_screen.dart # categories, Advanced details, Open settings
        widgets/                       # app tile (lazy icon), consent, permission tile, onboarding
    android/
      app/src/main/AndroidManifest.xml # INTERNET + POST_NOTIFICATIONS + NewAppReceiver
      app/src/main/kotlin/com/privacylens/app/
        MainActivity.kt                # stores notification Scan Now package
        AppScannerPlugin.kt            # PackageManager bridge + monitoring methods
        MonitoringManager.kt           # local snapshot, WorkManager scheduling
        NotificationHelper.kt          # new-app notification + actions
        NewAppReceiver.kt              # install broadcasts + Not now action
        NewAppCheckWorker.kt           # WorkManager periodic check
      settings.gradle.kts / app/build.gradle.kts  # AGP 8.13.2, Kotlin 2.2.20, NDK 28.2.13676358, WorkManager 2.10.0
    test/                  # 9 test files (see docs/TEST_RESULTS.md)
    pubspec.yaml           # NO third-party Dart dependencies
  backend/                 # FastAPI, Python 3.12 — unchanged in Phase 2
    app/main.py            # GET / and GET /health only
    tests/test_health.py
  docs/
    ARCHITECTURE.md
    LIMITATIONS.md
    PERFORMANCE.md         # Part B: what was optimised, what needs profiling
    MONITORING.md          # Part C: how detection works and its limits
    PHASE2_TESTING_CHECKLIST.md
    TEST_RESULTS.md        # actual results run here + what was NOT run here
```

## Environment this was built for

- Windows 11, Flutter 3.47.2, Dart 3.13.2, Android Studio, Android SDK `E:\Sdk`, Build Tools 36.0.0, Java 21, Python 3.12.10, Git 2.56.0, NDK 28.2.13676358
- Test device: Samsung SM-A065F, Android 16, API 36, ARM64, wireless ADB connected
- Package: `com.privacylens.app`, channel: `com.privacylens/app_scanner`

## Install — Windows PowerShell, one command at a time

### 0. Java 21 (preserved fix — do this first)

Gradle must run with **Java 21, not Java 25**. In each PowerShell window before `flutter run`:

```powershell
$env:JAVA_HOME="C:\Program Files\Java\jdk-21"
java -version
```

Adjust the path to your Java 21 install if it is different. `java -version` must show 21. If it shows 25, `flutter run` will fail the way it did in Phase 1.

### 1. Backend (unchanged)

```powershell
cd D:\PrivacyLens\privacylens\backend
py -3.12 -m venv .venv
.\.venv\Scripts\Activate.ps1
python -m pip install --upgrade pip
pip install -r requirements-dev.txt
python -m pytest tests -v
```

Expected: **4 passed**. Then, if you want the server running:

```powershell
uvicorn app.main:app --host 127.0.0.1 --port 8000
```

### 2. Flutter app

Unzip to a short path with no spaces if possible, e.g. `D:\PrivacyLens\privacylens`.

Create `mobile\android\local.properties` from the example and check your paths:

```powershell
cd D:\PrivacyLens\privacylens\mobile
Copy-Item android\local.properties.example android\local.properties
notepad android\local.properties
```

It must point at your real Flutter SDK and at `E:\Sdk`:

```
flutter.sdk=C:\\flutter
sdk.dir=E:\\Sdk
```

Then, one command at a time:

```powershell
flutter --version
flutter doctor
flutter pub get
flutter analyze
flutter test
adb devices
```

`adb devices` must list your Samsung SM-A065F. If wireless ADB drops, reconnect it first.

Run on the phone (debug build, first run):

```powershell
flutter run
```

If `flutter run` offers a device choice, pick the Samsung phone, not an emulator.

Release APK (only after the debug run works):

```powershell
flutter build apk --debug
```

The APK is at `mobile\build\app\outputs\flutter-apk\app-debug.apk`.

**First run after updating from Phase 1:** uninstall the Phase 1 app from the phone first, or `flutter run` may keep the old build. Then install fresh.

## What to verify first on the phone

Full checklist: `docs/PHASE2_TESTING_CHECKLIST.md`. The must-pass checks are:

1. Home shows real counts (422 total on your phone, split into your apps / system apps) and the three tabs work.
2. Apps tab defaults to your apps; System and All filters change the list; search works.
3. Tapping an app shows the plain-language consent dialog. **Not now** goes back and scans nothing.
4. **Check this app** opens the permission screen with groups, plain labels, and Advanced details. Compare one app with Android Settings > Apps > that app > Permissions — granted / not-granted must match.
5. **Open this app in Android settings** opens the system settings for that app. Changing a permission there, then re-checking in PrivacyLens, must show the new state.
6. Monitoring stays **off** by default. Turning it on in Settings shows the onboarding first, then no notification for the apps already installed.
7. Install a new app (any small app from the Play Store), wait for the notification, tap **Check this app** — it must open the consent dialog for that new app. Tap **Not now** on another new app — it must dismiss without scanning.
8. Backend `/health` still returns `ok`.

If any of those fails, stop and paste the exact error — do not approve the next phase yet.

## Android platform restrictions — read this

Android 11+ limits which installed apps an app can see. This build declares `QUERY_ALL_PACKAGES` for the sideload demo, plus a `<queries>` launcher-intent fallback. Google Play requires a Permissions Declaration Form for `QUERY_ALL_PACKAGES` and review takes days — Play Store is **not** the deployment path. New-app alerts are limited too: if PrivacyLens is force-stopped, Android delivers no install events and runs no periodic check until you open the app again, and the periodic check runs about every 15 minutes at most. Full details: `docs/LIMITATIONS.md` and `docs/MONITORING.md`. The app shows these limits in Settings.

## Privacy — Phase 2

- No scan without explicit consent, per app. Monitoring alerts never scan by themselves.
- Only permission names and their granted state are read, on-device, via PackageManager.
- The installed-app snapshot for monitoring is kept in SharedPreferences on the phone only. No files, photos, messages, contacts or location are read. No data leaves the phone — the Flutter app does not call the backend at all.
- No API keys anywhere. Gemini (official `google-genai` SDK, backend only) is not in this phase.
- No auth, no database, no scan history in this phase.

## Unresolved issues / limitations

See `docs/LIMITATIONS.md`, `docs/PERFORMANCE.md`, `docs/MONITORING.md`, and `docs/TEST_RESULTS.md`. In short: Flutter `analyze` / `test` results in `docs/TEST_RESULTS.md` are the ones actually obtained here; the real-device checks (including the frame-skipping measurement and the notification end-to-end test) must be run by you on the SM-A065F — they are not claimed as tested until you run them.
