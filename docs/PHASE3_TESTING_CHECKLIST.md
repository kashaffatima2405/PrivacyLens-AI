# Phase 3 testing checklist — run on your laptop + SM-A065F

Record the actual result for each line. Do not mark a line passed unless you saw it happen.

## Setup (do first)

- [ ] Java 21 is active in this PowerShell window: `$env:JAVA_HOME="C:\Program Files\Java\jdk-21"` then `java -version` shows 21.
- [ ] Uninstalled the Phase 2 app from the phone first, then installed this Phase 3 build fresh (`flutter run`).
- [ ] Backend: `cd D:\PrivacyLens\privacylens\backend`, created `.venv` with `py -3.12`, `pip install -r requirements-dev.txt`, `python -m pytest tests -v` → record the result: ___ passed, ___ failed.
- [ ] Backend server started: `uvicorn app.main:app --host 0.0.0.0 --port 8000` (for phone access).
- [ ] In PrivacyLens Settings > Backend (policy checks): set the address to your laptop's Wi-Fi address (e.g. `http://192.168.1.5:8000`), tapped **Save address**, then **Test connection** → it says the backend is reachable. Record the address used: ___.

## Phase 1 + 2 regression (must still pass)

- [ ] `flutter analyze` → ___ errors, ___ warnings, ___ info lint(s).
- [ ] `flutter test` → ___ / 54 passed.
- [ ] Home shows real counts (total ___ / your ___ / system ___).
- [ ] Apps tab defaults to your apps; System and All filters change the list; search works.
- [ ] Tapping an app shows the consent dialog; **Not now** scans nothing; **Check this app** opens the permission screen with groups, plain labels, Advanced details.
- [ ] **Open this app in Android settings** opens that app's system settings.

## Part A — monitoring fix (the reported failure)

- [ ] Monitoring is **off** by default on a fresh install.
- [ ] Settings > Monitoring diagnostics exists and shows: monitoring Off, last check "Never", last new app "None yet", no notification error.
- [ ] Turn monitoring on (onboarding shown first). No notification for the apps already installed.
- [ ] **Test 1 — app open:** with PrivacyLens open, install a small app from the Play Store. A notification "New app installed: <name>" appears (within seconds, while the app is open). Record how long it took: ___.
- [ ] Tap **Check this app** on that notification → PrivacyLens opens and shows the consent dialog for that exact app. Tap **Not now** in the dialog → nothing is scanned.
- [ ] **Test 2 — app closed:** close PrivacyLens (swipe it away, do NOT force-stop), install another small app. Open PrivacyLens again. A notification appears (from the resume check) OR Settings > Diagnostics shows the new app as "Last new app found" with no notification error. Record what happened: ___.
- [ ] **Test 3 — Not now:** install a third small app, tap **Not now** on its notification → the notification disappears and nothing is scanned. Opening PrivacyLens shows no consent dialog for that app.
- [ ] **Test 4 — update is not new:** update an installed app (Play Store > Updates). No new-app notification appears for it. Diagnostics "Last new app found" does not change to that app.
- [ ] **Test 5 — duplicates:** the same new app is notified about only once, even after closing and reopening PrivacyLens.
- [ ] Settings > Diagnostics "Last successful check" shows a recent time, "Last install event seen" shows a PACKAGE_ADDED entry, and there is no notification error. If there IS an error, paste it back exactly.
- [ ] Turn monitoring off → notifications are cancelled and no new notification appears for a further install.

## Part B — policy discovery

- [ ] Open an app's permission screen → **Find Privacy Policy and Terms** button is visible. Tap it → a consent dialog appears stating exactly what will be sent (this app's name and package name, NOT the installed-app list) and the backend address.
- [ ] Tap **Not now** in that dialog → nothing is sent, no investigation screen opens.
- [ ] Tap **Yes, check this app** → the investigation screen opens, shows "Contacting the backend…", then shows all six steps with real statuses (Confirmed / Not confirmed / Not found / Partly read). Record the app and the status of each step:
  - App: ___ — Official information: ___ / Privacy Policy: ___ / Terms: ___ / Data Safety: ___ / Report: ___.
- [ ] A document marked Confirmed shows a source URL and an excerpt. A document marked Not found shows no invented text.
- [ ] Data Safety is expected to be **Not found** with an explanation about JavaScript — that is the honest result, not a failure.
- [ ] Manual fallback: paste an official Privacy Policy link into the link box and tap **Check this link** → the result is shown as "Not confirmed". Paste some text into the text box and tap **Use this text** → the result is shown as "Not confirmed".
- [ ] With the backend stopped, tapping **Find Privacy Policy and Terms** and approving shows a clear "could not reach the backend" error (not a crash, not fake results).

## If anything fails

Paste back: the exact command or tap, what you saw, the Diagnostics screen contents (Settings > Monitoring diagnostics), and for a backend failure the uvicorn terminal output. Do not approve the next phase until the Part A tests above pass.
