# Changelog — PrivacyLens AI (phase-wise)

Public GitHub history (unchanged — do not rewrite):

- **Phase 1** — commit `a06d2d4` — App inventory, permission scanning, consent workflow, minimal backend.
- **Phase 2** — commit `30bc7e6` — Redesigned dashboard (dark navy/teal), Home/Apps/Settings, user/system filters, permission categories, plain-language labels, performance work, monitoring + notifications.
- **Phase 3** — commit `ac99da3` — Monitoring fix (dynamic receiver, resume check, notify-first, diagnostics), autonomous policy discovery (SSRF-safe), manual URL/text fallback, configurable backend URL.

Phase 4 was developed and tested locally but **not yet pushed**. The changes below are delivered as one final package with separate patches so they can be committed sequentially. Do not force-push, backdate, or rewrite the public history.

## Phase 4 — Intelligent Privacy Risk Assessment, Gemini AI, UX (local, unpushed)

- Heads-up notifications (new high-importance channel, old channel deleted once).
- Decided-set: no repeated prompts after a decision; no auto consent dialog on resume.
- EventChannel auto-refresh (500 ms debounce) + resume snapshot fallback.
- Redesigned permission report (runtime / normal / system-managed / sensitive counts, unknown grant origin stated).
- Deterministic 0–100 privacy exposure dashboard (Low/Moderate/High/Critical, Red/Orange/Green/Grey).
- Backend-only Gemini via official `google-genai` 1.52.0, separate AI consent, 8-stage agentic workflow, `POST /assess`.
- Verified on the physical Samsung SM-A065F: inventory, scanning, dashboard, 8-stage workflow, live Gemini, recommendations. Flutter 74 passed, backend 52 passed, analyze 0/0/1.

**Suggested commit message:**

```
Phase 4: risk dashboard, Gemini assessment, heads-up notifications

- Deterministic 0-100 privacy exposure dashboard (Low/Moderate/High/Critical)
- Backend-only Gemini via google-genai, separate AI consent, 8-stage workflow
- Heads-up new-app channel, decided-set, EventChannel auto-refresh
- Redesigned plain-language permission report

Tests: flutter 74 passed, backend pytest 52 passed, analyze 0/0/1
Device: Samsung SM-A065F, Android 16, API 36
```

## Phase 4 corrections (P0) — final cycle

- **Gemini:** `max_output_tokens` raised to 8192 in both SDK configurations (fixes unreadable/incomplete JSON found on device); truncated-JSON salvage (only if it parses and has a findings list); bounded retries — 2 attempts for transient errors only, authentication errors never retried; diagnostics record attempts/response length/truncation/finish reason only (never prompt/key/content); document prompt wraps text in delimiters as untrusted data.
- **Policy discovery:** ranked candidate links instead of first-match (fixes the Snapchat bug where `policies.google.com/privacy` and `/terms` were returned as Snapchat's policy); platform/navigation/sign-in links rejected (score −100); Google-hosted documents allowed only for Google developers/apps; developer identity and official website extracted from the listing; search continues after a candidate fails; developer-website fallback; new status `irrelevant`; Data Safety returned as structured fields (categories, data collected/shared, encryption, deletion, tracking) labelled developer-declared.
- **Evidence filtering:** client verification flags are never trusted — the server re-fetches and verifies every document (excerpt match or verifier pass); platform documents for non-Google apps are excluded; only verified/partial documents reach the local engine or Gemini; missing evidence is unknown (grey), never a confirmed mismatch; partial evidence is incomplete, never red; user-supplied documents stay unverified and are never sent to Gemini; Gemini findings are validated against the evidence and downgraded/discarded when they cannot be proven; progress and final report use the same data.
- **Permission accuracy:** foreground-service permissions (`FOREGROUND_SERVICE_MICROPHONE/LOCATION/CAMERA`) are now a separate "Foreground service" category — they do not by themselves grant microphone/camera/location access; report shows a foreground-service row with that explanation.
- **Risk scoring:** weights aggregated by category (same capability counted once — e.g. fine+coarse location = 15, not 30); maximum total exactly 100; new `policy_complete` flag — partial policy is grey, never red; evidence-completeness indicator (verified policy 50 / partial 25, verified terms 30 / partial 15, Data Safety 20; ≥80 high, ≥40 medium, else low); findings grouped by category (one storage finding listing all permissions — fixes the triple "Storage access" duplicate).
- **Notifications:** reinstall fix — removing an app clears it from the notified/decided sets, so a reinstall can notify again.

**Suggested commit message:**

```
Phase 4 corrections: trustworthy discovery and evidence

- Ranked policy links; reject platform docs for unrelated apps (Snapchat bug)
- Server-side document verification; unverified docs excluded from findings
- Missing evidence is unknown, partial is incomplete, never a confirmed mismatch
- Foreground-service permissions separated from runtime data access
- Category-aggregated scoring (max 100), evidence completeness, grouped findings
- Gemini max_output_tokens 8192, truncated-JSON salvage, no auth retries
- Reinstall can notify again (notified/decided sets cleared on removal)

Tests: flutter 89 passed, backend pytest 84 passed (with Phase 5/6 additions)
```

## Phase 5 — Privacy Document and Screen Scanner

- New **Scanner** tab (Home / Apps / Scanner / Settings).
- Image/screenshot picker via the system picker (no storage permission) + on-device ML Kit OCR (bundled Latin model, offline).
- PDF scanner via `PdfRenderer` at 2× (max 2048 px) + ML Kit per page, max 20 pages; encrypted/unreadable PDFs fail honestly.
- URL and pasted-text scanner reusing the secure fetcher and verification.
- Editable text review with character count; local keyword findings; Gemini analysis only with a separate three-choice consent; response reports `transmitted_chars`.
- `POST /analyze-document` (consent required, 20,000-char limit, deterministic local findings, Gemini findings must quote the text, `confirmed` downgraded to `potential`).
- Local scan history (SharedPreferences, max 50, clearable). No backend database.
- **Live screen capture (MediaProjection) is NOT implemented** — documented as a limitation, never faked.

**Suggested commit message:**

```
Phase 5: document and screenshot scanner

- Scanner tab: image/PDF pick via system picker, on-device ML Kit OCR
- PDF via PdfRenderer (max 20 pages), URL/pasted-text scanner
- Editable text review, separate Gemini consent, local scan history
- POST /analyze-document with consent, 20k char limit, quoted evidence
- MediaProjection screen capture NOT implemented (documented limitation)

Tests: flutter 89 passed, backend pytest 84 passed
```

## Phase 6 — Testing and hardening

- Regression tests for every P0 fix: discovery ranking (Snapchat case), continuing after verification failure, incorrect document identity, unverified documents excluded, missing policy = unknown, partial coverage, untrusted client flags, progress/report consistency, duplicate storage findings, foreground-service distinction, deterministic score consistency, Gemini truncated/malformed responses, evidence citation validation, OCR consent, PDF/image size limits, notification decisions, auto-refresh, network errors/timeouts, SSRF restrictions, secret handling.
- Rate limiting on POST `/discover`, `/assess`, `/analyze-document` (60/min per IP, `PRIVACYLENS_RATE_LIMIT_PER_MINUTE`, 429 + `Retry-After: 60`).
- Production backend URL via `--dart-define=PRIVACYLENS_BACKEND_URL=...` (Settings URL still wins unless it is the `127.0.0.1` default).
- UI polish: compact dashboard cards, evidence card on the assessment screen, Data Safety chips, foreground-service row in the permission report, scrollable consent dialogs.
- **Final automated results on this machine: Flutter 89 passed, backend pytest 84 passed, total 173; `flutter analyze` 0 errors / 0 warnings / 1 informational lint (pre-existing); `pip check` clean.**
- Not tested here: Kotlin compilation / APK build (no Android SDK on this machine), real-device heads-up/auto-refresh/scanner runs, live Gemini from this machine, live Play discovery, deployment.

**Suggested commit message:**

```
Phase 6: regression tests and hardening

- Regression tests for discovery ranking, evidence gating, scoring,
  foreground-service distinction, Gemini truncation, SSRF, rate limiting
- In-memory per-IP rate limit on POST endpoints (60/min, 429 + Retry-After)
- Production backend URL via dart-define; UI polish and evidence display

Tests: flutter 89 passed, backend pytest 84 passed, analyze 0/0/1
```

## Phase 7 — Deployment preparation and documentation

- `backend/Dockerfile` (Python 3.12-slim) + `backend/.dockerignore`; production requirements are `backend/requirements.txt`.
- `docs/DEPLOYMENT.md` — Docker, free-host options (Render/Railway/Fly.io), environment variables, health/smoke checks, release APK (unsigned + signed), Play Store note. **No deployment URL exists yet — none is claimed.**
- Competition README (this file) with architecture and workflow diagrams, honest test results, and screenshot placeholders.
- `docs/ARCHITECTURE.md`, `docs/AGENTIC_WORKFLOW.md`, `docs/RISK_SCORING.md`, `docs/SECURITY_AND_PRIVACY.md`, `docs/TEST_RESULTS.md`, `docs/LIMITATIONS.md`, `docs/DEPLOYMENT.md`, `docs/FINAL_TESTING_CHECKLIST.md`, `docs/COMPETITION_SUBMISSION.md` (with the 2-minute demo script), `docs/CHANGELOG.md` (this file).
- Version `0.5.0+5` (Flutter) / `0.5.0-final` (backend).

**Suggested commit message:**

```
Phase 7: deployment preparation and submission docs

- Dockerfile + .dockerignore for the stateless FastAPI backend
- docs/DEPLOYMENT.md (Docker, free hosts, release APK, signing)
- Competition README, architecture/workflow/security docs,
  final testing checklist, changelog, demo script
- Version 0.5.0+5 / backend 0.5.0-final

Tests: flutter 89 passed, backend pytest 84 passed, analyze 0/0/1
```

## Phase 8 — Final UI/UX redesign, bilingual voice assistant, deployment prep (local, unpushed)

- **Visual-first UI:** Home rebuilt as a dashboard (AI assistant card, privacy overview ring, stat cards, quick actions, recent scans, value cards). New **Insights** tab (average exposure, risk distribution bars, most common access, unknown-policy count) from local scan history only. Assessment result rebuilt: big score ring + one-line verdict, Listen buttons, "AI says" card, key concerns as compact cards, what's-okay collapsed, large action buttons, evidence behind "View details". Permission report uses a 2x2 stat grid + chips with the explanations behind "What do these numbers mean?". Scanner tab uses two big option cards. Navigation is now Home / Apps / Scanner / Insights / Settings.
- **Bilingual (EN / Urdu / Roman Urdu):** Settings > Language & voice picks the explanation language. Summaries, verdicts, category names, and voice output are localized (easy Urdu in Urdu script; Roman Urdu as fallback). Gemini answers in the same language via a new optional `language` field on `POST /assess` and `POST /analyze-document` ("en" | "ur" | "ur-roman", default "en"). App menus stay in English.
- **Voice output:** Listen buttons on Home, assessment, risk dashboard, and scanner results speak a concise summary via on-device Android TTS (`VoicePlugin.kt`, no new Dart dependency). Urdu needs an installed Urdu voice; when it is missing the app falls back to Roman Urdu with the English voice and says so. Settings has a "Test voice in this language" button.
- **Voice commands (beta, off by default):** mic button on Home opens a bottom sheet; Android SpeechRecognizer listens once, the command is matched locally ("Scan this app", "Explain in Urdu", "Explain in English", "Open scanner", "Read summary", plus Insights/Home). `RECORD_AUDIO` is declared in the manifest and asked at listen time only. When recognition is unavailable the sheet says so honestly.
- **Deployment:** `render.yaml` (Render Blueprint, Docker, free tier) added; `docs/DEPLOYMENT.md` updated with Render steps and the free-tier sleep note. No deployment has been run — no URL exists.
- **Preserved:** all Phase 1–7 features, tests, and protections (consent flows, SSRF-safe discovery, evidence verification, rate limiting, decided-set, reinstall fix). No new Dart dependencies; no new permissions except `RECORD_AUDIO` (voice commands beta, runtime-asked).
- Version `0.6.0+6` (Flutter) / `0.6.0-phase8` (backend).

**Suggested commit message:**

```
Phase 8: visual-first UI, bilingual voice assistant, deployment prep

- Home dashboard + Insights tab (local scan history only)
- Bilingual explanations: English / Urdu / Roman Urdu, incl. Gemini
  language field on /assess and /analyze-document
- Voice output (on-device TTS, VoicePlugin.kt) + voice commands beta
  (SpeechRecognizer, RECORD_AUDIO, off by default)
- Visual-first assessment + permission report, Scanner option cards
- render.yaml (Render Blueprint) + DEPLOYMENT.md update

Tests: flutter 118 passed, backend pytest 92 passed, analyze 0/0/1
Device: not yet run on SM-A065F — see FINAL_TESTING_CHECKLIST.md §10
```

## Premium Edition — original branding, command-center UI, Radar/X-Ray/Passport, Lens, VoiceController, natural Urdu (local, unpushed)

- **Brand:** original logo (lens aperture + shield + padlock, cyan→turquoise→violet on midnight) as PNG/SVG assets, launcher + adaptive icons, splash, notification icon, in-app `LogoPainter`; tagline "See the Risk. Hear the Truth. Stay in Control." Design tokens in `docs/BRAND.md`; light lavender theme (Settings > Language and Appearance).
- **Navigation:** floating glass bar, Home / Apps / **Scan** (central glowing button) / Insights / Settings; Lens FAB on all tabs; 900 ms branded splash; RTL layout when the UI language is Urdu.
- **Home:** Privacy Command Center — logo header, language switch, monitoring status, animated shield hero, overview from real scans, Start Privacy Scan, 3 stat cards, 4 quick actions (Radar, Scan Document, Ask Lens, Privacy Report), recent scans with real icons, honest empty state.
- **Privacy Radar:** scanned apps as icon nodes on Low/Moderate/High/Critical rings (real scores only), level filters, list alternative, unscanned section kept separate, 60-node cap with overflow count.
- **Privacy X-Ray:** phone silhouette with 11 permission-category nodes (Allowed/Denied/Mixed/Unknown/Not requested), detail sheet with meaning/status/evidence/action/Open in Android Settings; foreground-service capabilities kept separate from data access.
- **Privacy Passport:** per-app card (score, sensitive access, policy status, evidence completeness, last scan, action), expandable evidence, Before/After transformation strip, export as PNG only after a review dialog (`saveImage` to Pictures/PrivacyLens).
- **Lens assistant:** robot avatar with Idle/Listening/Thinking/Investigating/Speaking/Completed/Error states; panel with mic, text input, language chips, Listen/Stop; named-app commands ("Scan Snapchat", "Check WhatsApp") resolved against real installed apps with a chooser on multiple matches; scan/cloud consent still required; never listens automatically.
- **Live investigation:** visual 9-stage view over the existing 12 internal stages, real progress, expandable technical details, Cancel (no fake partial result).
- **Voice (P0/P1):** one `VoiceController` for the whole app — sentence-by-sentence playback, real Pause/Resume, Stop from anywhere (player bar above the nav), Voice OFF stops everything, no overlap, language change cancels speech, backgrounding stops playback. Native `speakAndWait` (utterance callbacks), `setSpeechRate`, `openTtsSettings`, `saveImage`. Urdu summaries rewritten in conversational Pakistani Urdu; `ur-PK` on-device voice with honest Roman-Urdu fallback; cloud neural TTS evaluated in writing and NOT integrated — see `docs/URDU_VOICE.md`.
- **Scanner Studio:** four premium cards (Screenshot/Image, PDF, URL, Paste Text), Lens animation during real processing, risk-category chips on results, Listen via the shared controller, next-action line; screen-capture card still honestly says not available.
- **Insights:** exposure doughnut, distribution bars, top categories, apps needing review, policy verification bars, per-day exposure trend, recent improvements — all from local scan history, deduped to latest per app.
- **Settings:** reorganized into Language and Appearance / Voice and Assistant / Monitoring / Privacy and Data / Advanced (backend), About with the logo.
- **Fixes found by the new tests:** `_extractAppQuery` no longer eats "WhatsApp" (whole-word removal); rich parser no longer turns "Open document scanner" into a scan; central Scan button no longer overflows the nav bar (52 px circle).
- **Preserved:** all Phase 1–8 features, protections, and the Render/Docker deployment config. Scan history now keeps re-scans (cap 50) so Transformation can compare before/after. No new Dart dependencies.
- Version `0.7.0+7` (Flutter) / `0.7.0-premium` (backend, phase "9").

**Suggested commit message:**

```
Premium Edition: original branding, Radar/X-Ray/Passport, Lens, VoiceController, natural Urdu

- Logo + design tokens + light lavender theme (docs/BRAND.md)
- Floating nav with central Scan, Lens FAB + panel, branded splash
- Privacy Radar, Privacy X-Ray, Privacy Passport + export,
  Privacy Transformation (before/after), Scanner Studio
- One VoiceController (real Pause/Resume, Stop everywhere),
  conversational Pakistani Urdu, ur-PK TTS, docs/URDU_VOICE.md
- English/Urdu UI with RTL, reorganized Settings, Insights charts

Tests: flutter 152 passed, backend pytest 92 passed, analyze 0/0/1
Device: not yet run on SM-A065F — see FINAL_TESTING_CHECKLIST.md §11
```

## How to commit sequentially (on the laptop)


The final package includes patch files under `patches/` (generated from snapshots — see below). The snapshots were taken at three points, so the patches are:

- `phase-4-corrections.patch` — Phase 4 project → Phase 4 corrections snapshot.
- `phase-5-6-scanner-testing.patch` — corrections snapshot → Phase 5 snapshot. This one contains both the Phase 5 scanner and the Phase 6 tests/hardening code, because both landed before that snapshot was taken. Commit it in two steps if you want them separate: apply the patch, then commit the scanner files first and the test/hardening files second (see the file lists in the Phase 5 and Phase 6 sections above).
- `phase-7-deployment-docs.patch` — Phase 5 snapshot → final project (Dockerfile + documentation only).
- `phase-8-polish.patch` — final project (Phase 7) → Phase 8 project. Apply last, after the Phase 7 patch.
- `premium-edition.patch` — Phase 8 project → Premium Edition project. Apply after the Phase 8 patch.

Apply them in order, one at a time, and commit after each:

```powershell
cd E:\Projects\PrivacyLens-AI-Final\privacylens
git checkout -b final-cycle
git apply patches/phase-4-corrections.patch
git add -A
git commit -m "Phase 4 corrections: trustworthy discovery and evidence"
git apply patches/phase-5-6-scanner-testing.patch
git add -A
git commit -m "Phase 5: document and screenshot scanner"
git apply patches/phase-7-deployment-docs.patch
git add -A
git commit -m "Phase 7: deployment preparation and submission docs"
git apply patches/phase-8-polish.patch
git add -A
git commit -m "Phase 8: visual-first UI, bilingual voice assistant, deployment prep"
git apply patches/premium-edition.patch
git add -A
git commit -m "Premium Edition: original branding, Radar/X-Ray/Passport, Lens, VoiceController, natural Urdu"
git push origin final-cycle
```

Then open a pull request (or merge) into the main branch. Do not push directly to main, and do not rewrite the Phase 1–3 commits.

**If a patch does not apply cleanly** (because the local Phase 4 files differ from the snapshot used to generate it), do not force it — copy the changed files from the final ZIP instead, check `git status`, and commit the result with the same message.

## Version history

| Version | Date | Notes |
| --- | --- | --- |
| 0.1.0+1 | 2026-11-28 | Phase 1: inventory, scanning, consent, minimal backend. |
| 0.2.0+2 | 2026-11-28 | Phase 2: dashboard redesign, filters, categories, monitoring. |
| 0.3.0+3 | 2026-11-28 | Phase 3: monitoring fix, policy discovery, manual fallback. |
| 0.4.0+4 | 2026-11-29 | Phase 4: risk dashboard, Gemini, heads-up, 8-stage workflow. |
| 0.5.0+5 | 2026-11-29 | Final: Phase 4 corrections, Phase 5 scanner, Phase 6 tests/hardening, Phase 7 deployment/docs. Backend `0.5.0-final`. |
| 0.6.0+6 | 2026-11-30 | Phase 8: visual-first UI, Insights tab, bilingual (EN/Urdu/Roman Urdu), voice output + voice commands beta, render.yaml. Backend `0.6.0-phase8`. |
| 0.7.0+7 | 2026-11-30 | Premium Edition: original branding, Radar/X-Ray/Passport, Lens assistant, VoiceController, natural Pakistani Urdu, English/Urdu UI with RTL, Scanner Studio. Backend `0.7.0-premium`. |
