# Final Testing Checklist — physical device (Samsung SM-A065F, Android 16, API 36)

Run these on the phone after installing the final build. Tick each one and write the actual result next to it. Do not tick anything you did not actually see.

## 0. Before you start

- [ ] Backend is running on the laptop: `uvicorn app.main:app --host 0.0.0.0 --port 8000` (or `127.0.0.1` for laptop-only checks).
- [ ] Phone Settings > Backend shows the laptop's Wi-Fi IP (e.g. `http://192.168.x.x:8000` — your real address) and **Test connection** says the backend is reachable.
- [ ] Old PrivacyLens (Phase 3/4) uninstalled from the phone first, then the final APK installed fresh.
- [ ] Java 21 is active in the PowerShell window (`java -version` shows 21).

## 1. App inventory (Phase 1–2, preserved)

- [ ] Home shows the real app count (Phase 1 device result: 422 apps).
- [ ] Apps tab: user apps by default; **System Apps** and **All Apps** filters work.
- [ ] Search finds an app by name.
- [ ] Real app icons appear (not placeholders).
- [ ] Tapping an app opens its permission report.

Expected: counts match what Android Settings shows for the same app.

## 2. Permission scanning and report (Phase 2 + Phase 4 corrections)

- [ ] Consent dialog appears in plain language before any scan; **Cancel** scans nothing.
- [ ] Report shows: total asked for / currently allowed / not allowed / needs your approval (runtime) / allowed automatically / managed by Android / sensitive allowed.
- [ ] **Foreground-service capabilities** row appears for apps that have one (e.g. inDrive: 1), with the note that it does not by itself give microphone/camera/location access.
- [ ] inDrive (if installed): 52 requested, 36 allowed, 16 not allowed, 11 runtime, 34 auto-granted, 1 sensitive allowed, score **2/100 Low**. Microphone and location must **not** show as granted data access if they are denied.
- [ ] "Open in Android settings" button opens the app's Android settings page.
- [ ] Advanced details (expandable) shows the raw Android permission names.

## 3. New-app detection, heads-up, auto-refresh (Phase 3 + Phase 4 + corrections)

- [ ] Install a small app (e.g. a calculator) while PrivacyLens is **closed**. A heads-up banner appears on screen (not just in the notification panel) with the app name and **Check this app** / **Not now**.
- [ ] Tap **Check this app** → the consent dialog opens for that app. Tap **Not now** → the notification dismisses and nothing is scanned.
- [ ] After tapping **Not now** (or answering the consent dialog either way), no second notification appears for that app.
- [ ] Open PrivacyLens: the new app is already in the list and the dashboard counts updated, **without** pulling to refresh.
- [ ] **Reinstall test:** uninstall the test app, then install it again. A new notification must appear (the reinstall fix). If it does not, note it — this is the Phase 4-corrections fix being verified.
- [ ] Uninstall the test app: it disappears from the list automatically.
- [ ] Settings > Monitoring diagnostics shows: monitoring status, notification permission, last successful check, last detected installation, and any notification error.
- [ ] If the banner only appears in the notification panel (not on screen): check Settings > Alert banners in PrivacyLens, which should show guidance and a button to open the channel settings. Note the Android result — PrivacyLens cannot raise a lowered channel.

## 4. Policy discovery (Phase 3 + Phase 4 corrections — the Snapchat bug)

- [ ] Scan **Snapchat** (`com.snapchat.android`) with consent. Expected: the Play listing `https://play.google.com/store/apps/details?id=com.snapchat.android` is found, and the policy shown is **Snapchat's own** policy — **not** `https://policies.google.com/privacy` or `https://policies.google.com/terms`.
- [ ] If Snapchat's policy cannot be found, the discovery screen must say **unavailable / not found** (and the assessment must say unknown), not show Google's documents as Snapchat's.
- [ ] Scan a Google app (e.g. Google Maps, `com.google.android.apps.maps`): a Google-hosted policy **is** acceptable here and should be marked verified.
- [ ] Data Safety section shows categories / data collected / data shared / encryption / deletion, labelled **developer-declared, not an independent audit**. If only part is available, it says **partial**.
- [ ] Each document shows its source URL, verification status, and retrieval time.
- [ ] Manual URL fallback: paste a policy URL, and it is fetched and shown as **user-supplied, unverified** unless the server verifies it.

## 5. Risk dashboard and assessment (Phase 4 + corrections)

- [ ] Dashboard shows the circular 0–100 gauge with Low / Moderate / High / Critical.
- [ ] The evidence-completeness indicator is shown (High / Medium / Low) with what is missing.
- [ ] **Snapchat test:** with no official policy found, the report must show camera/microphone/contacts/location/storage as **unknown (grey)**, **not** as confirmed high-risk access unexplained by the policy. The progress screen and the final report must agree.
- [ ] No finding appears three times. Storage permissions are grouped into one finding listing all of them.
- [ ] Tap **Run full AI assessment** (with Gemini key configured in the backend): the 12 stages run one by one with real statuses. Gemini findings appear with evidence quotes.
- [ ] With **Local analysis only** (or no Gemini key): the full local analysis is returned, AI status says disabled/unavailable, and nothing is sent to Gemini.
- [ ] Recommendations are practical (e.g. "Review this permission in Android Settings") and the settings button works.

## 6. Scanner (Phase 5)

- [ ] Scanner tab exists (Home / Apps / **Scanner** / Settings).
- [ ] **Screenshot:** pick a screenshot of a policy or a permission screen. The extracted text appears and is editable. Delete a sensitive line, then tap **Analyse locally** — findings appear with quotes from the text.
- [ ] **Gemini (scanner):** tap **Analyse with Gemini** → a separate consent dialog appears (three choices). With consent, Gemini findings appear; without it, nothing is sent.
- [ ] **PDF:** pick a PDF (under 10 MB). Text is extracted (max 20 pages — a longer PDF says truncated). An encrypted PDF fails with a clear message, not a crash.
- [ ] **URL:** paste an HTTPS policy URL → it is fetched and shown with its verification status.
- [ ] **Pasted text:** paste a short policy paragraph → local findings appear.
- [ ] Scan history shows past scans; **Clear history** empties it.
- [ ] **Screen capture card:** the Scanner tab shows a card saying live screen capture is **not available**. It must not pretend to record the screen.

## 7. Backend (on the laptop)

- [ ] `python -m pytest tests -v` → **92 passed, 0 failed**.
- [ ] `pip check` → no broken requirements.
- [ ] `curl http://127.0.0.1:8000/health` → `{"status":"ok","version":"0.6.0-phase8","phase":"8","gemini":"configured"}` (or `"not configured"` without a key).
- [ ] With no Gemini key, `/assess` still returns the full local analysis with `ai_status` `"disabled"`.
- [ ] Rate limit: send 61 quick POSTs to `/discover` — the 61st (or thereabouts) returns **429** with a `Retry-After` header. (Optional; do it once, then wait a minute.)

## 8. Flutter (on the laptop)

- [ ] `flutter analyze` → 0 errors, 0 warnings, 1 informational lint.
- [ ] `flutter test` → **118 passed**.
- [ ] `flutter build apk --release` → succeeds; APK at `mobile\build\app\outputs\flutter-apk\app-release.apk`.
- [ ] `adb install -r <apk>` → installs on the SM-A065F.

## 9. Record the results

After the run, paste back:

1. `flutter analyze` and `flutter test` output (last lines).
2. `pytest` output (last lines) and `pip check` output.
3. For each checklist item above: pass / fail, and the actual numbers you saw (app count, inDrive numbers, Snapchat policy URL, score).
4. Any error message, exactly as shown, or a screenshot.

**Do not tick an item because it worked in an earlier phase** — only tick what you saw in this final build.

## 10. Phase 8 — UI, bilingual, voice, Insights (on the phone)

- [ ] **Navigation:** bottom bar shows Home / Apps / Scanner / **Insights** / Settings. Insights opens.
- [ ] **Home:** AI assistant card, privacy overview ring, 4 stat cards, Quick scan / Scanner / Insights buttons, recent scans (after a scan), value cards.
- [ ] **Insights (before any scan):** empty state "No insights yet" with a "Check an app" button.
- [ ] **Insights (after 2+ scans):** average exposure ring, risk distribution bars, most common access, unknown-policy count. **Clear scan history** empties it.
- [ ] **Assessment result:** big score ring + one-line verdict at the top; concerns are compact cards; long text is behind "Evidence & details". "Re-scan" runs the assessment again.
- [ ] **Language:** Settings > Language & voice > اردو — Home verdict and assessment verdict switch to Urdu script. Switch back to English.
- [ ] **Listen (English):** on an assessment result, tap **Listen** — the phone speaks a short summary. Tap again to stop.
- [ ] **Listen (Urdu):** set language to اردو, tap **Listen** — summary is spoken in Urdu. If the phone has no Urdu voice installed, the app says so and speaks Roman Urdu instead — that fallback message must appear.
- [ ] **Test voice:** Settings > "Test voice in this language" speaks one line in the selected language.
- [ ] **Voice commands (beta):** Settings > turn on "Voice commands (beta)". A mic button appears on Home. Tap it, say "Open scanner" — the Scanner tab opens. Say "Explain in Urdu" — the language changes and a confirmation is spoken. If the phone asks for microphone permission, allow it once.
- [ ] **Voice commands unavailable (honest):** if the phone has no speech recognition service, the mic sheet says voice commands are not available — it must not pretend to listen.
- [ ] **Gemini in Urdu (needs backend key):** with the backend running and a key set, set language to اردو and run an assessment — the AI summary should come back in Urdu.

## 11. Premium Edition — branding, Radar/X-Ray/Passport, Lens, voice, RTL (on the phone)

- [ ] **Launcher icon:** the home-screen icon is the PrivacyLens shield/lens/padlock, not the Flutter icon. Long-press the icon — the adaptive icon shows the logo on the midnight background.
- [ ] **Splash:** on launch, a midnight splash shows the shield hero, "PrivacyLens AI", and the tagline for under a second, then Home appears.
- [ ] **Navigation:** floating bar shows Home / Apps / **Scan** (central glowing raised circle) / Insights / Settings. Tapping Scan opens the Scanner Studio. The Lens button (bottom-right, above the bar) opens the assistant panel from every tab.
- [ ] **Home:** logo + tagline in the header, language switch (EN / اردو / Roman), monitoring chip, animated shield hero, Start Privacy Scan button, 3 stat cards, 4 quick actions, recent scans with real app icons. With no scans yet, an honest empty state (not zeros dressed up as data).
- [ ] **Privacy Radar:** Home > Privacy Radar — scanned apps appear as icon nodes on the rings (critical nearest the centre). Filter by level. Tap a node — its report opens. The list alternative shows the same apps. Unscanned apps are in a separate "not scanned yet" section. With 60+ scanned apps, only 60 nodes draw and the overflow count is shown.
- [ ] **Privacy X-Ray:** open an app's permission report > **Privacy X-Ray** — phone silhouette with category nodes. Tap Camera — the sheet shows the real status, what the permission means, the policy evidence status, and **Open in Android settings**. A foreground-service microphone (e.g. inDrive) must NOT appear as a microphone data-access node.
- [ ] **Privacy Passport:** on an assessment result, the passport card shows icon, score, sensitive access, policy status, evidence bar, last scan time. Expand it for evidence. **Export:** tap Export — a review dialog shows exactly what the image contains — confirm, then check Pictures/PrivacyLens for the PNG.
- [ ] **Privacy Transformation:** revoke one permission of a scanned app in Android Settings, re-scan it in PrivacyLens — the result shows Before → After with the real point drop and the removed category. Only shown when the score actually improves.
- [ ] **Lens panel:** tap the Lens button — the robot, its state, the mic button, text input, language chips. Type "Scan Snapchat" — it asks for consent for Snapchat (or says it is not installed). Say "Check WhatsApp" by voice — same. Say "Show apps needing attention" — Insights opens. Say "Stop speaking" while it talks — it stops at once.
- [ ] **Voice player:** tap **Listen** on a result — the player bar appears above the nav bar with language, state, waveform, Pause/Resume, Replay, speed, Stop. Pause really pauses; Resume continues; Stop ends it; the bar disappears when speech ends. Start a Listen, press the phone Home button — speech stops.
- [ ] **Voice OFF:** Settings > turn voice output OFF while something is speaking — speech stops immediately, and Listen does nothing until it is back on. Voice ON never starts speech by itself.
- [ ] **Urdu voice (listen by ear):** set language to اردو, tap Listen — note the voice name if Android shows it, and judge: does it sound like natural Pakistani Urdu? If the phone has no Urdu voice, the app must show the "Urdu voice is not installed" note and speak Roman Urdu instead. Report the result honestly — do not claim native quality unless you heard it.
- [ ] **RTL:** set the UI language to اردو — the whole layout mirrors (nav bar, headers, cards read right-to-left), text is Urdu script and readable, icons sit on the correct side. Switch back to English.
- [ ] **Light theme:** Settings > Light lavender — the app turns light; check the score ring, risk colours, and text are still readable on the Home and result screens. Switch back to Dark.
- [ ] **Scanner Studio:** four cards — Screenshot/Image, PDF, Privacy Policy URL, Paste Text. Pick a screenshot of a policy — the Lens animation runs while it reads, then findings + risk chips appear. The "Live screen capture" card still says not available.
- [ ] **Insights:** after 2+ scans, the doughnut, distribution bars, top categories, apps needing review, policy bars, and trend (needs scans on 2+ days) all show real numbers from your scans — nothing invented.
- [ ] `flutter analyze` → 0 errors, 0 warnings, 1 informational lint.
- [ ] `flutter test` → **152 passed**.
- [ ] `flutter build apk --release` → succeeds; install on the SM-A065F.
