# Test results — Premium Edition

## Premium results actually obtained HERE (this Linux VM, 2026-11-30)

Version `0.7.0+7` (Flutter) / `0.7.0-premium` (backend, phase `"9"`).

- **Flutter: 152 passed, 0 failed** (`flutter test`, 15 s). Baseline
  118 Phase 8 tests still pass. **34 new Premium tests:**
  - `test/premium_features_test.dart` (25): Radar layout (bands,
    latest-per-app dedupe, 60-node cap + overflow count, no
    overlapping positions, nothing fabricated), X-Ray statuses
    (allowed/denied/mixed/not-requested/unknown, foreground-service
    capabilities never counted as data access), Transformation
    (improvement only when the score drops, null cases, recent
    improvements), named-app voice commands ("Scan Snapchat" →
    `snapchat`, "Check WhatsApp" → `whatsapp`, "Tell me in Urdu"
    is a language switch not an app name), RTL
    (`urdu.isRtl == true`), language code round-trips, navigation
    labels in all three languages, Insights dedupe.
  - `test/voice_controller_test.dart` (9): speak in order and
    return to idle; Stop interrupts a blocked sentence; voice OFF
    stops playback and blocks new speech; Pause keeps the sentence
    and Resume re-speaks it, then continues; language change
    cancels speech; a new Listen stops the old speech (no
    overlap); Replay; speech-rate clamping; `loadSettings` reads
    the mocked preferences. Plus `splitSentences` (English/Urdu
    punctuation, long-sentence comma splits, empty text).
- **Backend: 92 passed, 0 failed** (`pytest`, 1.35 s), `pip check`
  clean. No backend code changed in Premium; the version string
  moved to `0.7.0-premium` / phase `"9"` and the health test was
  updated to expect it.
- **`flutter analyze`: 0 errors, 0 warnings, 1 informational lint**
  (pre-existing `prefer_initializing_formals` at `lib/app.dart:17`).
- **Two real bugs found by the new tests and fixed in this build:**
  1. `_extractAppQuery` used plain `replaceAll('app')`, which ate
     "WhatsApp" and returned "whats". It now removes whole words
     only.
  2. `parseVoiceCommandRich` ran named-app extraction for any
     text containing "scan", so "Open document scanner" became a
     scan of "open document". Extraction now runs only when the
     resolved command is a scan (or still unknown).
- **One real layout bug found by the widget tests and fixed:**
  the central Scan button's column overflowed the 72 px nav bar
  by 2 px (the 56 px circle). The circle is now 52 px.
- **Deliberate test updates (not regressions):** scan history
  now keeps re-scans (cap 50, was replace + cap 30) so
  Transformation can compare before/after; Urdu summary wording
  is now conversational Pakistani Urdu; widget tests pump past
  the 900 ms branded splash.

## Phase 8 results actually obtained HERE (this Linux VM, 2026-11-30)

## Phase 8 results actually obtained HERE (this Linux VM, 2026-11-30)

Flutter 3.47.2 / Dart 3.13.2. No Android SDK exists here, so no APK build, no Kotlin compile, and no real-device run were possible here.

### `flutter analyze` — 0 errors, 0 warnings, 1 info issue

The single info lint is the pre-existing `lib/app.dart:13` `prefer_initializing_formals` (same as Phases 1–7). `flutter analyze` exits with code 1 when any info issue exists — that is the tool's behaviour, not a failure of the code.

### `flutter test` — 118 passed, 0 failed

29 new tests in Phase 8: `voice_summary_test.dart` (EN/UR/Roman Urdu summaries, detailed cap, no hacking claims), `voice_command_parser_test.dart` (all commands + unknown never guessed, every example phrase parses), `app_strings_test.dart` (every key in all three languages), `insights_test.dart` (distribution, average, top categories), `preferences_scan_history_test.dart` (language round-trip, defaults, history dedupe/cap-30/corrupt-JSON/clear). All 89 earlier tests still pass.

### Backend — 92 passed, 0 failed

Fresh venv, Python 3.12.3, `pip check` clean. 8 new tests in `test_language.py`: Urdu/Roman-Urdu prompt instructions, English with no language note, `/assess` and `/analyze-document` accept `language`, invalid language rejected (422), local scoring unchanged by language.

### NOT run here (must not be claimed)

- Kotlin compilation / APK build (no Android SDK on this VM) — `VoicePlugin.kt`, `RECORD_AUDIO`, MainActivity registration are uncompiled here.
- Real-device voice output (TTS), Urdu voice availability, speech recognition, Insights tab on a phone, Gemini in Urdu live.
- Any deployment — `render.yaml` is a definition only; no URL exists.

---

# Test results — Final (Phase 7)

## Final results actually obtained HERE (this Linux VM, 2026-11-29)

Flutter 3.47.2 / Dart 3.13.2. No Android SDK exists here, so no APK build and no real-device run were possible here.

### `flutter analyze` — 0 errors, 0 warnings, 1 info issue

The single info lint is the pre-existing `lib/app.dart:13` `prefer_initializing_formals` (same as Phases 1–4). `flutter analyze` exits with code 1 when any info issue exists — that is the tool's behaviour, not a failure of the code.

### `flutter test` — 89 passed, 0 failed

```
00:16 +89: All tests passed!
```

89 tests (Phase 4: 74). New in the final cycle: foreground-service categorization, duplicate-capability counted once, partial-policy grey, foreground-service report counts, `document_scanner_service_test.dart` (picker/OCR channels, ai_consent body, oversize/empty rejected before any request, history, result parsing), 12-stage workflow expectations, and the assessment-service changes (policyComplete, source_name/truncated/developer_name in the payload).

### Backend — 84 passed, 0 failed

Fresh venv, Python 3.12.3, `pip check` clean:

```
pytest: 84 passed in ~0.5s
  tests/test_discovery_ranking.py      (Snapchat ranking, platform rejection,
                                        Google-app exception, continue after
                                        failure, developer info, Data Safety)
  tests/test_evidence_filtering.py    (unverified platform doc excluded,
                                        missing = unknown, partial = incomplete,
                                        grouped storage finding, Gemini downgrade
                                        / discard, 0 red / 7 grey consistency,
                                        inDrive score 2)
  tests/test_document_analysis.py     (consent, oversize, local findings,
                                        suspicious credentials, Gemini quote
                                        validation, truncated-JSON salvage,
                                        retry-once transient, no auth retry,
                                        diagnostics)
  tests/test_rate_limit.py            (429 after limit, GET not limited)
  Phase 4 suites                      52 passed (unchanged, with the
                                        documented behaviour updates: cap test
                                        now uses all 12 categories = 100,
                                        health expects 0.5.0-final / phase "7")
```

### Live backend smoke test (no Gemini key configured, this VM)

```
GET /health -> {"status":"ok","service":"privacylens-backend","version":"0.5.0-final","phase":"7","gemini":"not configured"}
POST /assess (Test App, location granted, ai_consent=true) -> HTTP 200, ai_status "disabled", score 15
```

Gemini correctly reported as not configured and the local analysis was still returned in full. No real Gemini call was made here (no key exists on this machine).

### NOT run here — must be run on the laptop / phone

- `flutter run` / APK build — no Android SDK here. **Kotlin compilation was NOT run here**; the new `ScannerPlugin.kt`, the `MonitoringManager.kt` reinstall fix, and the ML Kit dependency were checked by reading, by `flutter analyze`, and by tests — not by compiling.
- Real-device checks — NOT run here: heads-up banner on screen, automatic refresh, the Snapchat policy-discovery fix, the inDrive permission numbers, scanner OCR/PDF, a live Gemini reply. Use `docs/FINAL_TESTING_CHECKLIST.md` and record the actual results there.
- Live Play Store discovery — NOT run here (the static Play fetch failed from this VM in Phase 3 and was reported honestly). It must be tested from the laptop's internet.
- Deployment — NOT run here. The Dockerfile was written and reviewed but never built or pushed; no deployment URL exists.

---

# Test results — Phase 4

## Phase 4 results actually obtained HERE (this Linux VM, 2026-11-29)

Flutter 3.47.2 / Dart 3.13.2. No Android SDK exists here, so no APK build and no real-device run were possible here.

### `flutter analyze` — 0 errors, 0 warnings, 1 info issue

The single info lint is the pre-existing `lib/app.dart:13` `prefer_initializing_formals` (same as Phases 1–3). `flutter analyze` exits with code 1 when any info issue exists — that is the tool's behaviour, not a failure of the code.

### `flutter test` — 74 passed, 0 failed

14 test files, 74 tests total (Phase 3: 54). New in Phase 4: `risk_scorer_test.dart` (10 tests: score math, level bands, cap at 100, policy-explains orange / silent red / missing grey, determinism, report counts), `notification_channel_test.dart` (7 tests: channel state parsing, heads-up guidance, monitoring status heads-up fields, channel state from the channel, app-event parsing), `assessment_service_test.dart` (3 tests: all 8 stages run with real statuses, assess request carries ai_consent and only one app, recordScanDecision calls the channel). All 54 Phase 3 tests still pass unchanged.

### Backend — 52 passed, 0 failed

Fresh venv, Python 3.12.3, `pip check` clean, `google-genai==1.52.0` installed (pure-Python wheel, no compiler needed on Windows):

```
pytest: 52 passed, 1 warning in 0.49s
  tests/test_risk_scorer.py     10 passed (score, bands, cap, sections, categories)
  tests/test_gemini_client.py    7 passed (no key disabled, invalid JSON discarded,
                                  wrong shape discarded, rate-limit + timeout
                                  classification, prompt wraps policy as untrusted data)
  tests/test_assessment.py       8 passed (consent 403, inventory 422, bad package 400,
                                  local-only scoring, policy orange/red, Gemini
                                  failure keeps local analysis, invalid AI findings
                                  discarded, no key leaked)
  tests/test_health.py           4 passed (version 0.4.0-phase4, phase 4)
  Phase 3 suites                26 passed (unchanged)
  1 warning: starlette/testclient.py DeprecationWarning about
  anyio.abc.BlockingPortal — a warning in the test client library,
  not in PrivacyLens code.
```

### Live backend smoke test (no Gemini key configured, this VM)

```
GET /health -> {"status":"ok","service":"privacylens-backend","version":"0.4.0-phase4","gemini":"not configured"}
POST /assess (Test App, location granted, ai_consent=true) -> HTTP 200, ai_status "disabled", score 15
```

Gemini correctly reported as not configured and the local analysis was still returned in full. No real Gemini call was made here (no key exists on this machine) — a live Gemini reply must be tested from the laptop with a key in `backend/.env`.

### Static verification run here

- All 19 Dart MethodChannel method names are present in `AppScannerPlugin.kt` (13 from Phase 3 + 5 new Phase 4 methods + event channel). The EventChannel `com.privacylens/app_events` is registered in Kotlin and consumed in Dart.
- NotificationHelper uses the new HIGH channel id `privacylens_new_apps_high` with `PRIORITY_HIGH`; no `fullScreenIntent` anywhere; the old DEFAULT channel is deleted once on migration.
- No TODO/FIXME in Dart or Kotlin. No hardcoded API key anywhere (`GEMINI_API_KEY` is read from the environment only; `.env` is git-ignored, `.env.example` is a placeholder).
- Dart and Python risk scorers share the same weights, bands, and section rules; both test suites pin the same cases (see `docs/RISK_SCORING.md`).

### NOT run here — must be run on your laptop / phone

- `flutter run` / APK build — no Android SDK here. Kotlin compilation was NOT run here; the Kotlin was checked by reading and by the static checks above, not by compiling.
- Real-device checks — NOT run here: heads-up banner appearing on the screen, automatic list refresh on install/remove, the permission report numbers, the dashboard score, and a live Gemini reply. Use `docs/PHASE4_TESTING_CHECKLIST.md` and record the actual results there.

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
