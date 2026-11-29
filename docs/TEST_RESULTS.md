# Test results — Phase 3

## Phase 3 results actually obtained HERE (this Linux VM, 2026-11-28 ~19:30 PKT)

Flutter 3.47.2 / Dart 3.13.2, downloaded here for verification. No Android SDK exists here, so no APK build and no real-device run were possible here.

### `flutter analyze` — 0 errors, 0 warnings, 1 info issue

```
Analyzing mobile...
   info • Use an initializing formal to assign a parameter to a field.
          Try using an initialing formal ('this._repository') to initialize
          the field • lib/app.dart:13:7 • prefer_initializing_formals
1 issue found.
```

Same single info lint as Phase 1 and Phase 2. `flutter analyze` exits with code 1 when any info issue exists — that is the tool's behaviour, not a failure of the code.

### `flutter test` — 54 passed, 0 failed

```
00:07 +54: All tests passed!
```

11 test files, 54 tests total (Phase 2: 46). New in Phase 3:
- `policy_discovery_test.dart` (4 tests): result parsing with real statuses, plain-language labels, discover sends only one app + consent (no inventory field), backend URL falls back to the local default.
- `monitoring_diagnostics_test.dart` (4 tests): diagnostics fields parsed from the native status, a recorded notification error is surfaced, `ensureMonitoringWork` calls the native method, missing diagnostics fields tolerated.

### Backend — 26 passed, 0 failed

Fresh venv, Python 3.12.3, `pip check` clean:

```
pytest: 26 passed, 1 warning in 0.43s
  tests/test_health.py            4 passed (version now 0.3.0-phase3, phase 3)
  tests/test_discovery.py         7 passed (happy path with fake fetcher,
                                  listing failure -> unavailable, pasted text
                                  unverified and never fetched, manual
                                  private URL not fetched, consent required,
                                  bad package rejected, inventory field rejected)
  tests/test_parser_verifier.py   7 passed (text/link extraction, verification)
  tests/test_safe_fetch.py        8 passed (http / localhost / private IP /
                                  metadata 169.254.169.254 / userinfo /
                                  non-443 port / loopback rejected)
  1 warning: starlette/testclient.py DeprecationWarning about
  anyio.abc.BlockingPortal — a warning in the test client library,
  not in PrivacyLens code. No action needed.
```

### Live backend smoke test (real fetcher, this VM)

```
GET /health -> {"status":"ok","service":"privacylens-backend","version":"0.3.0-phase3"}
POST /discover (WhatsApp, consent) -> HTTP 200, all steps "unavailable",
  summary: "The Play Store listing could not be loaded, so no official
  documents were found. Try the manual link or pasted-text option, or
  check again later."
```

The Play Store fetch failed from this VM (its network cannot load play.google.com), and the service reported that honestly instead of inventing documents. **This is not proof that Play discovery works on your laptop** — it must be tested there with the backend running and internet access, using `docs/PHASE3_TESTING_CHECKLIST.md`. Google may also block or rate-limit automated Play Store fetches; the manual fallback is the backup for that case.

### Static verification run here

- All Dart imports resolve; no `../../../` in `lib/`; no TODO/FIXME in Dart or Kotlin.
- All 13 MethodChannel methods present in both `AppConstants` (Dart) and `AppScannerPlugin.kt` (Kotlin).
- Manifest: `NewAppReceiver` is `android:exported="false"` (preserved correction); no `PACKAGE_*` intent-filter in the manifest (only in the explanatory comment); `PrivacyLensApplication` declared as the application class; dynamic receiver uses `RECEIVER_EXPORTED`.
- 8 Kotlin files, including the new `PrivacyLensApplication.kt` and `BackendSettings.kt`.
- Backend: no `google-genai` dependency (the word appears only in "Do NOT add" comments); `httpx` is the only new runtime dependency, already a dev dependency before.

### The Phase 2 icon-cache fix, kept

The first Phase 2 run here was 43/46 (icon-cache timeouts); `AppIconCache.load()` was rewritten to async/await and the suite passed 46/46. That fix is still in this ZIP and the icon-cache tests still pass.

## Phase 2 results reported by Muhammad (on his SM-A065F, Android 16, API 36)

- `flutter analyze`: zero errors, zero warnings, one informational lint.
- `flutter test`: 46/46 passed.
- APK build and installation successful. Monitoring enabled. Notification permission enabled.
- **Failure reported: a newly installed application appeared in the installed apps list, but the automatic notification with Check this app / Not now did not appear.** The investigation and fix are in `docs/MONITORING.md` and the README. The notification end-to-end test was NOT run here — it must be run on the phone with `docs/PHASE3_TESTING_CHECKLIST.md`.

## Phase 1 results reported by Muhammad (on his SM-A065F)

- `flutter analyze`: zero errors, zero warnings, one informational lint.
- `flutter test`: all 17 tests passed (the Phase 1 suite — 4 test files).
- APK build and installation successful. Dart VM debugging connection successful.
- 422 installed applications detected dynamically. System applications identified correctly.
- Scan consent workflow working. Real permission inspection working.
- One tested application displayed 67 requested, 56 granted, 11 not granted, and 14 dangerous permissions.

## NOT run here — must be run on your laptop / phone

- `flutter run` / APK build — no Android SDK here. Kotlin compilation was NOT run here; the Kotlin was checked by reading and by the static checks above, not by compiling.
- Real-device checks — NOT run here: the notification end-to-end test (install while open / closed / Not now / update-is-not-new), the frame-skipping measurement, and the live Play Store policy discovery from your laptop's internet. Use `docs/PHASE3_TESTING_CHECKLIST.md` and record the actual numbers.
- The WorkManager periodic check (15 minutes) was NOT observed running here — it needs a real device with the app installed.

Do NOT treat Phase 3 as fully tested until you have run the checklist in `docs/PHASE3_TESTING_CHECKLIST.md` on your laptop and phone and recorded the results there.

## What to paste back if something fails

- The exact command you ran, the full error output, and `flutter doctor -v` for any Flutter/Android failure.
- For a phone failure: the app name, what you tapped, what you saw, and the matching Settings > Apps > Permissions screen for the same app.
- For a notification failure: the full Settings > Monitoring diagnostics screen (last check, last new app, last install event, notification error), and whether the app was open, closed, or force-stopped.
- For a policy discovery failure: whether the backend was running, the backend address in Settings, and the uvicorn terminal output.
