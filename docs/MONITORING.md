# Monitoring — Part C (Phase 2, fixed in Phase 3, heads-up in Phase 4)

## Phase 4 — heads-up notifications

Phase 3 notifications worked, but they only appeared in the notification panel, not immediately on the screen. The cause: the channel was created with IMPORTANCE_DEFAULT, and Android does not let an app raise a channel's importance afterwards — `createNotificationChannel()` silently keeps the existing importance.

Fix (the only supported one): a NEW channel id, `privacylens_new_apps_high`, with IMPORTANCE_HIGH, plus `PRIORITY_HIGH` on the notification. The old channel is deleted once on first use. A HIGH channel makes Android show the notification as a heads-up banner while the user is using the phone, where Android settings permit.

If the user lowers the new channel's importance in Android Settings, the app cannot raise it back. Settings > Alert banners shows the real state ("Banners on" / "Banners off — alerts only appear in the notification panel") and a button that opens the channel's Android settings. Diagnostics also shows the banner state.

Deliberately NOT used: intrusive overlays (no SYSTEM_ALERT_WINDOW), accessibility misuse, or full-screen intents.

## Design

Monitoring is **off by default**. It never scans an app, and it never sends data anywhere. It only watches for newly installed apps and tells the user, so the user can choose to check one.

## The Phase 2 failure — and the Phase 3 fix

On 2026-11-28 Muhammad reported: a newly installed app appeared in the installed-apps list, but no notification appeared. Three causes were found in the Phase 2 code:

1. **The manifest receiver could not receive system broadcasts.** The receiver was changed locally to `android:exported="false"` (preserved as a security correction). A manifest receiver with `exported="false"` only receives intents from the same app — it does **not** receive the system's `PACKAGE_ADDED` broadcast. That is an Android platform rule, not a code bug, and it cannot be bypassed without `exported="true"` or a foreground service, both of which the user has forbidden.
2. **There was no app-resume check.** Only Settings > "Check now" compared the snapshot. Opening the app showed the new app in the list but never compared the snapshot, so no notification was produced until WorkManager ran (up to 15 minutes later).
3. **The snapshot was saved before the notification was attempted.** `detectNewApps()` saved the snapshot and marked the app as notified **before** showing the notification. If the notification was dropped, the app was lost forever.

Fixes in Phase 3 (all in this ZIP):
- Package broadcasts are registered **dynamically** in `PrivacyLensApplication` (`RECEIVER_EXPORTED`, while the process is alive). The manifest receiver stays `exported="false"` and handles **only** the internal "Not now" action, which arrives as an explicit broadcast from our own PendingIntent and works with `exported="false"`. Do NOT add `PACKAGE_*` actions back to the manifest — they would silently never fire.
- **App-resume check:** `AppShell` (a `WidgetsBindingObserver`) runs `checkNewAppsNow()` every time the app comes back to the foreground, and once after the first load. A normal list refresh never touches the snapshot, so a refresh can never mark a new app as seen before notification processing.
- **Notify first, then record:** the notification is attempted first; only a successfully shown notification marks the app as notified. A failed delivery is recorded in `lastNotificationError` and the app is retried on the next check.
- **Diagnostics:** Settings > Monitoring diagnostics shows monitoring on/off, notification permission, last successful check, last new app found, last install event seen, last background check run, and any notification delivery error.
- **Pending Scan Now while already open:** Phase 2 only handled the pending package once after the first load. Now every resume re-checks for a pending package (the native side clears it after read, so the same tap is never handled twice).

## Three detection layers (Phase 3)

1. **Install broadcasts, dynamic (fastest, while the process is alive).** `PrivacyLensApplication.onCreate()` registers `NewAppReceiver` at runtime for `PACKAGE_ADDED`, `PACKAGE_REPLACED`, and `PACKAGE_REMOVED` (data scheme `package`) with `RECEIVER_EXPORTED` on API 33+. When a new package is added, `MonitoringManager.handleInstalledPackage()` checks the snapshot and notifies if it is genuinely new. When the process is dead (app closed, force-stopped), this layer does not exist — layers 2 and 3 are the fallbacks.
2. **Persistent local snapshot (reliable fallback).** `MonitoringManager` keeps a snapshot in SharedPreferences (`privacylens_monitoring`): a JSON object `{ packageName: {version, appName, isSystemApp} }`, plus a `notified` set, a `lastCheckIso` timestamp, and the diagnostics fields (`lastDetectedPackage`, `lastDetectedAppName`, `lastDetectedIso`, `lastNotificationError`, `lastReceiverEvent`, `lastWorkRunIso`). Every check — on app resume, on a broadcast, and in the worker — compares the current installed list with the snapshot and then saves the current list as the new snapshot, **after** the notification attempt.
3. **WorkManager periodic check (every 15 minutes).** `NewAppCheckWorker` runs `detectNewApps(notify = true)` on a 15-minute periodic request (`ExistingPeriodicWorkPolicy.KEEP`). 15 minutes is Android's minimum for periodic work. No network constraint is set — the check is fully local. The worker records its run time in the diagnostics. `PrivacyLensApplication` also re-schedules the work on app start (without re-taking the baseline) in case the schedule was lost.

## Rules (same in Kotlin and in the Dart tests)

- A package in the current list but not in the snapshot is **new**, unless it is already in the `notified` set — then it is skipped, so the user never gets a duplicate notification.
- A package in both, with a different version, is an **update**: the snapshot is updated and **no** notification is shown.
- A package in the snapshot but not in the current list was **removed**: it drops out of the snapshot, silently.
- **Enabling monitoring takes a baseline snapshot first**, so the apps already installed (422 on the test phone) are never reported as new. This is the single most important rule: without it, turning monitoring on would notify for every installed app.
- "Check for new apps now" in Settings runs the same snapshot comparison and shows a notification for each new app. It does not inspect any app's permissions.
- "Mark all current apps as already seen" re-takes the baseline snapshot.

## Notification

- Channel: `privacylens_new_apps` ("New app alerts"), default importance.
- Title: `New app installed: <app name>`. Body explains the two choices.
- **Check this app** opens `MainActivity` with the package name. `MainActivity` stores it in a volatile field; Dart reads it via `getPendingScanPackage()` on every resume and shows the normal consent dialog for that app. Tapping Cancel scans nothing.
- **Not now** sends an explicit broadcast to `NewAppReceiver` (`com.privacylens.NOT_NOW`), which cancels that notification. No scan happens. The package stays in the `notified` set, so it is not notified again.
- Notification IDs are derived from the package name hash, so two different apps never overwrite each other.
- `showNewAppNotification()` now returns Boolean and never throws: `false` means the notification was **not** shown (notifications off, or Android blocked it). The caller records that failure instead of marking the app as notified.
- Notification permission (`POST_NOTIFICATIONS`) is requested at runtime on Android 13+ from Settings ("Allow notifications"). On older Android it is granted by install. If the user denies it, Settings shows "Not allowed" and tells the user how to allow it in Android Settings. Monitoring can be on while notifications are denied — in that case no notification can be shown, and the dashboard / Settings / diagnostics state this plainly.

## Enabling / disabling

- Turning on: Settings → "Tell me about new apps" → onboarding dialog (what it detects, what stays local, what it cannot do) → user taps "Turn on alerts" → baseline snapshot → WorkManager scheduled.
- Turning off: same switch off → WorkManager cancelled (`cancelUniqueWork`) → all PrivacyLens notifications cancelled. The snapshot is kept, so turning it back on does not re-notify for old apps.
- No background work runs while monitoring is off.

## Limitations — disclosed in the app (Settings)

- **Force-stop:** if PrivacyLens is force-stopped, Android delivers no install broadcasts and runs no periodic work until the user opens the app again. The snapshot comparison on the next open (the resume check) is the catch-up. **A notification still cannot appear while the app is force-stopped** — there is no foreground service and no persistent monitoring, by design.
- **App closed (not force-stopped):** the dynamic receiver is gone when the process dies, so an install while the app is closed is caught by the WorkManager check (up to 15 minutes, may be deferred) or by the resume check when the app is next opened. It is **not** instant in that case.
- **Not instant:** the periodic check runs about every 15 minutes at most, and Android may defer it while the device is idle, in battery saver, or under Doze. Broadcasts are faster when the process is alive, but they are not guaranteed either.
- **Restart:** WorkManager survives a reboot; the dynamic receiver is re-registered when the app process starts again.
- **System apps:** a system app that appears after an OS update is treated like any other new package — it will notify. That is correct behaviour for a privacy guardian, but the user should expect it after a system update.
- **Multiple installs at once:** each new app gets its own notification. Installing 10 apps at once shows 10 notifications (one per app, each with its own actions).

## What monitoring does NOT do

- It does not inspect permissions, read files, or collect data.
- It does not send app names or any other information anywhere — there is no server call for monitoring. (Policy discovery, a separate Phase 3 feature, sends only one selected app's name/package, only after approval — see README.)
- It does not auto-scan, auto-revoke, or auto-block anything.
- It does not run when disabled, and it does not restart itself after a force-stop.
- It does not use a foreground service, accessibility access, or any persistent monitoring to bypass Android restrictions.
