# Agentic Workflow — Phase 4 (updated in Phase 7)

PrivacyLens AI is an agent, not a chatbot. After the user consents, it runs a real 12-stage investigation, adapts when a source fails, and shows honest progress. Nothing is simulated: a stage only turns green when its step actually finished, and a failed step says so.

## The 12 stages

| # | Stage | What actually happens | Done means | Failure means |
| --- | --- | --- | --- | --- |
| 1 | Identify app | Package name + app name + installed metadata are read from the device | The app exists and its identity is known | App not found on the device |
| 2 | Inspect permissions | Real requested/granted state is read via PackageManager | Permission list is in hand, with granted/denied | Native bridge error |
| 3 | Plan investigation | The app plans which sources to check: sensitive permissions first, then policy, then Data Safety | Plan is built (it is a real step — it decides what to look for) | — (always completes) |
| 4 | Discover official sources | Play Store listing is fetched; candidate policy/terms links are ranked | At least one candidate link was found, or the search honestly found none | Listing unreachable (network / Play blocked) |
| 5 | Retrieve evidence | Each candidate document is fetched (SSRF-safe, 10 s, 2 MB) | Document text retrieved, or the failure is recorded | All candidates failed to fetch |
| 6 | Verify identity & completeness | Developer identity is compared with the document's owner; text length and coverage are measured | Document verified / partially verified / irrelevant / unavailable — the status is recorded | Document belongs to another party (irrelevant — excluded, not used) |
| 7 | Compare with policy | Granted sensitive permissions are matched against the verified policy text | Every sensitive permission is labelled explained / unexplained / unknown | No verified document — everything is unknown, never "unexplained" |
| 8 | Calculate exposure | Deterministic 0–100 score from granted permissions, category-aggregated | Score + level computed | — (always completes) |
| 9 | Gemini findings | Structured Gemini call with **only verified evidence** | Gemini returned valid structured findings | Gemini unavailable / disabled / invalid response — local analysis stands |
| 10 | Validate findings | Every Gemini finding is checked against the verified evidence and permission metadata | Findings kept, downgraded, or discarded — the count is reported | All findings discarded (report says so) |
| 11 | Recommend actions | Practical next steps are generated from the validated findings | Recommendations listed | — (always completes) |
| 12 | Request more info | Only runs when evidence is thin: tells the user what is missing and offers manual URL / pasted text | Skipped (evidence sufficient) or done (manual options shown) | — |

## How the agent adapts

- **First source fails → next candidate.** The discovery step ranks all candidate links and tries them in order. If the top link is a Google platform document for a non-Google app, it is rejected as irrelevant and the search continues. This is the fix for the Snapchat bug (Phase 4 corrections): the old code took the first keyword match, which was `policies.google.com/privacy`.
- **Developer website fallback.** If no candidate from the Play listing verifies, the agent fetches the developer's official website (from the listing) and searches it for privacy/terms pages the same way.
- **Document incomplete → partial, not red.** A verified-but-truncated document contributes evidence, but its permissions are never marked as confirmed mismatches. The evidence-completeness indicator drops.
- **Gemini fails → local analysis stands.** Timeout, rate limit, malformed JSON, or a missing key never breaks the report. The AI status says `disabled`, `error`, or `unavailable`, and the local findings are shown.
- **Gemini findings don't match the evidence → downgraded or discarded.** A `confirmed` finding with no complete verified document behind it becomes `potential`. A finding whose cited evidence does not appear in the verified text or the permission metadata is discarded, and the report notes how many were discarded.

## Stop conditions

The workflow stops cleanly (with a partial report, never a fake complete one) when:

- the user cancels the consent dialog;
- the app cannot be found on the device;
- the backend is unreachable (the app shows the local permission report instead);
- all policy candidates fail (the report shows unknown evidence, not a mismatch);
- Gemini returns nothing usable after its bounded retries (2 attempts, transient errors only — authentication errors are never retried).

## What is NOT agentic

- The workflow does not run in the background on its own. It starts only when the user taps **Run full AI assessment** (or **Check this app** from a notification) and approves the consent dialog.
- It does not change any app's permissions, install or remove anything, or contact any app's developer.
- It does not keep learning from the user's apps — there is no memory of other apps, no profile, no training.

## Stage states in the UI

Each stage shows one of: **pending** (not started), **running** (in progress now), **done** (completed with a real result), **failed** (attempted, did not succeed — the reason is shown), **skipped** (not needed — e.g. stage 12 when evidence is sufficient). The progress screen and the final report are built from the same stage data, so they cannot disagree — that was the Snapchat inconsistency (progress said "no official policy", the report claimed confirmed mismatches), fixed in the Phase 4 corrections.
