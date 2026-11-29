# PrivacyLens AI — Phase 3

> **Phase 3, 2026-11-28.** Phase 2 was verified by Muhammad on his Samsung SM-A065F (Android 16, API 36): `flutter analyze` zero errors / zero warnings / one info lint, `flutter test` 46/46 passed, APK built and installed, monitoring enabled, notification permission enabled. **One real failure was reported: a newly installed app appeared in the list but no notification appeared.** This ZIP fixes that monitoring failure and adds Phase 3 policy discovery. No Gemini, no live screen capture.
>
> **Your local corrections are preserved:** Java 21 (not Java 25) to run Gradle, NDK 28.2.13676358 pinned in `app/build.gradle.kts`, Android SDK `E:\Sdk`, Flutter `C:\flutter`, and `android.permission.INTERNET` in `AndroidManifest.xml` for Dart VM debugging. **NewAppReceiver stays `android:exported="false"`** — see the monitoring fix below for why that matters.

## What Phase 3 fixes and adds

**Part A — Monitoring notification fix (the reported failure)**

Why the notification did not appear, after investigating the Phase 2 code:
1. The manifest receiver was changed locally to `android:exported="false"`. A manifest receiver with `exported="false"` only receives intents from the same app — it does **not** receive the system's `PACKAGE_ADDED` broadcast. That is an Android platform rule, not a code bug, and it cannot be bypassed without `exported="true"` (forbidden by you) or a foreground service (also forbidden by you).
2. There was no app-resume check: only Settings > "Check now" compared the snapshot. Opening the app showed the new app in the list but never compared the snapshot, so no notification was produced until WorkManager ran (up to 15 minutes later).
3. The old code saved the snapshot and marked the app as notified **before** attempting the notification. If the notification was dropped, the app was lost forever.

What changed:
- Package broadcasts are now registered **dynamically** in `PrivacyLensApplication` (`RECEIVER_EXPORTED`, while the process is alive), so installs are caught live while PrivacyLens is open or running in the background. The manifest receiver stays `exported="false"` and handles **only** the internal "Not now" action, which arrives as an explicit broadcast from our own PendingIntent and works with `exported="false"`. Do NOT add `PACKAGE_*` actions back to the manifest — they would silently never fire.
- **App-resume check:** every time you open PrivacyLens (or it comes back to the foreground), it compares the installed list with its snapshot and alerts for any app it missed. A normal list refresh never touches the snapshot, so a refresh can never mark a new app as seen before notification processing.
- Notification is attempted **first**; only a successfully shown notification marks the app as notified. A failed delivery is recorded and the app is retried on the next check.
- **Settings > Monitoring diagnostics** shows: monitoring on/off, notification permission, last successful check, last new app found, last install event seen, last background check run, and any notification delivery error.
- **Honest limit, still in force:** while PrivacyLens is force-stopped, no notification can appear — Android blocks install events and background work until you open the app again. The resume check is what catches it then. There is no foreground service and no persistent monitoring.

**Part B — Policy discovery (Phase 3)**

- From the permission screen, **Find Privacy Policy and Terms** asks your permission first (it states exactly what will be sent: this one app's name and package name — never your installed-app list), then the backend looks up the official Play Store listing, the Privacy Policy, the Terms and Conditions, and the Data Safety section.
- The investigation screen shows the real steps — checking permissions, finding official information, finding Privacy Policy, finding Terms, checking Data Safety, preparing the report — with each step's real status: **Confirmed / Not confirmed / Not found / Partly read**. While the backend is working it shows one honest "Contacting the backend…" state; it does not animate steps as if they were finishing.
- Documents are verified only when their link was found on the official Play Store listing or the developer's own website **and** the document was actually read. Manual links and pasted text are always shown as "Not confirmed".
- Manual fallback is built in: paste an official link or the document text when automatic discovery fails.
- Data Safety is usually **Not found** here, honestly: the Play Store loads that section with JavaScript, which a static fetch cannot read. Open the Play Store listing on your phone for the full section.

**Part C — Backend (Phase 3)**

- FastAPI backend extended with `POST /discover` (plus the existing `GET /` and `GET /health`). Stateless: nothing is stored, no database, no files.
- Modular services: `discovery/safe_fetch.py` (SSRF protection), `discovery/parser.py` (HTML text/links, standard library only), `discovery/verifier.py` (source verification), `discovery/discovery.py` (the investigation).
- SSRF protection: only `https`, only port 443, no userinfo, no localhost, every resolved IP must be public (private / loopback / link-local including 169.254.169.254 are rejected), at most 3 redirects (each re-checked), 10 s timeout, 2 attempts, 2 MB cap with truncation reported.
- The backend URL is configurable: Settings > Backend (policy checks). Default is `http://127.0.0.1:8000` for local testing. For a public setup, change it to your HTTPS address. **Note for local testing:** on your phone, `127.0.0.1` is the phone itself, not your laptop — use your laptop's Wi-Fi address (e.g. `http://192.168.1.5:8000`) in Settings, and start uvicorn with `--host 0.0.0.0` so the phone can reach it. See the backend section below.

**Not in Phase 3:** Gemini integration, risk reports, live screen capture / OCR. Do not expect those buttons or screens — they do not exist yet.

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
        models/                        # InstalledApp, AppPermission, PermissionResult, MonitoringStatus, DiscoveryResult
        services/
          app_scanner_service.dart     # MethodChannel wrapper
          app_icon_cache.dart          # lazy icon cache (Part B)
          monitoring_service.dart      # monitoring channel wrapper
          policy_discovery_service.dart # POST /discover, backend URL (Phase 3)
        repositories/app_repository.dart  # list cache + monitoring
      presentation/
        app_shell.dart                 # Home / Apps / Settings, loads apps once, resume check (Phase 3)
        load_state.dart
        screens/
          home_screen.dart             # dashboard
          apps_screen.dart             # Your / System / All filters
          settings_screen.dart         # monitoring, diagnostics, backend URL, limits
          permission_detail_screen.dart # categories, Advanced details, Open settings, Find policy
          policy_discovery_screen.dart # investigation steps + manual fallback (Phase 3)
        widgets/                       # app tile (lazy icon), consent, permission tile, onboarding, discovery consent
    android/
      app/src/main/AndroidManifest.xml # INTERNET + POST_NOTIFICATIONS + NewAppReceiver
      app/src/main/kotlin/com/privacylens/app/
        MainActivity.kt                # stores notification Scan Now package
        PrivacyLensApplication.kt      # dynamic package receiver + WorkManager re-schedule (Phase 3)
        BackendSettings.kt             # backend URL storage (Phase 3)
        AppScannerPlugin.kt            # PackageManager bridge + monitoring + backend URL methods
        MonitoringManager.kt           # local snapshot, WorkManager scheduling
        NotificationHelper.kt          # new-app notification + actions
        NewAppReceiver.kt              # install broadcasts + Not now action
        NewAppCheckWorker.kt           # WorkManager periodic check
      settings.gradle.kts / app/build.gradle.kts  # AGP 8.13.2, Kotlin 2.2.20, NDK 28.2.13676358, WorkManager 2.10.0
    test/                  # 11 test files (see docs/TEST_RESULTS.md)
    pubspec.yaml           # NO third-party Dart dependencies
  backend/                 # FastAPI, Python 3.12 — Phase 3: POST /discover
    app/main.py            # GET /, GET /health, POST /discover
    app/discovery/         # safe_fetch, parser, verifier, discovery, models
    tests/                 # test_health, test_discovery, test_safe_fetch, test_parser_verifier
  docs/
    ARCHITECTURE.md
    LIMITATIONS.md
    PERFORMANCE.md         # Part B: what was optimised, what needs profiling
    MONITORING.md          # Part C: how detection works and its limits
    PHASE3_TESTING_CHECKLIST.md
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

### 1. Backend (Phase 3 — run this first, policy checks need it)

```powershell
cd D:\PrivacyLens\privacylens\backend
py -3.12 -m venv .venv
.\.venv\Scripts\Activate.ps1
python -m pip install --upgrade pip
pip install -r requirements-dev.txt
python -m pytest tests -v
```

Expected: **26 passed**. Then start the server:

```powershell
uvicorn app.main:app --host 127.0.0.1 --port 8000
```

For the phone to reach the backend (policy checks from the phone), use your laptop's Wi-Fi address instead. Find it with `ipconfig` (look for the Wi-Fi IPv4 address, e.g. `192.168.1.5`), then:

```powershell
uvicorn app.main:app --host 0.0.0.0 --port 8000
```

Then in PrivacyLens go to Settings > Backend (policy checks), set the address to `http://192.168.1.5:8000` (your real address, not this example), tap **Save address**, then **Test connection**. It must say the backend is reachable. If Windows Firewall asks, allow Python/uvicorn on the private network. `127.0.0.1` on the phone means the phone itself — it will never reach your laptop.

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

Full checklist: `docs/PHASE3_TESTING_CHECKLIST.md`. The must-pass checks are:

1. Home shows real counts (422 total on your phone, split into your apps / system apps) and the three tabs work.
2. Apps tab defaults to your apps; System and All filters change the list; search works.
3. Tapping an app shows the plain-language consent dialog. **Not now** goes back and scans nothing.
4. **Check this app** opens the permission screen with groups, plain labels, and Advanced details. Compare one app with Android Settings > Apps > that app > Permissions — granted / not-granted must match.
5. **Open this app in Android settings** opens the system settings for that app. Changing a permission there, then re-checking in PrivacyLens, must show the new state.
6. Monitoring stays **off** by default. Turning it on in Settings shows the onboarding first, then no notification for the apps already installed.
7. Install a new app (any small app from the Play Store), wait for the notification, tap **Check this app** — it must open the consent dialog for that new app. Tap **Not now** on another new app — it must dismiss without scanning. Then check **Settings > Monitoring diagnostics**: it must show the last new app found and the last install event seen, with no notification error.
8. Backend `/health` still returns `ok`.
9. With the backend running and reachable from the phone, open an app, tap **Find Privacy Policy and Terms**, approve the consent dialog, and check the investigation screen: steps show real statuses, documents show their source URLs, and nothing is presented as confirmed unless it was found on an official page.

If any of those fails, stop and paste the exact error — do not approve the next phase yet.

## Android platform restrictions — read this

Android 11+ limits which installed apps an app can see. This build declares `QUERY_ALL_PACKAGES` for the sideload demo, plus a `<queries>` launcher-intent fallback. Google Play requires a Permissions Declaration Form for `QUERY_ALL_PACKAGES` and review takes days — Play Store is **not** the deployment path. New-app alerts are limited too: if PrivacyLens is force-stopped, Android delivers no install events and runs no periodic check until you open the app again, and the periodic check runs about every 15 minutes at most. Full details: `docs/LIMITATIONS.md` and `docs/MONITORING.md`. The app shows these limits in Settings.

## Privacy — Phase 3

- No scan without explicit consent, per app. Monitoring alerts never scan by themselves.
- Only permission names and their granted state are read, on-device, via PackageManager.
- The installed-app snapshot for monitoring is kept in SharedPreferences on the phone only. No files, photos, messages, contacts or location are read. No data leaves the phone — except one thing, and only after you approve it: a policy check sends **only that one app's name and package name** to the backend you configured in Settings. Your installed-app list is never sent. The backend stores nothing.
- No API keys anywhere. Gemini (official `google-genai` SDK, backend only) is not in this phase.
- No auth, no database, no scan history in this phase.

## Unresolved issues / limitations

See `docs/LIMITATIONS.md`, `docs/PERFORMANCE.md`, `docs/MONITORING.md`, and `docs/TEST_RESULTS.md`. In short: Flutter `analyze` / `test` results in `docs/TEST_RESULTS.md` are the ones actually obtained here; the real-device checks (including the frame-skipping measurement and the notification end-to-end test) must be run by you on the SM-A065F — they are not claimed as tested until you run them.
