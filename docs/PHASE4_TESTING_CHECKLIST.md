# Phase 4 testing checklist — run on your laptop + SM-A065F

Record the actual result for each line. Do not mark a line passed unless you saw it happen.

## Setup (do first)

- [ ] Java 21 is active in this PowerShell window: `$env:JAVA_HOME="C:\Program Files\Java\jdk-21"` then `java -version` shows 21.
- [ ] Uninstalled the Phase 3 app from the phone first, then installed this Phase 4 build fresh (`flutter run`).
- [ ] Backend: `cd D:\PrivacyLens\privacylens\backend`, created `.venv` with `py -3.12`, `pip install -r requirements-dev.txt`, `python -m pytest tests -v` → record the result: ___ passed, ___ failed.
- [ ] Backend server started WITHOUT a key first: `uvicorn app.main:app --host 0.0.0.0 --port 8000` → `GET /health` says gemini "not configured". Record: ___.
- [ ] (Optional, only if you want Gemini) Copy `backend\.env.example` to `backend\.env`, put your key in it (never paste the key in chat), restart uvicorn → `GET /health` says gemini "configured". Record: ___.

## Phase 1–3 regression (must still pass)

- [ ] `flutter analyze` → ___ errors, ___ warnings, ___ info lint(s).
- [ ] `flutter test` → ___ / 74 passed.
- [ ] Home shows real counts; Apps tab filters and search work.
- [ ] Consent dialog → permission screen works; **Open this app in Android settings** works.
- [ ] Policy discovery (Find Privacy Policy and Terms) still works with consent.
- [ ] Monitoring on/off, diagnostics, and "Check now" still work.

## Heads-up notifications (Part 2)

- [ ] Install a small app while using the phone (PrivacyLens open or in background). A **banner appears on the screen** (not only in the notification panel) with the app name and "Check this app" / "Not now". Record: banner appeared? ___ How long after install? ___.
- [ ] Tap **Check this app** → consent dialog opens for that exact app. Tap **Not now** in the dialog → nothing is scanned, and the same app is never prompted again (install it again later / reopen the app — no new prompt). Record: ___.
- [ ] Tap **Not now** on the notification itself → notification disappears, nothing is scanned, no re-prompt. Record: ___.
- [ ] Settings > Alert banners shows "Banners on". Record the exact text: ___.
- [ ] (If banners are off) Settings > Alert banners shows guidance and **Open notification settings** opens Android's channel settings. Record: ___.

## Automatic refresh (Part 3)

- [ ] With PrivacyLens open on the Apps tab, install a small app → it appears in the list **without** pulling to refresh or reopening. Record how long it took: ___.
- [ ] Uninstall an app while PrivacyLens is open → it disappears from the list automatically. Record: ___.
- [ ] Home counters (total / your apps / system apps) update after the install. Record: ___.
- [ ] Close PrivacyLens, install an app, reopen it → the new app is in the list (resume check). Record: ___.

## Permission report redesign (Part 4)

- [ ] Open an app's permission screen. It shows: total asked for, currently allowed, not allowed, needs your approval (runtime), allowed automatically by Android, managed by Android itself, sensitive allowed. Record the numbers for one app: total ___ / allowed ___ / not allowed ___ / runtime ___ / auto ___ / system ___ / sensitive ___.
- [ ] The screen states PrivacyLens **cannot tell who turned a permission on** (grant-origin disclaimer). Record: seen? ___.
- [ ] Permissions are grouped by category (Camera, Location, etc.) with plain explanations; exact Android names are only inside Advanced details. Record: ___.

## Risk dashboard (Part 5)

- [ ] Tap **View privacy report** → circular score 0–100, risk level (Low/Moderate/High/Critical), and Red / Orange / Green / Grey sections. Record for one app: score ___ / level ___ / red ___ / orange ___ / green ___ / grey ___.
- [ ] Tap a permission card → it explains what the app can access, why it is sensitive, whether it is allowed, whether the policy explains it, and what you can do. Record: ___.
- [ ] The dashboard says the score is **not** a chance of being hacked. Record: seen? ___.
- [ ] An app with no policy found shows its allowed sensitive access as **Unknown (grey)**, not as safe. Record: ___.

## Gemini AI + agentic workflow (Parts 6–8)

- [ ] From the permission screen, tap **Run full AI assessment** → the AI consent dialog appears, listing exactly what would be sent to Google and what is never sent. Record: ___.
- [ ] Choose **Local analysis only** → the assessment runs, shows the 8 stages, and the result says Gemini was not run because you did not approve it. Record: ___.
- [ ] Choose **Yes, use Gemini AI** (only if the backend has a key) → the 8 stages run with real statuses, and the result shows Gemini findings labelled as Gemini AI, each with evidence. Record the AI status shown: ___.
- [ ] With no key on the backend, choosing **Yes, use Gemini AI** still completes the assessment with the local score and findings, and says Gemini is not set up — no crash, no fake AI findings. Record: ___.
- [ ] The 8 stages (inspect → sensitive → discover → retrieve → compare → score → findings → recommendations) each show done/failed with a note — no step pretends to work when it failed. Record any stage that showed failed and why: ___.
- [ ] Recommendations include "Review location access" (if location is allowed) and "Open Android application permission settings". Tapping a recommendation opens Android settings (never changes a permission itself). Record: ___.

## If anything fails

Paste back: the exact command or tap, what you saw, the Settings > Monitoring diagnostics screen (last check, last new app, alert banners, notification error), and for a backend failure the uvicorn terminal output. Do not approve the next phase until the Part 2 and Part 3 tests above pass.
