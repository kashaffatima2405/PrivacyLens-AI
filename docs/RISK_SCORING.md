# Privacy risk scoring — deterministic, evidence-based (Final, Phase 7)

> Final-cycle changes: weights are now **aggregated by category**
> (the same capability is counted once, not once per permission);
> foreground-service permissions have weight 0 and their own
> category; a new `policy_complete` flag makes partial-policy
> evidence grey, never red; and an **evidence-completeness**
> indicator is reported alongside the score.

## What the score is — and is not

The privacy exposure score is a number from **0 to 100**. It measures
how much sensitive access an app **currently has**, and whether its
privacy policy explains that access.

It is **NOT** a probability of hacking, data theft, or the app being
malicious. A high score means "this app can see a lot about you" —
not "this app is stealing your data". The UI states this on the
dashboard.

## The rules (identical in Dart and Python)

Implemented in `mobile/lib/core/utils/risk_scorer.dart` and
`backend/app/risk/scorer.py`. Both must stay in sync — the same
test cases are pinned in `mobile/test/risk_scorer_test.dart` and
`backend/tests/test_risk_scorer.py`.

### 1. Only granted runtime permissions count

| Permission | Points |
|---|---|
| Granted, protection level `dangerous` (runtime) | Weight by category (below) |
| Granted, protection level `normal` (auto-granted by Android) | 0 |
| Granted, protection level `signature` / `signatureOrSystem` (system-managed) | 0 |
| Not granted (any level) | 0 |

### 2. Category weights (granted dangerous only, aggregated by category)

The score counts **capabilities, not permissions**. If an app holds
two permissions for the same capability — for example
`ACCESS_FINE_LOCATION` and `ACCESS_COARSE_LOCATION`, or three
different storage permissions — the category weight is added **once**.
Without this, one capability could count two or three times and
inflate the score. The maximum possible total is exactly 100.

| Category | Weight | Why |
|---|---|---|
| Location | 15 | Can reveal where you live, work, and go every day |
| Messages (SMS) | 12 | Can contain private conversations and login codes |
| Camera | 12 | Can see what is around you and who is with you |
| Microphone | 12 | Can hear conversations and sounds around you |
| Contacts | 10 | Reveals who you know and how to reach them |
| Phone | 10 | Can reveal who you call and when |
| Photos & files | 8 | Can contain private images and documents |
| Body sensors | 8 | Can reveal health information |
| Calendar | 6 | Can reveal your plans and appointments |
| Other | 4 | Other phone features |
| Notifications | 2 | Can show message previews on screen |
| Internet & network | 1 | Lets the app send and receive data |
| Foreground service | 0 | A background-task capability, **not** data access (see §6) |

Score = min(100, sum of category weights for granted dangerous
permissions). Not every automatically granted (normal) permission
is harmless — but normal permissions score 0 here because they
cannot access sensitive data by themselves; they are still listed
in the report so the user can see them.

### 3. Risk levels

| Score | Level |
|---|---|
| 0–24 | Low |
| 25–49 | Moderate |
| 50–74 | High |
| 75–100 | Critical |

### 4. Sections — what the policy says matters

For each **granted dangerous** permission:

- **Red — Needs attention.** A **complete, verified** policy/terms
  document was found and read, but it does **not** mention this
  kind of access. Example: location is granted, the policy never mentions location.
- **Orange — Potential concern.** The policy/terms **do** mention
  this kind of access, so the purpose is at least partly explained.
  It is still sensitive access.
- **Grey — Unknown.** No privacy policy could be found to check
  against, **or the document found was only partial**. This is
  **insufficient evidence** — not proof the app is safe, and not
  proof it is unsafe. Partial evidence is never red: the
  `policy_complete` flag is false when the retrieved document was
  truncated or only partly retrieved, and every permission it
  cannot speak to stays grey.
- **Green — Low risk.** Not-granted dangerous permissions, and
  granted normal/system permissions.

"Policy explains" is decided by keyword matching on the retrieved
policy + terms text (e.g. location: "location", "gps",
"geolocation", "precise location"). The keywords are listed in
both scorer files. A match means the document **mentions** the
access — not that the app's behaviour is safe.

### 5. Never claim a grant origin

Android reports only that a permission is **currently granted**.
PrivacyLens cannot verify whether you, the app, or Android turned
it on, or when. The report says "currently allowed" and states
this limit. It never says "you allowed this".

### 6. Foreground-service permissions are not data access

`FOREGROUND_SERVICE_MICROPHONE`, `FOREGROUND_SERVICE_LOCATION`,
and `FOREGROUND_SERVICE_CAMERA` let an app keep a background task
running for that kind of work. They do **not** by themselves grant
microphone recording, location, or camera access — the matching
runtime permission (`RECORD_AUDIO`, `ACCESS_FINE_LOCATION`,
`CAMERA`) must also be granted. The scorer checks the
foreground-service category first, gives it weight 0, and the
permission report shows it as a separate "Foreground service"
row with that explanation. This fixes the inDrive case: the app
showed granted foreground-service microphone/location while actual
microphone recording and location access were denied.

### 7. Evidence completeness

Alongside the score, the assessment reports how complete the
evidence is:

| Evidence | Points |
|---|---|
| Verified policy document | 50 (partial: 25) |
| Verified terms document | 30 (partial: 15) |
| Data Safety section retrieved | 20 |

Completeness = sum of the points. **≥ 80 = high, ≥ 40 = medium,
otherwise low.** Only verified or partially verified documents
count — unverified, irrelevant, and user-supplied documents add
nothing. The completeness indicator is shown on the dashboard
next to the score, so a high score with low completeness reads
as "a lot of access, and we could not check the policy" — not as
a confirmed verdict.

## Examples

- One app with only location granted, no policy found:
  score 15, **Low**, location in Grey (unknown).
- Same app, policy mentions location: score 15, **Low**, location
  in Orange.
- Same app, policy found but silent about location: score 15,
  **Low**, location in Red.
- Same app, policy found but only partly retrieved: score 15,
  **Low**, location in Grey (partial evidence is never red).
- Location + camera + microphone + contacts + SMS, all granted,
  no policy: 15+12+12+10+12 = 61, **High**, all in Grey.
- Fine + coarse location granted: **15, not 30** (one capability,
  counted once).
- Three storage permissions granted: **8, not 24**.
- inDrive (device case): POST_NOTIFICATIONS granted (2) +
  foreground-service microphone/location granted (0) + location
  and microphone runtime permissions denied (0) = **2, Low**.

## What Gemini adds (and does not change)

Gemini findings never change the score. The score is always the
deterministic local calculation. Gemini adds evidence-based
findings (each with evidence and a confirmed/potential/unknown
label) and recommendations, shown separately and labelled as
Gemini AI. If Gemini is unavailable, the score and local findings
are unchanged.
