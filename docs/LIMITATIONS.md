# Limitations & unresolved issues — Phase 8

## 1. Android package visibility (the big one)

Android 11 (API 30) and later restrict which installed apps an app
can see.

- With `QUERY_ALL_PACKAGES` (declared in `AndroidManifest.xml`):
  the full installed list is visible.
- Without it: only apps matching a `<queries>` declaration are
  visible. This build declares a launcher intent, so launcher apps
  are visible, but the list can still be partial.

Consequences:
- The home screen may not show every app on the phone. That is an
  Android platform restriction, not a bug in the list code — and the
  app discloses it in Settings.
- **Google Play:** `QUERY_ALL_PACKAGES` needs a Permissions
  Declaration Form and Play review takes days. Play Store is NOT
  the deployment path. Deployment is a sideloaded debug APK
  (`flutter build apk --debug`).
- If Play Store submission is ever required, expect to justify the
  permission or redesign around `<queries>` + user-picked apps.

## 2. What the final build does NOT do

- **No live screen capture (MediaProjection).** It needs a foreground service and explicit system consent and could not be made reliable in this version. The Scanner tab shows a card saying it is not available, and screenshots are the supported path. Nothing pretends to record the screen.
- **No Play Store listing.** `QUERY_ALL_PACKAGES` needs a Permissions Declaration Form and review takes days. Deployment is a sideloaded APK.
- **No scan history sync, no database, no backend call from the app** beyond one selected app or one reviewed document, always after consent.
- The permission screen shows what Android reports, grouped in plain language. It does NOT judge whether a permission is justified — that needs the policy comparison, which is in the assessment.
- It does not call an app safe or unsafe. Asking for a sensitive permission is not, by itself, evidence of wrongdoing.

## 3. Permission data limits

- Only permissions declared in the app's manifest and reported by
  `PackageManager` are shown. Permissions granted via other means,
  runtime permission groups, and special-access settings (e.g.
  "All files access", "Display over other apps") are not shown.
- Permission descriptions come from Android (`PermissionInfo`).
  Some permissions have no description; the UI then falls back to
  a fixed plain-language explanation for known permissions, or a
  generic sentence for unknown ones.
- Permission grouping is by the real permission name only. An
  unknown permission always lands in "Other" — it is never guessed
  into a sensitive group.
- An app with zero requested permissions shows an empty state.
  That is a valid result, not an error.

## 4. Performance — see docs/PERFORMANCE.md

- Lazy icons, metadata caching, and lazy list rendering are
  implemented. Whether the 145 / 30 skipped frames from Phase 1
  are gone must be measured on the SM-A065F with
  `flutter run --profile` and `adb logcat` — it is not claimed
  as fixed until that run is done.
- No logs are suppressed. If frames are still skipped, the logs
  will still show it.

## 5. Monitoring limits — see docs/MONITORING.md

- Monitoring is off by default and must be turned on in Settings.
- If PrivacyLens is force-stopped, Android delivers no install
  events and runs no periodic check until the app is opened again.
- The periodic check runs about every 15 minutes at most, and
  Android may defer it while idle or in battery saver.
- Notifications need `POST_NOTIFICATIONS` on Android 13+. If the
  user denies it, no notification can be shown.
- A system app appearing after an OS update is treated as a new
  app and will notify.

## 6. Build / toolchain risks

- Flutter 3.47.2 template: `compileSdk` / `targetSdk` are taken from
  `flutter.compileSdkVersion` / `flutter.targetSdkVersion` (36 on
  Flutter 3.47). AGP 8.13.2, Kotlin 2.2.20, Gradle 8.14, JDK 21
  were chosen to meet the Flutter 3.47 floor.
- **Java 21, not Java 25:** Gradle must run with JDK 21. Set
  `$env:JAVA_HOME` to your Java 21 install before `flutter run`.
  If `java -version` shows 25, the build will fail.
- **NDK 28.2.13676358 is pinned** in `app/build.gradle.kts`
  (your installed NDK). If you uninstall that NDK, the build will
  fail until you install it again or change the pinned version.
- **WorkManager 2.10.0** is a new Android dependency. The first
  build downloads it from Google Maven — it needs internet.
  If the build fails on `work-runtime-ktx`, paste the exact Gradle
  error; do not hand-edit the version to an older one without
  checking compatibility first.
- `local.properties` is machine-specific and is NOT in the ZIP.
  You must create it from `local.properties.example` (see README).
- `flutter analyze` / `flutter test` results obtained here are in
  `docs/TEST_RESULTS.md`. The real-device run is still yours to do.

## 7. Unresolved items for you to confirm on the phone

- [ ] Does the full installed list appear (422 on your phone), or only launcher apps?
- [ ] Do granted / not-granted states match Settings > Apps >
      [app] > Permissions for at least 3 apps?
- [ ] Does "Not now" in the consent dialog scan nothing?
- [ ] Does "Open this app in Android settings" open the right app's settings?
- [ ] Does monitoring stay off by default, and does enabling it show onboarding first?
- [ ] Does installing a new app show a notification with its real name, and does "Check this app" open the consent dialog for that app?
- [ ] Does updating an app NOT show a new-app notification?
- [ ] After the fix, how many frames are skipped on first load and on fast scrolling? (see PERFORMANCE.md)


## Phase 3 limitations

- **Notifications while force-stopped:** impossible by Android design.
  The resume check catches the missed install when the app is next
  opened. No foreground service is used to bypass this.
- **Play Store discovery:** Google loads Data Safety with JavaScript,
  so a static fetch usually reports it as unavailable. Google may
  also block or rate-limit automated Play Store fetches; the manual
  link / pasted-text fallback is the backup. A live Play fetch from
  this VM failed and was reported honestly as unavailable — it must
  be tested from the laptop's internet.
- **Phone reaching the backend:** `127.0.0.1` on the phone is the
  phone itself. For policy checks the backend must run with
  `--host 0.0.0.0` and the phone must use the laptop's Wi-Fi address
  in Settings > Backend.


## Phase 4 limitations

- **Heads-up banners:** need the HIGH channel AND the user's
  Android settings to allow banners. If the user turned banners
  off for the channel, PrivacyLens cannot turn them back on.
  The old DEFAULT channel is deleted once; a user who had
  customised the old channel loses those settings.
- **Automatic refresh:** events arrive only while the app process
  is alive. When the app was closed, the resume snapshot check
  is the catch-up — the list refreshes when the app is opened,
  not while it is closed.
- **Gemini:** needs a key in backend/.env and internet access.
  Without a key, or when Gemini is rate-limited / times out,
  the assessment returns the local analysis only. A live Gemini
  reply was NOT tested here (no key on this machine).
- **Score:** the 0-100 score is deterministic exposure, not a
  probability of hacking or theft. Policy-explains matching is
  keyword-based on the retrieved text, so a policy that explains
  a purpose in unusual words may be marked unexplained (red).
- **Kotlin compilation / APK build:** NOT run here (no Android
  SDK on this machine). The Kotlin was checked by reading and by
  static method-name checks, not by compiling.

## Final-cycle limitations (Phase 4 corrections, 5, 6, 7)

- **Kotlin compilation / APK build: still NOT run here.** The new
  `ScannerPlugin.kt` (ML Kit OCR, PdfRenderer, system picker),
  the `MonitoringManager.kt` reinstall fix, and the ML Kit Gradle
  dependency are uncompiled on this machine. Build on the laptop
  first — `docs/FINAL_TESTING_CHECKLIST.md` section 8.
- **Snapchat discovery fix: not verified live.** The ranking,
  platform-rejection, and verification logic is covered by 84
  backend tests, but no live Play Store fetch was run from this
  machine. Verify on the phone with the checklist (section 4).
- **inDrive permission numbers: not verified live.** The
  foreground-service distinction and the score-2 regression case
  are pinned in tests; the device numbers (52/36/16, score 2)
  must be confirmed on the phone (checklist section 2).
- **Heads-up + auto-refresh + scanner: not run on a device here.**
  The notification reinstall fix, the 12-stage workflow, and the
  scanner flows are covered by Flutter tests, not by a device run.
- **Data Safety is only partly readable** from the static Play
  page (Google loads it with JavaScript). The app reports partial
  availability honestly and labels the data as developer-declared.
- **Gemini data handling:** anything sent to Gemini is processed
  by Google under Google's terms. PrivacyLens does not promise
  absolute confidentiality for cloud AI analysis — see
  `docs/SECURITY_AND_PRIVACY.md`. Local analysis is always
  available instead.
- **Deployment: prepared, not performed.** The Dockerfile and
  deployment guide exist; no image was built, no host account was
  used, and no public URL exists.
- **Rate limiting is in-memory and per-process.** It protects one
  backend instance. If the backend is ever run behind multiple
  replicas, use a shared store (e.g. Redis) instead.

## Phase 8 limitations

- **Kotlin compilation / APK build: still NOT run here.** The new
  `VoicePlugin.kt` (TTS + speech recognition + preferences), the
  `RECORD_AUDIO` manifest permission, and the MainActivity
  registration are uncompiled on this machine — same as the Phase 7
  Kotlin changes. Build on the laptop first
  (`docs/FINAL_TESTING_CHECKLIST.md` section 8).
- **Voice output: not tested on a device here.** The TTS bridge,
  the concise summaries, and the Urdu/Roman-Urdu fallback are
  covered by 29 new Flutter tests, but no phone has spoken them
  yet. On the phone, Urdu TTS needs an installed Urdu voice
  (Google Text-to-Speech voice data); without it the app falls
  back to Roman Urdu with the English voice and says so.
  Checklist section 10 covers the device checks.
- **Voice commands: beta, not tested on a device here.** The
  parser is fully tested in Dart, but the Android
  SpeechRecognizer path needs the Google app / recognition
  service and microphone permission on the phone. If either is
  missing, the mic sheet says so honestly. The feature is off
  by default (Settings > Language & voice).
- **Gemini in Urdu: not verified live.** The backend accepts a
  `language` field and the prompt instruction is tested, but no
  live Gemini call in Urdu was made from this machine.
- **Insights: local history only.** The tab shows only apps
  scanned in this build (history is recorded from Phase 8
  assessments onward). Apps scanned in earlier phases are not
  backfilled — the tab starts empty and fills as you scan.

## Premium Edition limitations

- **Kotlin compilation / APK build: still NOT run here.** The new
  `VoicePlugin.kt` methods (`speakAndWait`, `setSpeechRate`,
  `openTtsSettings`, `saveImage`), the launcher/adaptive/splash/
  notification drawables, and the `RECORD_AUDIO` permission are
  uncompiled on this machine — same as the Phase 7/8 Kotlin
  changes. Build on the laptop first
  (`docs/FINAL_TESTING_CHECKLIST.md` section 11).
- **Reference images: not received.** The brief said six visual
  reference images were attached; the chat carried no image files
  for this edition, so the design follows the brief's detailed
  written specification (colours, tokens, layout, tagline) and
  the logo was drawn from that description. If the images arrive
  later, compare the built screens against them before calling
  the design final.
- **Radar, X-Ray, Passport, Transformation, Lens panel, voice
  player: not run on a device here.** Layout, band math, status
  mapping, before/after comparison, and the voice rules are
  covered by 34 new Flutter tests, but no phone has rendered
  them yet. Checklist section 11 covers the device checks.
- **Urdu voice quality: not judged by ear here.** On-device
  `ur-PK` TTS and the Roman-Urdu fallback are implemented and
  tested in Dart, but no Urdu speech has been heard from a
  phone. Do not claim native-quality Urdu until the checklist
  §11 listening check is done. Cloud neural TTS was evaluated
  in writing only and NOT integrated — see `docs/URDU_VOICE.md`.
- **Light lavender theme: not checked on a device.** The theme
  exists and the app compiles with it; contrast and readability
  on the phone are unverified.
- **Passport export: uncompiled path.** The PNG render +
  review-dialog + MediaStore save flow is Dart-tested only in
  outline (the render path needs the Kotlin `saveImage` method,
  which is uncompiled here). Do not present an exported passport
  as verified until the checklist §11 export check passes.
- **Voice commands: still beta.** Named-app resolution is tested
  in Dart, but the on-device SpeechRecognizer path, the chooser
  for multiple matches, and the mic permission flow need the
  phone. The feature stays off by default.
