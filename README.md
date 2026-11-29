# PrivacyLens AI — Phase 1

Proactive Android privacy guardian agent. **Phase 1 only.**

Phase 1 does exactly this, and nothing else:
- Lists real installed apps on the device (name, icon, package name) via Android `PackageManager`.
- Search by app name or package name.
- Asks explicit consent before any scan — **Scan Now / Cancel**. Cancel scans nothing.
- After consent, inspects that app's real requested and granted permissions and displays them, with dangerous-granted permissions highlighted.
- Minimal FastAPI backend with a health-check endpoint only.

**Not in Phase 1:** Gemini integration, policy / Terms discovery, risk reports, live screen capture / OCR, scan history, authentication, database. Do not expect those buttons or screens — they do not exist yet. Phase 2 needs your approval after you verify Phase 1 on your phone.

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
        theme/app_theme.dart           # dark navy / teal
        utils/app_filter.dart          # pure search logic
      data/
        models/                        # InstalledApp, AppPermission, PermissionResult
        services/app_scanner_service.dart  # MethodChannel wrapper
        repositories/app_repository.dart
      presentation/
        screens/home_screen.dart
        screens/permission_detail_screen.dart
        widgets/                       # app tile, consent dialog, permission tile, states
    android/
      app/src/main/AndroidManifest.xml
      app/src/main/kotlin/com/privacylens/app/
        MainActivity.kt
        AppScannerPlugin.kt            # PackageManager bridge
      settings.gradle.kts / app/build.gradle.kts
    test/                  # models, filter, channel-mock, widget smoke test
    pubspec.yaml           # NO third-party Dart dependencies in Phase 1
  backend/                 # FastAPI, Python 3.12
    app/main.py            # GET / and GET /health only
    app/config.py
    requirements.txt       # fastapi, uvicorn only — no google-genai yet
    requirements-dev.txt   # pytest, httpx
    tests/test_health.py
  docs/
    ARCHITECTURE.md
    PHASE1_TESTING_CHECKLIST.md
    LIMITATIONS.md
    TEST_RESULTS.md        # actual results run here + what was NOT run here
```

## Environment this was built for

- Windows 11, Flutter 3.47.2, Dart 3.13.2, Android Studio, Android SDK `E:\Sdk`, Build Tools 36.0.0, Java 21, Python 3.12.10, Git 2.56.0
- Test device: Samsung SM-A065F, Android 16, API 36, ARM64, wireless ADB connected
- Package: `com.privacylens.app`, channel: `com.privacylens/app_scanner`

## Install — Windows PowerShell, one command at a time

### 1. Backend

```powershell
cd D:\PrivacyLens\privacylens\backend
py -3.12 -m venv .venv
.\.venv\Scripts\Activate.ps1
python -m pip install --upgrade pip
pip install -r requirements-dev.txt
```

Check it works:

```powershell
python -m pytest tests -v
```

Expected: **4 passed**. See `docs/TEST_RESULTS.md` for the exact run done here.

Run the server (keep this window open):

```powershell
uvicorn app.main:app --host 127.0.0.1 --port 8000
```

In a second PowerShell window, or a browser:

```powershell
curl.exe http://127.0.0.1:8000/health
```

Expected: `{"status":"ok","service":"privacylens-backend","version":"0.1.0-phase1"}`

Stop the server with `Ctrl+C` in its window.

### 2. Flutter app

Unzip to a short path with no spaces if possible, e.g. `D:\PrivacyLens\privacylens`.

First, create `mobile\android\local.properties` from the example and check your paths:

```powershell
cd D:\PrivacyLens\privacylens\mobile
Copy-Item android\local.properties.example android\local.properties
notepad android\local.properties
```

It must point at your real Flutter SDK and at `E:\Sdk`:

```
flutter.sdk=D:\\dev\\flutter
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

`adb devices` must list your Samsung SM-A065F. If wireless ADB drops, reconnect it first — `flutter run` cannot see a disconnected phone.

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

## What to verify first on the phone

Full checklist: `docs/PHASE1_TESTING_CHECKLIST.md`. The five must-pass checks are:

1. Home shows real apps from your phone, with real icons and package names — no fake list.
2. Search `gmail`, `maps`, `settings` filters the list; clearing search restores it.
3. Tapping an app shows the consent dialog. **Cancel** goes back and scans nothing.
4. **Scan Now** opens the permission screen. Compare one app (e.g. a maps app) with Android Settings > Apps > that app > Permissions — granted / not-granted must match.
5. Backend `/health` returns `ok` from the commands above.

If any of those five fails, stop and paste the exact error — do not approve Phase 2 yet.

## Android platform restriction — read this

Android 11+ limits which installed apps an app can see. This build declares `QUERY_ALL_PACKAGES` in `AndroidManifest.xml` for the sideload demo, plus a `<queries>` launcher-intent fallback. Without `QUERY_ALL_PACKAGES`, only launcher apps are visible and the list will be partial. Google Play requires a Permissions Declaration Form for `QUERY_ALL_PACKAGES` and review takes days — Play Store is **not** the Phase 1 deployment path. Full details: `docs/LIMITATIONS.md`. The app itself shows this notice on the home screen.

## Privacy — Phase 1

- No scan without explicit consent, per app.
- Only permission names and their granted state are read, on-device, via PackageManager.
- No files, photos, messages, contacts or location are read. No data leaves the phone in Phase 1 — the Flutter app does not call the backend at all in Phase 1.
- No API keys anywhere in Phase 1. Gemini (official `google-genai` SDK, backend only) is Phase 2.
- No auth, no database, no scan history in Phase 1.

## Unresolved issues / limitations

See `docs/LIMITATIONS.md` and `docs/TEST_RESULTS.md`. In short: Flutter was **not** compiled or run on a phone here (no Flutter / Android SDK on this machine), so `flutter analyze`, `flutter test` and the real-device checks are **not yet verified** — they are for you to run on your laptop and phone. Only the backend tests and live `/health` smoke test were actually run here, and their exact output is in `docs/TEST_RESULTS.md`.
