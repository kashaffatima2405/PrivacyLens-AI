# PrivacyLens AI

<img src="mobile/assets/brand/logo.png" width="120" alt="PrivacyLens AI logo — shield, lens aperture and padlock in a cyan-to-violet gradient">

**See the Risk. Hear the Truth. Stay in Control.**

**A proactive Android privacy guardian — see what your apps can access, check what their policies actually say, and get evidence-based advice before you tap "Allow".**

**Premium Competition Edition (0.7.0+7)** — a full product redesign on the same working core: original branding, a Privacy Command Center home, Privacy Radar, Privacy X-Ray, Privacy Passport, the Lens AI assistant, Privacy Transformation (before/after), one centralized voice controller with natural Pakistani Urdu, and full English/Urdu UI with right-to-left support. See `docs/BRAND.md` and `docs/CHANGELOG.md`. The six visual reference images for this edition were not received in the chat, so the design follows the brief's detailed written specification — see `docs/LIMITATIONS.md`.

Built for the Agents of Change Buildathon. Flutter · Dart · Kotlin · FastAPI · Python 3.12 · Google Gemini AI (official `google-genai` SDK).

---

## The problem

Every app on your phone asks for permissions — camera, microphone, location, contacts, files. Most people tap "Allow" without knowing what the app can actually do, and the privacy policy that is supposed to explain it is a wall of legal text nobody reads. When an app *does* ask for something sensitive, there is no easy way to check whether its own policy even mentions it.

PrivacyLens AI makes that check for you, on your phone, in plain language — and it asks your permission before it looks at anything.

## The solution

PrivacyLens AI is a proactive privacy guardian for Android:

- **Real app inventory** — lists every installed app with its real icon, name, and system/user split, from Android's PackageManager. Nothing hardcoded.
- **Consent-based permission scanning** — every scan starts with a plain-language consent dialog. Nothing is inspected without your approval.
- **New-app detection** — when you install an app, a heads-up banner appears with **Check this app** / **Not now**. The app list refreshes automatically. No foreground service, no accessibility tricks, no battery drain.
- **Autonomous policy discovery** — after consent, an agent finds the app's official Play Store listing, ranks candidate policy links, rejects platform documents that belong to someone else, and reads the real Privacy Policy, Terms, and Data Safety section.
- **Deterministic privacy exposure score** — a 0–100 score from granted permissions only, weighted by category and aggregated by capability, with Low / Moderate / High / Critical levels and an evidence-completeness indicator. It is **not** a probability of hacking or theft.
- **Agentic AI assessment** — a 12-stage workflow (identify → inspect → plan → discover → verify → compare → score → Gemini findings → validate → recommend) that adapts when a source fails, shows real progress, and validates every AI finding against the evidence before showing it.
- **Document & screenshot scanner** — pick a screenshot, image, or PDF; text is read on the device (ML Kit OCR); review and edit it, then optionally analyse it with Gemini under a separate consent.
- **Visual-first results (Phase 8)** — a big score ring, one-line verdicts, category chips with ON/OFF pills, and an "AI says" card. Long explanations live behind "View details" — the default view is a glance, not a paragraph.
- **Bilingual explanations (Phase 8)** — summaries, verdicts, and voice output in English, Urdu (Urdu script), or Roman Urdu. Gemini can also answer in the same language. The setting is in Settings > Language & voice.
- **Voice output (Phase 8)** — Listen buttons on result screens speak a concise summary in English or Urdu, using on-device Android text-to-speech. Voice commands ("Scan this app", "Explain in Urdu", "Open scanner", "Read summary") are a clearly-labelled beta: they use Android speech recognition on the phone and say so when unavailable.
- **Insights tab (Phase 8)** — the privacy picture across every app you checked: average exposure, Low/Moderate/High/Critical distribution, most common access, and what is still unknown. History is stored only on the phone and can be cleared.
- **Premium Edition (0.7.0)** — original logo (lens aperture + shield + padlock) on the launcher, splash, header, assistant, and notifications; midnight-navy design system with cyan–violet gradients and a light lavender theme; floating navigation with a central glowing **Scan** button; **Privacy Radar** (scanned apps as nodes on exposure rings); **Privacy X-Ray** (phone silhouette with permission-category nodes); **Privacy Passport** (a card per app, exportable as a reviewed image); **Lens**, the AI guardian, with named-app voice commands ("Scan Snapchat", "Check WhatsApp"); **Privacy Transformation** (before/after exposure when you revoke a permission and re-scan); **one VoiceController** for all speech (real Pause/Resume, Stop everywhere, no overlap); **natural Pakistani Urdu** via on-device `ur-PK` TTS with an honest Roman-Urdu fallback (see `docs/URDU_VOICE.md`); **English/Urdu UI** with right-to-left layouts; **Scanner Studio** (Screenshot / PDF / URL / Paste Text).
- **Privacy-first by design** — the backend is stateless, stores nothing, never receives your installed-app list, and the Gemini key lives only in the backend environment.

## Who it is for

Ordinary Android users who are not technical — the whole interface is written in plain language, with technical details kept behind expandable sections. It is also a working example for students and developers of consent-based agents, on-device ML, and evidence-grounded AI.

## Key features

| Area | What it does |
| --- | --- |
| App inventory | Real PackageManager data, user/system/all filters, search, lazy icons, refresh |
| Permission scanning | Real granted/requested state, plain-language groups, Advanced details, "Open in Android settings" |
| Monitoring | Install/update/remove detection, heads-up banner, resume + 15-minute fallback checks, diagnostics, no repeated prompts after a decision |
| Policy discovery | Ranked candidate links, platform-document rejection, developer-website fallback, verified / partial / unverified / irrelevant / unavailable statuses |
| Risk dashboard | Circular 0–100 gauge, Red/Orange/Green/Grey sections, per-permission facts, evidence completeness |
| Agentic assessment | 12 real stages, deterministic score, Gemini findings validated against evidence, local analysis always available |
| Scanner | Image + PDF on-device OCR, URL / pasted-text check, separate Gemini consent, local scan history with clear-history |
| Bilingual + voice | Explanations in English / Urdu / Roman Urdu; Listen buttons (TTS) on result screens; voice commands beta (on-device speech recognition) |
| Insights | Average exposure, risk distribution, most common access, unknown-policy count — from local scan history only |
| Privacy & security | Backend-only Gemini key, SSRF-safe fetching, rate limiting, no database, no tracking, no inventory upload |

## Technology stack

- **Flutter 3.47.2 / Dart 3.13.2** — Android app, dark navy + teal UI, zero third-party Dart packages.
- **Kotlin** — PackageManager inspection, dynamic install broadcasts, WorkManager, ML Kit OCR, PdfRenderer, system file picker, on-device text-to-speech and speech recognition (Phase 8).
- **FastAPI / Python 3.12** — stateless backend: discovery, risk scoring, assessment, document analysis, Gemini client.
- **Google Gemini API** — official `google-genai` SDK 1.52.0, structured JSON output, backend only, model configurable (`GEMINI_MODEL`, default `gemini-2.5-flash`).
- **ML Kit text recognition 16.0.1** — on-device OCR, bundled model, no network.
- **Docker** — production backend image (`python:3.12-slim`).

## System architecture

```mermaid
flowchart TB
    subgraph Phone["Android phone (Samsung SM-A065F, API 36)"]
        UI["Flutter UI<br/>Home / Apps / Scanner / Settings"]
        KC["Kotlin bridge<br/>PackageManager · broadcasts<br/>WorkManager · ML Kit OCR · PdfRenderer"]
        UI --> KC
    end
    subgraph Backend["FastAPI backend (stateless, no database)"]
        D["Discovery<br/>ranked links · SSRF-safe fetch<br/>verify · Data Safety"]
        R["Risk scorer<br/>deterministic 0-100"]
        A["Assessment<br/>evidence gating · Gemini validation"]
        S["Document analysis<br/>keyword rules · Gemini"]
        RL["Rate limit<br/>60 POST/min per IP"]
    end
    UI -->|one app only, after consent| D
    UI -->|one app only, after consent| A
    UI -->|reviewed text only, after consent| S
    D --> R
    A --> R
    A -->|official google-genai SDK| G["Google Gemini API"]
    S -->|official google-genai SDK| G
    KC -.->|"install / remove events"| UI
```

> The Flutter app never sends the installed-app list. Each backend request carries one selected app (or one reviewed document), only after the user approves it. The backend stores nothing.

## Agentic workflow

```mermaid
flowchart LR
    S1["1. Identify app"] --> S2["2. Inspect permissions"]
    S2 --> S3["3. Plan investigation"]
    S3 --> S4["4. Discover official sources"]
    S4 --> S5["5. Retrieve evidence"]
    S5 --> S6["6. Verify identity & completeness"]
    S6 --> S7["7. Compare with policy"]
    S7 --> S8["8. Calculate exposure"]
    S8 --> S9["9. Gemini findings"]
    S9 --> S10["10. Validate findings"]
    S10 --> S11["11. Recommend actions"]
    S11 --> S12["12. Request more info if evidence is thin"]
    S4 -.->|"source fails: next candidate"| S4
    S6 -.->|"document irrelevant: excluded"| S7
```

Each stage shows a real status (pending / running / done / failed / skipped) and updates only when its step actually finishes. A failed source is retried with the next candidate, not faked as done. See `docs/AGENTIC_WORKFLOW.md`.

## Privacy and security design

- **Consent for everything.** Scanning, policy discovery, AI analysis, and document analysis each need their own explicit approval. The notification is the prompt — it never scans by itself.
- **Backend-only Gemini key.** `GEMINI_API_KEY` comes from the environment only. It is never in source code, the APK, the repository, logs, or API responses. `GET /health` reports only "configured" / "not configured".
- **No inventory upload.** The backend rejects any `installed_apps` field (HTTP 422). There is no database, no login, no cloud profile.
- **SSRF-safe fetching.** HTTPS only, port 443 only, no userinfo, no localhost, every resolved IP must be public (re-checked on every redirect), 10 s timeout, 2 attempts, 2 MB cap.
- **Evidence you can check.** Every document shows its source URL, verification status, and retrieval time. Unverified documents are labelled unverified; platform documents for unrelated apps are excluded as irrelevant; missing evidence stays unknown.
- **Prompt-injection resistance.** Policy and document text is untrusted data, wrapped in delimiters, with instructions to ignore commands inside it. Gemini findings must cite evidence that actually appears in the verified evidence.
- **Rate limiting.** 60 POST requests per minute per IP (configurable, `PRIVACYLENS_RATE_LIMIT_PER_MINUTE`).
- **Honest disclosure.** Data sent to Gemini is processed by Google under Google's terms — PrivacyLens does not promise absolute confidentiality for cloud AI analysis. Local analysis is always available instead.

See `docs/SECURITY_AND_PRIVACY.md`.

## Installation — Windows PowerShell, one command at a time

Tested on: Windows 11, Flutter 3.47.2 at `C:\flutter`, Android SDK at `E:\Sdk`, Java 21, Python 3.12.10, Samsung SM-A065F (Android 16, API 36).

### 0. Java 21 (do this first, in each PowerShell window)

Gradle must run with **Java 21, not Java 25**:

```powershell
$env:JAVA_HOME="C:\Program Files\Java\jdk-21"
java -version
```

`java -version` must show 21.

### 1. Backend (run this first — policy checks and AI assessment need it)

```powershell
cd E:\Projects\PrivacyLens-AI-Final\privacylens\backend
py -3.12 -m venv .venv
.\.venv\Scripts\Activate.ps1
python -m pip install --upgrade pip
pip install -r requirements-dev.txt
python -m pytest tests -v
```

Expected: **92 passed**. Then start the server:

```powershell
uvicorn app.main:app --host 127.0.0.1 --port 8000
```

For the phone to reach the backend, use your laptop's Wi-Fi address instead. Find it with `ipconfig` (look for the Wi-Fi IPv4 address), then:

```powershell
uvicorn app.main:app --host 0.0.0.0 --port 8000
```

Then in PrivacyLens go to Settings > Backend, set the address to `http://<your-Wi-Fi-IP>:8000` (your real address, not an example), tap **Save address**, then **Test connection**. It must say the backend is reachable. If Windows Firewall asks, allow Python/uvicorn on the private network. `127.0.0.1` on the phone means the phone itself — it will never reach your laptop.

**Gemini (optional):** without a key the backend still works and returns the full local analysis. To enable Gemini, copy `backend\.env.example` to `backend\.env`, put your key from Google AI Studio in `GEMINI_API_KEY`, then restart uvicorn. Never paste the key in chat or commit the `.env` file. `GET /health` will say gemini "configured".

### 2. Flutter app

Unzip to a short path with no spaces if possible, e.g. `E:\Projects\PrivacyLens-AI-Final\privacylens`.

Create `mobile\android\local.properties` from the example and check your paths:

```powershell
cd E:\Projects\PrivacyLens-AI-Final\privacylens\mobile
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
flutter build apk --release
```

The APK is at `mobile\build\app\outputs\flutter-apk\app-release.apk`. For a signed release, see `docs/DEPLOYMENT.md` (signing key setup — the key itself is never in the repo).

**First run after updating from Phase 3:** uninstall the Phase 3 app from the phone first, or `flutter run` may keep the old build. Then install fresh.

## Demo (2 minutes)

See `docs/COMPETITION_SUBMISSION.md` for the full script. In short: install a small app → the heads-up banner appears → tap **Check this app** → consent → real permissions → privacy exposure dashboard → **Run full AI assessment** → the 12 stages run → Gemini findings with evidence → recommendations → then open the Scanner tab, pick a screenshot, and analyse it.

## Testing results

Automated tests actually run on this machine (Linux VM, Flutter 3.47.2, Python 3.12.3):

- **Flutter: 152 passed, 0 failed** (118 Phase 8 baseline + 34 new Premium tests: Radar, X-Ray, Transformation, VoiceController, named-app commands, RTL, navigation). `flutter analyze`: 0 errors, 0 warnings, 1 informational lint (pre-existing).
- **Backend: 92 passed, 0 failed.** `pip check`: clean.
- **Backend: 92 passed, 0 failed.** `pip check` clean.
- **Total: 244 passed.**

Physical-device results (Samsung SM-A065F, Android 16, API 36) are in `docs/TEST_RESULTS.md` and `docs/FINAL_TESTING_CHECKLIST.md`. They cover the Phase 4 verification (app inventory, permission scanning, dashboard, 12-stage workflow, live Gemini), the Phase 7 checks (heads-up banner, auto-refresh, scanner OCR, reinstall notification), the Phase 8 checks (voice output, bilingual summaries, voice commands beta, Insights tab), and the Premium checks (launcher/splash icons, central Scan button, Radar, X-Ray, Passport export, Transformation, voice Stop/Pause, Urdu fallback, RTL). No APK build, device run, live API call, or deployment is claimed here unless it was actually run — see `docs/TEST_RESULTS.md` for exactly what was and was not run on this machine.

## Screenshots

> Real screenshots are supplied by the developer after physical-device testing. Placeholders:

- `docs/screenshots/01-home-dashboard.png` — Home dashboard with app counts and alert status.
- `docs/screenshots/02-apps-list.png` — Apps tab, user apps by default, with filters and search.
- `docs/screenshots/03-permission-report.png` — Plain-language permission report with counts.
- `docs/screenshots/04-risk-dashboard.png` — Circular 0–100 privacy exposure gauge.
- `docs/screenshots/05-headsup-notification.png` — Heads-up banner for a newly installed app.
- `docs/screenshots/06-assessment-stages.png` — 12-stage agentic workflow in progress.
- `docs/screenshots/07-gemini-findings.png` — Gemini findings with evidence citations.
- `docs/screenshots/08-scanner.png` — Scanner tab with an OCR'd screenshot and findings.

## Current limitations

- **Kotlin compilation / APK build were not run on this machine** (no Android SDK here). The Kotlin was checked by reading, by `flutter analyze`, and by tests — not by compiling. Build it on the laptop first; see `docs/FINAL_TESTING_CHECKLIST.md`.
- **Heads-up banners** need the high-importance channel and the user's Android settings to allow banners. If the user lowers the channel, PrivacyLens cannot raise it back.
- **While force-stopped**, Android delivers no install events and runs no periodic check until the app is opened again. The resume check catches it then.
- **Data Safety** is only partly readable from the static Play page (Google loads it with JavaScript). The app reports partial availability honestly.
- **Screen capture (MediaProjection) is not implemented** — it needs a foreground service and could not be made reliable in this version. Screenshots are the supported path.
- **Gemini** needs a key and internet access. Without a key, or when rate-limited, the full local analysis is still returned.
- **Play Store deployment is not the path** for this demo: `QUERY_ALL_PACKAGES` needs a Permissions Declaration Form and review takes days. Sideload the APK.

Full list: `docs/LIMITATIONS.md`.

## Future improvements

- Live screen capture with MediaProjection (foreground service, explicit system consent).
- Local scan history sync across the assessment (per-app history on the device).
- More policy sources (developer websites with JavaScript-rendered pages).
- Accessibility and language support (Urdu UI).
- Play Store submission with the Permissions Declaration Form.

## Documentation

- `docs/ARCHITECTURE.md` — layers, channels, native details.
- `docs/AGENTIC_WORKFLOW.md` — the 12-stage workflow, retries, stop conditions.
- `docs/RISK_SCORING.md` — the deterministic score, weights, aggregation, evidence completeness.
- `docs/SECURITY_AND_PRIVACY.md` — threat model, consent, secrets, Gemini data handling.
- `docs/TEST_RESULTS.md` — exact automated results and what was not run here.
- `docs/LIMITATIONS.md` — honest limits and unresolved items.
- `docs/DEPLOYMENT.md` — Docker, production backend, release APK, signing.
- `docs/FINAL_TESTING_CHECKLIST.md` — physical-device checklist with expected outputs.
- `docs/CHANGELOG.md` — phase-wise changes and commit instructions.
- `docs/COMPETITION_SUBMISSION.md` — submission content and the 2-minute demo script.
- `docs/PERFORMANCE.md`, `docs/MONITORING.md` — performance work and monitoring design.

## License

MIT — see `LICENSE` (if present in the repository).
