# Limitations & unresolved issues — Phase 1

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
  app discloses it on the home screen.
- **Google Play:** `QUERY_ALL_PACKAGES` needs a Permissions
  Declaration Form and Play review takes days. Play Store is NOT
  the Phase 1 / 24-hour deployment path. Phase 1 deployment is a
  sideloaded debug APK (`flutter build apk --debug`).
- If Play Store submission is ever required, expect to justify the
  permission or redesign around `<queries>` + user-picked apps.

## 2. What Phase 1 does NOT do

- No Gemini AI, no risk score, no risk report.
- No privacy-policy or Terms discovery or comparison.
- No live screen capture, no OCR.
- No manual PDF / URL / text scan.
- No scan history, no database, no backend call from the app.
- The permission screen shows what Android reports. It does NOT
  judge whether a permission is justified — that needs the policy
  comparison in Phase 2.

## 3. Permission data limits

- Only permissions declared in the app's manifest and reported by
  `PackageManager` are shown. Permissions granted via other means,
  runtime permission groups, and special-access settings (e.g.
  "All files access", "Display over other apps") are not shown
  in Phase 1.
- Permission descriptions come from Android (`PermissionInfo`).
  Some permissions have no description; the UI then shows only
  the permission name.
- An app with zero requested permissions shows an empty state.
  That is a valid result, not an error.

## 4. Performance note

App icons are loaded for every visible app on first load. On a
phone with several hundred apps this can take a few seconds.
Icons are loaded on a background thread in Kotlin, but there is
no lazy per-row icon loading in Phase 1. If first load feels slow,
that is the known trade-off; lazy loading is a Phase 2 optimisation.

## 5. Build / toolchain risks (not yet verified on the target machine)

- Flutter 3.47.2 template: `compileSdk` / `targetSdk` are taken from
  `flutter.compileSdkVersion` / `flutter.targetSdkVersion` (36 on
  Flutter 3.47). AGP 8.13.2, Kotlin 2.2.20, Gradle 8.14, JDK 21
  were chosen to meet the Flutter 3.47 floor. If your Android
  Studio / Flutter install reports a different AGP or Gradle
  version, run `flutter doctor -v` first and paste the output —
  do not hand-edit the Gradle files to a lower version.
- `local.properties` is machine-specific and is NOT in the ZIP.
  You must create it from `local.properties.example` (see README).
- No Flutter / Android SDK exists on the machine that built this
  ZIP, so the Flutter build was not verified here. See
  `docs/TEST_RESULTS.md`.

## 6. Unresolved items for you to confirm on the phone

- [ ] Does the full installed list appear, or only launcher apps?
- [ ] Do granted / not-granted states match Settings > Apps >
      [app] > Permissions for at least 3 apps?
- [ ] Does Cancel in the consent dialog scan nothing?
- [ ] Does search work for a package name (e.g. `com.google.android.gm`)?
- [ ] Does the app recover with Retry after turning wireless ADB
      off and on, or after a cold start?
