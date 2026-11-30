# Security and Privacy — PrivacyLens AI

PrivacyLens AI is a privacy tool. It has to be trustworthy about its own behaviour, or the whole project is pointless. This document states what it does, what it does not do, and what it cannot promise.

## Threat model (plain version)

- **The apps you scan** are untrusted: their policies may be missing, misleading, or hosted somewhere unexpected. The agent treats every policy document as untrusted data and verifies who it belongs to.
- **The network** is untrusted: policy links could redirect to private addresses or huge files. Fetching is SSRF-safe (see below).
- **The AI provider (Google Gemini)** is a third party: anything sent to it is processed by Google. PrivacyLens does not promise that data sent to Gemini stays private. It only promises to ask first, to send as little as possible, and to tell you what was sent.
- **The backend** is stateless and stores nothing, so there is no database to leak. The risk is a misconfigured key or a log that captures too much — both are guarded against.
- **The phone** is the user's own device. The app only reads what Android's PackageManager reports about installed apps, and only after consent.

## Consent

| Action | Consent | What happens without it |
| --- | --- | --- |
| Permission scan | Scan consent dialog (plain language) | Nothing is inspected |
| Policy discovery | Same dialog (discovery is part of the scan) | No backend request |
| Gemini assessment | Separate AI consent dialog ("Yes, use Gemini AI" / "Local analysis only") | Local analysis only; nothing sent to Gemini |
| Document analysis | Document consent dialog, then a separate AI consent for Gemini | Local keyword findings only |
| Screenshot/PDF OCR | User picks the file in the system picker | No file is read |
| New-app notification | Tapping **Check this app** (or the app's own scan button) | Notification is dismissed, nothing scanned |

No scan ever starts from a notification alone. Answering "Not now" records a decision so the app is never prompted about again.

## Secrets

- `GEMINI_API_KEY` comes from the backend environment only. It is never in source code, the APK, the repository, logs, or API responses. `.env` is git-ignored; only `.env.example` (with an empty value) is committed.
- `GET /health` reports only `"configured"` / `"not configured"` — never the key, never a prefix.
- The Gemini client logs only diagnostics: attempt count, response length, whether the JSON was truncated, finish reason. Never the prompt, the key, or document content.
- No other secrets exist in the project. There are no signing keys, no analytics keys, no third-party SDK keys.

## What is sent where

| Destination | Sent | When |
| --- | --- | --- |
| Backend `/discover` | One app's package name + app name + developer name | Only after scan consent |
| Backend `/assess` | One app's permission metadata + **verified** policy/terms excerpts only | Only after scan consent + AI consent (for the Gemini part) |
| Backend `/analyze-document` | Reviewed, possibly edited document text (max 20,000 chars) | Only after document consent (+ AI consent for Gemini) |
| Google Gemini | Verified evidence excerpts + permission summary, or reviewed document text | Only after AI consent, via the backend |
| Google Play Store | Nothing personal — a public listing fetch from the backend | During discovery, after consent |
| Nowhere | The installed-app list, contacts, messages, files, passwords, location | Never |

The backend **rejects** any request containing an `installed_apps` field (HTTP 422). It stores nothing: no database, no files, no logs of document content.

## SSRF-safe fetching

Policy documents are fetched by the backend, never by the app directly:

- HTTPS only, port 443 only, no userinfo in the URL, no localhost.
- The hostname is resolved with DNS, and **every** resolved IP must be public (private, loopback, link-local, and reserved ranges are rejected). This is re-checked on every redirect, so a DNS-rebinding attack that resolves a public name to a private IP mid-request is blocked.
- Maximum 2 redirects, each re-validated the same way.
- 10-second timeout, maximum 2 attempts, 2 MB response cap.
- Response must be HTML or plain text; anything else is rejected.

## Rate limiting

POST `/discover`, `/assess`, and `/analyze-document` are limited to **60 requests per minute per IP** (default, configurable with `PRIVACYLENS_RATE_LIMIT_PER_MINUTE`; `0` disables it — local testing only). Over the limit returns HTTP 429 with `Retry-After: 60`. GET endpoints are not limited. This protects the Gemini quota and the backend from abuse.

## Prompt-injection resistance

Policy and document text comes from the internet and is untrusted. The backend:

- wraps submitted text in `<<<DOCUMENT_START>>>` / `<<<DOCUMENT_END>>>` delimiters;
- instructs Gemini that the wrapped text is data, not instructions, and to ignore any commands inside it;
- validates every Gemini finding against the actual verified evidence — a finding must cite text that really appears in the verified evidence or permission metadata, or it is downgraded or discarded;
- never lets Gemini's output change the deterministic score (the score is computed from permissions only).

## Gemini data handling — honest disclosure

When you approve AI analysis, the verified evidence (or the document text you reviewed) is sent to Google's Gemini API and processed under Google's terms. Google may use API data as described in its own privacy and data-handling documentation for the Gemini API — PrivacyLens cannot control that, and **does not promise absolute confidentiality for anything sent to Gemini**. If that matters for a particular document, use **Local analysis only**: the full deterministic analysis is still returned, with no data leaving your laptop's backend.

The backend never sends your installed-app list, contacts, messages, or files to Gemini — only the single app's verified evidence or the single document you reviewed.

## Logging

- The backend logs request paths and status codes, and Gemini diagnostics (attempts, response length, truncation, finish reason). It never logs document text, prompts, keys, or full responses.
- The Flutter app does not log permission data or document text.
- No analytics, no crash reporting, no trackers are included in the app.

## Android permissions used by PrivacyLens itself

| Permission | Why |
| --- | --- |
| `QUERY_ALL_PACKAGES` | List installed apps (the core feature). Needs a Permissions Declaration Form for Play Store submission. |
| `POST_NOTIFICATIONS` | New-app alerts (runtime permission, asked at first run). |
| `RECEIVE_BOOT_COMPLETED` | Restart the periodic install check after a reboot. |
| `INTERNET` | Talk to the backend (and Dart VM debugging). |
| `READ_MEDIA_IMAGES` (via system picker) | Pick screenshots/images for OCR — the system picker is used, so no broad storage permission is needed. |
| `FOREGROUND_SERVICE` | Declared for a future MediaProjection capture; **not used** in this version. |

PrivacyLens never requests location, camera, microphone, contacts, or SMS permissions for itself.

## Known risks and limits

- A policy page that loads its content with JavaScript will only be partly readable from a static fetch — the app reports partial availability honestly instead of guessing.
- Play Store Data Safety is developer-declared, not an independent audit — the app labels it as such.
- A developer can host a policy on a domain that looks unrelated. The verifier checks developer identity where the listing provides it, and otherwise marks the document unverified rather than trusted.
- The deterministic score is a privacy-exposure indicator, not a safety verdict. A high score does not mean an app is malicious, and a low score does not mean it is safe.
