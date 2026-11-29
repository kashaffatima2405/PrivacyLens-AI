# Phase 2 testing checklist — real device (Samsung SM-A065F, Android 16, API 36)

Run one step at a time. Paste the exact result for any step that fails — do not guess.

## Setup (do first)

- [ ] Java 21 is active: `java -version` shows 21, not 25. (`$env:JAVA_HOME="C:\Program Files\Java\jdk-21"` — adjust to your path.)
- [ ] `flutter --version` shows 3.47.2, `flutter doctor` shows no errors for Android.
- [ ] `adb devices` lists the SM-A065F.
- [ ] Uninstall the Phase 1 app from the phone first, then `flutter run` (debug) and install fresh.
- [ ] Backend: `python -m pytest tests -v` in `backend/` — expect 4 passed.

## Part A — UI

- [ ] Home shows: "Your phone at a glance", total / your apps / system apps counts that add up (e.g. 422 total on your phone).
- [ ] Bottom navigation shows Home, Apps, Settings. Tapping each switches tab without reloading the list.
- [ ] Apps tab defaults to "Your apps". The System filter shows system apps only. The All filter shows all apps.
- [ ] Search: type `gmail`, `maps`, `settings` — the list filters. Clear the search — the full list returns.
- [ ] Refresh button reloads the list. Pull-to-refresh on Home also works.
- [ ] Tap an app: consent dialog says "Check <app name>?" in plain language, with "Check this app" and "Not now".
- [ ] Tap "Not now": you go back, nothing is checked.
- [ ] Tap "Check this app": permission screen opens. Check one app you know well (e.g. a maps app):
  - [ ] It shows "Total permissions", "Permissions granted", "Permissions not granted", "Sensitive permissions" — in words, not "Requested / Granted / Dangerous".
  - [ ] Permissions are grouped (Camera, Location, Contacts, etc.) with a plain explanation for each.
  - [ ] "Advanced details" expands and shows the raw names, e.g. `android.permission.ACCESS_FINE_LOCATION`, with granted / not granted.
  - [ ] Compare with Android Settings > Apps > that app > Permissions: granted / not granted must match. Record the app and its numbers (Phase 1 example: one app showed 67 total, 56 granted, 11 not granted, 14 sensitive).
- [ ] Tap "Open this app in Android settings": the system settings for THAT app open. Change one permission there, go back, re-check in PrivacyLens — the new state shows.
- [ ] An app with no permissions shows "This app asks for no permissions" (not a crash).
- [ ] No screen calls an app safe, unsafe, or malicious.

## Part B — Performance

- [ ] First load: record how long until the list appears.
- [ ] Fast scroll through the Apps list: does it stutter? Record `adb logcat` lines with "Skipped" frames — count them and compare with Phase 1 (145 / 30).
- [ ] Check logcat for `BLASTBufferQueue` and `SurfaceSyncGroup` errors — record whether they still appear, and the exact text if they do.
- [ ] Run `flutter run --profile` once and scroll again — record the frame times if Android Studio Profiler is available.
- [ ] Do NOT expect zero skipped frames on first load — record the actual numbers.

## Part C — Monitoring

- [ ] On first open, Settings shows "New app alerts: Off". No notification appears for the apps already installed.
- [ ] Settings > "Tell me about new apps" is OFF by default.
- [ ] Turn it ON: the onboarding dialog appears first ("Turn on new app alerts?"). Tap "Not now" — monitoring stays off.
- [ ] Turn it ON again, tap "Turn on alerts" — monitoring turns on. No notification appears for existing apps.
- [ ] Settings > "Allow notifications": tap it, allow notifications when Android asks. Settings now shows "Allowed".
- [ ] Install a new app (any small app from the Play Store):
  - [ ] A notification appears with the new app's real name.
  - [ ] Tap "Check this app" — PrivacyLens opens and shows the consent dialog for THAT app.
  - [ ] Tap "Not now" in the consent dialog — nothing is checked.
- [ ] Install a second new app, tap "Not now" on its notification — the notification dismisses and no scan happens.
- [ ] Update an existing app (Play Store > Update): NO new-app notification should appear for it.
- [ ] Settings > "Check for new apps now": with no new apps, it says "No new apps found."
- [ ] Settings > turn monitoring OFF: the switch goes off, and no further notifications appear for new installs until you turn it on again.
- [ ] Force-stop test (optional, record the result): turn monitoring on, force-stop PrivacyLens in Android Settings, install a new app — no notification is expected while force-stopped. Open PrivacyLens again — the snapshot check should then find the new app.

## Regression (Phase 1 must still work)

- [ ] `flutter analyze`: record errors / warnings / info.
- [ ] `flutter test`: record passed / failed.
- [ ] APK builds and installs.
- [ ] 422 apps detected (or your current count — record the number).
- [ ] Consent workflow and permission inspection work as in Phase 1.

## If anything fails

Stop, paste the exact error / screenshot, and say which checklist step it was. Do not approve the next phase until the must-pass steps above are green.
