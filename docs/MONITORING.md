# Monitoring — Part C (Phase 2)

## Design

Monitoring is **off by default**. It never scans an app, and it never sends data anywhere. It only watches for newly installed apps and tells the user, so the user can choose to check one.

## Three detection layers

1. **Install broadcasts (fastest).** `NewAppReceiver` is registered in `AndroidManifest.xml` for `PACKAGE_ADDED`, `PACKAGE_REPLACED`, and `PACKAGE_REMOVED` (data scheme `package`). When a new package is added, `MonitoringManager.handleInstalledPackage()` checks the snapshot and notifies if it is genuinely new.
2. **Persistent local snapshot (reliable fallback).** `MonitoringManager` keeps a snapshot in SharedPreferences (`privacylens_monitoring`): a JSON object `{ packageName: {version, appName, isSystemApp} }`, plus a `notified` set and a `lastCheckIso` timestamp. Every check — on app resume (via the manual "Check now" path and the next list load), on a broadcast, and in the worker — compares the current installed list with the snapshot and then saves the current list as the new snapshot.
3. **WorkManager periodic check (every 15 minutes).** `NewAppCheckWorker` runs `detectNewApps(notify = true)` on a 15-minute periodic request (`ExistingPeriodicWorkPolicy.KEEP`). 15 minutes is Android's minimum for periodic work. No network constraint is set — the check is fully local.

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
- **Check this app** opens `MainActivity` with the package name. `MainActivity` stores it in a volatile field; Dart reads it once via `getPendingScanPackage()` after the list loads and shows the normal consent dialog for that app. Tapping Cancel scans nothing.
- **Not now** sends a broadcast to `NewAppReceiver` (`com.privacylens.NOT_NOW`), which cancels that notification. No scan happens. The package stays in the `notified` set, so it is not notified again.
- Notification IDs are derived from the package name hash, so two different apps never overwrite each other.
- Notification permission (`POST_NOTIFICATIONS`) is requested at runtime on Android 13+ from Settings ("Allow notifications"). On older Android it is granted by install. If the user denies it, Settings shows "Not allowed" and tells the user how to allow it in Android Settings. Monitoring can be on while notifications are denied — in that case no notification can be shown, and the dashboard / Settings state this plainly.

## Enabling / disabling

- Turning on: Settings → "Tell me about new apps" → onboarding dialog (what it detects, what stays local, what it cannot do) → user taps "Turn on alerts" → baseline snapshot → WorkManager scheduled.
- Turning off: same switch off → WorkManager cancelled (`cancelUniqueWork`) → all PrivacyLens notifications cancelled. The snapshot is kept, so turning it back on does not re-notify for old apps.
- No background work runs while monitoring is off.

## Limitations — disclosed in the app (Settings)

- **Force-stop:** if PrivacyLens is force-stopped, Android delivers no install broadcasts and runs no periodic work until the user opens the app again. The snapshot comparison on the next open is the only catch-up.
- **Not instant:** the periodic check runs about every 15 minutes at most, and Android may defer it while the device is idle, in battery saver, or under Doze. Broadcasts are faster when the app is not force-stopped, but they are not guaranteed either.
- **Restart:** WorkManager survives a reboot; the broadcast receiver is re-registered by the system on install, so no boot receiver is needed.
- **System apps:** a system app that appears after an OS update is treated like any other new package — it will notify. That is correct behaviour for a privacy guardian, but the user should expect it after a system update.
- **Multiple installs at once:** each new app gets its own notification. Installing 10 apps at once shows 10 notifications (one per app, each with its own actions).

## What monitoring does NOT do

- It does not inspect permissions, read files, or collect data.
- It does not send app names or any other information anywhere — there is no server call in this phase.
- It does not auto-scan, auto-revoke, or auto-block anything.
- It does not run when disabled, and it does not restart itself after a force-stop.
