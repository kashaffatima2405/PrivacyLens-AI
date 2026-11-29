# Phase 1 — Real-device testing checklist

Device: Samsung SM-A065F, Android 16, API 36, wireless ADB.
Run the backend first, then the app. Tick each box only with
evidence you actually saw on the phone.

## A. Backend (PowerShell)

- [ ] `py -3.12 -m venv .venv` then activate, `pip install -r requirements-dev.txt` — installs with no errors.
- [ ] `python -m pytest tests -v` — **4 passed**.
- [ ] `uvicorn app.main:app --host 127.0.0.1 --port 8000` starts, no traceback.
- [ ] `curl.exe http://127.0.0.1:8000/health` returns
      `{"status":"ok","service":"privacylens-backend","version":"0.1.0-phase1"}`
- [ ] `curl.exe http://127.0.0.1:8000/` returns service info with `"phase":"1"`.
- [ ] Unknown route returns 404 (e.g. `/does-not-exist`).

## B. Flutter tooling (PowerShell, in `mobile/`)

- [ ] `flutter --version` shows 3.47.2 / Dart 3.13.2.
- [ ] `flutter doctor` — no red errors for Android toolchain / connected device.
- [ ] `flutter pub get` — succeeds (no third-party packages to fetch).
- [ ] `flutter analyze` — no errors. Note any warnings and paste them.
- [ ] `flutter test` — all tests pass. Record the exact count.
- [ ] `adb devices` lists the SM-A065F.

## C. App — first launch

- [ ] `flutter run` installs and opens PrivacyLens AI, dark navy/teal UI.
- [ ] Home shows a loading indicator briefly, then a real list.
- [ ] Every row shows a real app name, a real icon (or letter tile),
      and a real package name. No placeholder / demo names.
- [ ] Count at the top matches roughly what you expect (note the
      exact number: ___ apps).
- [ ] The package-visibility notice is visible on the home screen.
- [ ] Pull the app to background and back — list is still there.

## D. Search

- [ ] Type `gmail` — only Gmail (or matching apps) remain.
- [ ] Type a package name, e.g. `com.google.android.gm` — it matches.
- [ ] Type `zzz-no-such-app` — empty state "No apps match" appears.
- [ ] Clear the search — full list returns.
- [ ] Search is case-insensitive (`GMAIL` works).

## E. Consent — the hard rule

- [ ] Tap any app — consent dialog appears, showing the app name
      and package name and exactly what will be read.
- [ ] Tap **Cancel** — you return to the list. No permission
      screen opens, nothing is scanned.
- [ ] Tap the same app again, tap **Scan Now** — permission screen opens.
- [ ] Press Android Back from the permission screen — you return
      to the list.

## F. Permission inspection — compare with Android Settings

Pick 3 apps and compare. Record each one:

| App | Granted in PrivacyLens | Granted in Settings > Apps > Permissions | Match? |
| --- | --- | --- | --- |
| e.g. Maps | LOCATION, … | LOCATION, … | Yes / No |
|  |  |  |  |
|  |  |  |  |
|  |  |  |  |

- [ ] Granted / Not granted counts add up to the requested total.
- [ ] At least one dangerous-granted permission (if any) is highlighted.
- [ ] An app with no requested permissions shows the "No permissions
      requested" empty state (try a simple system app if needed).
- [ ] Tap Refresh (top-right) — list reloads.

## G. Error / empty states

- [ ] With no apps matching a search, the empty state shows (see D).
- [ ] Kill the app and reopen it — it loads again without a crash.
- [ ] If an error screen ever appears, tap **Retry** — it must
      actually retry, not just dismiss.

## H. What must NOT happen in Phase 1

- [ ] No Gemini / AI screen, no risk score, no policy screen.
- [ ] No login, no account, no permission request from PrivacyLens
      itself at install (it needs no runtime permissions in Phase 1).
- [ ] No data is sent anywhere: the app makes no network call in Phase 1.

## Sign-off

- Date / time tested: _______________
- Flutter test count on your machine: _______________
- Backend pytest: _______________
- Must-pass failures (if any, paste exact error): _______________
- Approved for Phase 2? Yes / No
