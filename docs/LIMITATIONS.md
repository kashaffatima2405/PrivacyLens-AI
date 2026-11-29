# Limitations & unresolved issues — Phase 3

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

## 2. What Phase 3 does NOT do

- No Gemini AI, no risk score, no risk report.
- No privacy-policy or Terms discovery or comparison.
- No live screen capture, no OCR.
- No manual PDF / URL / text scan.
- No scan history, no database, no backend call from the app.
- The permission screen shows what Android reports, grouped in
  plain language. It does NOT judge whether a permission is
  justified — that needs the policy comparison in a later phase.
- It does not call an app safe or unsafe. Asking for a sensitive
  permission is not, by itself, evidence of wrongdoing.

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
