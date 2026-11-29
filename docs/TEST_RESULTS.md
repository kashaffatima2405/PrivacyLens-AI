# Test results — Phase 1

Date run here: 2026-11-28 ~13:55 UTC (18:55 PKT), on this Linux VM.
Python here: 3.12.3. No Flutter / Dart / Java / Android SDK on this
machine — that is stated plainly below, not hidden.

## Actually run here — backend (PASSED)

Command (in `backend/`, venv at `/tmp/pl-venv`):

```
pip install -r requirements-dev.txt
pip check
python -m pytest tests -v
```

Result:

```
pip check: No broken requirements found.
pytest: 4 passed, 1 warning in 0.32s
  tests/test_health.py::test_health_returns_ok PASSED
  tests/test_health.py::test_root_returns_service_info PASSED
  tests/test_health.py::test_unknown_route_returns_404 PASSED
  tests/test_health.py::test_health_has_no_extra_secrets PASSED
  1 warning: starlette/testclient.py DeprecationWarning about
  anyio.abc.BlockingPortal — a warning in the test client library,
  not in PrivacyLens code. No action needed.
```

Live server smoke test (same venv, port 8001):

```
uvicorn app.main:app --host 127.0.0.1 --port 8001
curl http://127.0.0.1:8001/health
  -> {"status":"ok","service":"privacylens-backend","version":"0.1.0-phase1"}
curl http://127.0.0.1:8001/
  -> {"service":"privacylens-backend","version":"0.1.0-phase1","phase":"1","status":"ok"}
curl http://127.0.0.1:8001/does-not-exist
  -> HTTP 404
```

## NOT run here — Flutter (must be run on your laptop)

- `flutter analyze` — NOT run. No Flutter SDK on this machine.
- `flutter test` — NOT run. The 4 Flutter test files exist
  (`test/models_test.dart`, `test/app_filter_test.dart`,
  `test/app_scanner_service_test.dart`, `test/widget_test.dart`)
  and are written against the code in this ZIP, but they have
  not been executed anywhere yet.
- `flutter run` / real-device test on the SM-A065F — NOT run.
  No phone is paired with this machine, and no Android SDK
  exists here.
- Kotlin compilation — NOT run. No Java / Android SDK here.
  The Kotlin code was written against the Android 16 / API 36
  APIs documented in the code comments and checked by reading,
  not by compiling.

Do NOT treat Phase 1 as "tested" until you have run
`flutter analyze`, `flutter test`, and the checklist in
`docs/PHASE1_TESTING_CHECKLIST.md` on your laptop and phone,
and recorded the results there.

## What to paste back if something fails

- The exact command you ran, the full error output, and
  `flutter doctor -v` for any Flutter/Android failure.
- For a phone failure: the app name, what you tapped, what
  you saw, and the matching Settings > Apps > Permissions
  screen for the same app.
