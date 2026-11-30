# Competition Submission — Agents of Change Buildathon

## Project

**PrivacyLens AI** — a proactive Android privacy guardian agent.

**Tagline:** *See what your apps can access, check what their policies actually say, and get evidence-based advice before you tap "Allow".*

**Repository:** https://github.com/kashaffatima2405/PrivacyLens-AI

**Submission deadline:** November 30, 2026, 8:00 AM Pakistan time.

## Problem statement

Android apps ask for camera, microphone, location, contacts, and files — and most people tap "Allow" without understanding what they just granted. The privacy policy that should explain it is a wall of legal text nobody reads, and there is no easy way to check whether the policy even mentions the permissions the app actually holds. The result: people grant sensitive access blindly, and the apps that over-collect data are never challenged.

## Proposed solution

PrivacyLens AI watches for new apps, asks before looking at anything, inspects the real permissions, finds the app's real policy, compares the two, and explains the result in plain language — with a deterministic score and an AI assessment that must cite its evidence. It is proactive (it comes to you when an app is installed), agentic (it plans, searches, verifies, and adapts), and honest (missing evidence stays unknown, never a confirmed mismatch).

## Target audience

Ordinary Android users who are not technical. Secondary: students and developers learning consent-based agents, on-device ML, and evidence-grounded AI.

## Agentic AI innovation

Most "AI privacy apps" are a single prompt to a chatbot. PrivacyLens AI runs a **12-stage agentic workflow** that plans an investigation, discovers official sources, ranks candidate documents, rejects documents that belong to someone else, verifies developer identity, compares permissions with the policy, computes a deterministic score, calls Gemini, and then **validates the AI's findings against the evidence** — downgrading or discarding anything it cannot prove. When the first source fails, it tries the next candidate, then the developer's website. When evidence is thin, it asks the user for more instead of guessing. The agent's progress screen and its final report are built from the same data, so they cannot disagree.

## Key features

- Real app inventory from Android PackageManager (422 apps detected on the test device).
- Consent-based permission scanning with plain-language categories.
- New-app detection with heads-up banner, **Check this app** / **Not now**, automatic list refresh, and no repeated prompts.
- Autonomous policy discovery with ranked links, platform-document rejection, and verified / partial / unverified / irrelevant / unavailable statuses.
- Deterministic 0–100 privacy exposure score, category-aggregated, with evidence completeness.
- 12-stage agentic assessment with Gemini (official `google-genai` SDK), validated findings, and local analysis when Gemini is unavailable.
- Screenshot / image / PDF scanner with on-device ML Kit OCR and a separate Gemini consent.
- Privacy-first: stateless backend, no database, no tracking, backend-only Gemini key, SSRF-safe fetching, rate limiting.

## Technology stack

Flutter 3.47.2 / Dart 3.13.2 · Kotlin · FastAPI / Python 3.12 · Google Gemini API (`google-genai` 1.52.0) · ML Kit text recognition 16.0.1 · Docker.

## Demo instructions

1. Start the backend on the laptop (`uvicorn app.main:app --host 0.0.0.0 --port 8000`) and set the phone's backend address in Settings.
2. Install the release APK on the Samsung SM-A065F.
3. Run the 2-minute demo script below.

## Two-minute demo script

*(~120 seconds. Rehearse once. Speak plainly; let the phone do the showing.)*

| Time | What to say | What to show |
| --- | --- | --- |
| 0:00–0:10 | "Every app on your phone asks for camera, microphone, location. Most of us tap Allow without knowing what that means — and the privacy policy is a wall of legal text nobody reads." | Home screen of PrivacyLens — the Privacy Command Center. |
| 0:10–0:24 | "PrivacyLens watches for new apps. Watch what happens when I install one." | Install a small app (e.g. a calculator). The heads-up banner appears on screen: app name, **Check this app** / **Not now**. |
| 0:24–0:36 | "It never scans without asking. I tap Check this app, and it asks in plain language." | Tap **Check this app**. The consent dialog appears. Tap **Yes, scan this app**. |
| 0:36–0:48 | "These are the real permissions — and this is the X-Ray: what the app can actually reach, node by node." | Permission report, then **Privacy X-Ray** — tap the Camera node for its meaning, status, and evidence. |
| 0:48–1:00 | "One number: the privacy exposure score. It's calculated from the permissions, not guessed — and it tells me how complete the evidence is." | Circular 0–100 gauge, Red/Orange/Green/Grey sections. |
| 1:00–1:14 | "Now the agent checks the app's own policy — finds it, reads it, and checks whether the policy actually mentions these permissions." | Tap **Run full AI assessment**. The animated lens and the 9 visual stages run. |
| 1:14–1:26 | "Gemini's findings — and every one of them has to cite the evidence, or it gets thrown out. If the policy is missing, it says unknown, not guilty." | Gemini findings with evidence quotes and verification status. |
| 1:26–1:38 | "And this is the Radar — every app I've checked, on rings by exposure. Critical in the middle. Tap one, and its report opens." | Privacy Radar: nodes on the rings, filter by level, tap a node. |
| 1:38–1:48 | "Every app gets a Passport — and when I fix a permission and re-scan, it shows me the before and after." | Privacy Passport card; Transformation strip (Before → After). |
| 1:48–1:56 | "And the scanner: take a screenshot of any policy, read it on the device, and ask the AI about it — only if you say yes." | Scanner Studio: pick a screenshot, OCR text appears, local findings. |
| 1:56–2:00 | "And it speaks. In English — or in Urdu. Meet Lens." | Tap **Listen**, then **Listen in Urdu**. Lens speaks the summary. "Everything it did, it asked first. The backend stores nothing, and the AI key never leaves the server. That's PrivacyLens AI." |

**If something goes wrong live:** say what happened plainly ("the backend isn't reachable — the phone needs the laptop's Wi-Fi address"), fix it from the checklist, and continue. A demo that recovers honestly beats a demo that pretends.

## Testing summary (honest)

- Automated: **Flutter 152 passed, backend 92 passed, total 244**; `flutter analyze` 0 errors / 0 warnings / 1 info; `pip check` clean.
- Physical device (Samsung SM-A065F, Android 16, API 36): Phase 4 verified — inventory, permission scanning, dashboard, 12-stage workflow, live Gemini assessment. See `docs/TEST_RESULTS.md`.
- Not claimed: APK build on this machine, live deployment, Play Store listing.

## Limitations (short version)

- Kotlin/APK build not run on this machine (no Android SDK here) — build on the laptop first.
- Heads-up banners and background events are limited by Android when the app is force-stopped or the channel is lowered.
- Data Safety is only partly readable from the static Play page.
- Screen capture (MediaProjection) is not implemented; screenshots are the supported path.
- Gemini needs a key and internet; local analysis always works without it.

Full list: `docs/LIMITATIONS.md`.
