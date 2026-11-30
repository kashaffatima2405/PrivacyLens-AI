# Architecture — Final (Phase 7)

> Phase 8 update: voice output and voice commands run through a third native bridge, `VoicePlugin.kt` (channel `com.privacylens/voice`), which owns Android TextToSpeech, SpeechRecognizer (beta), and the small on-device preferences store (`privacylens_prefs`: explanation language, voice toggles, app scan history JSON). No new Dart dependencies were added. The Insights tab reads the local scan history only.

Phase 7 update: the Scanner tab and its Kotlin bridge (`ScannerPlugin.kt`,
> channel `com.privacylens/scanner`, ML Kit OCR, PdfRenderer) and the
> document-analysis backend (`backend/app/documents/`, `POST /analyze-document`)
> are added to the layers below. The 8-stage workflow from Phase 4 is now
> 12 stages — see `docs/AGENTIC_WORKFLOW.md`.

## Layers

```
Flutter UI (presentation/)
  AppShell (Home / Apps / Settings, loads apps once)
    -> AppRepository (data/repositories/, list cache + monitoring)
      -> AppScannerService (data/services/, MethodChannel)
      -> AppIconCache (data/services/, lazy icon cache)
      -> MonitoringService (data/services/, monitoring channel)
        -> AppScannerPlugin.kt (Kotlin, FlutterPlugin + ActivityAware)
          -> Android PackageManager
          -> MonitoringManager (snapshot + WorkManager)
            -> NotificationHelper / NewAppReceiver / NewAppCheckWorker
```

The backend is separate. In Phase 3 the app calls it ONLY for policy
discovery (`POST /discover`, one app, after consent) via
`PolicyDiscoveryService` (dart:io HttpClient, no third-party package).
Monitoring still never calls the backend.
It exists only as a foundation (`GET /health`) for a later phase.

## Why this shape

- **Separation of concerns:** screens do UI only, the repository is the
  only boundary the screens depend on, services only translate
  channel data, and Kotlin only talks to PackageManager / WorkManager /
  SharedPreferences.
- **Testability:** search, permission categorisation, and new-install
  detection are pure functions (`core/utils/app_filter.dart`,
  `permission_categorizer.dart`, `installation_detector.dart`),
  models parse plain maps, and services can be mocked with a fake
  MethodChannel (see `mobile/test/`).
- **No unnecessary dependencies:** still zero third-party Dart
  packages and only `fastapi` + `uvicorn` in Python. The one new
  dependency is Android-only: `androidx.work:work-runtime-ktx:2.10.0`
  for the periodic check. No state-management package, no HTTP
  client, no database, no auth.

## MethodChannel contract

Channel: `com.privacylens/app_scanner`

| Method | Argument | Returns |
| --- | --- | --- |
| `getInstalledApps` | `{includeIcons: bool}` (default false) | List of `{packageName, appName, isSystemApp, versionName, iconBase64}` sorted by name |
| `getAppIcon` | `{packageName}` | Base64 PNG string, or null |
| `getAppPermissions` | `{packageName}` | `{packageName, appName, permissions: [{name, granted, protectionLevel, label, description, group}]}` |
| `getDeviceInfo` | — | `{sdkInt, release, manufacturer, model, supported}` |
| `openAppSettings` | `{packageName}` | `bool` — true when the system settings intent was started |
| `getPendingScanPackage` | — | package name from a notification, once, or null |
| `isMonitoringEnabled` | — | `bool` |
| `setMonitoringEnabled` | `{enabled: bool}` | `bool` — the new state (baseline taken first when enabling) |
| `getMonitoringStatus` | — | `{enabled, notificationsGranted, notificationsPermissionNeeded, snapshotCount, notifiedCount, lastCheckIso}` |
| `requestNotificationPermission` | — | `bool` — true when notifications can be shown |
| `checkNewAppsNow` | — | List of newly detected apps (same shape as `getInstalledApps`, no icons) |
| `resetMonitoringBaseline` | — | `true` |

Errors are returned as `result.error(code, message, null)` with codes
`APP_NOT_FOUND`, `PERMISSION_ERROR`, `INVALID_ARGUMENT`, `CHANNEL_ERROR`,
`NO_ACTIVITY`, `IN_PROGRESS`.
Dart converts every one to a typed `AppScannerException`.

## Native details

- `getInstalledApps` uses `getInstalledApplications()` with
  `ApplicationInfoFlags` on API 33+ and the deprecated int overload
  below that. Icons are **not** loaded here by default — see
  `docs/PERFORMANCE.md`.
- `getAppIcon` loads one icon on a background thread, scales it to
  96 px, PNG-encodes and Base64-encodes it. A failure returns `null`
  and the UI shows a letter tile.
- `getAppPermissions` uses `getPackageInfo(GET_PERMISSIONS)` with
  `PackageInfoFlags` on API 33+. Granted state comes from
  `requestedPermissionsFlags & REQUESTED_PERMISSION_GRANTED`.
  Protection level comes from `PermissionInfo.protectionLevel`
  masked with `PROTECTION_MASK_BASE`.
- All native work runs on a background thread; results are posted
  to the main thread with a `Handler(Looper.getMainLooper())`.
- Monitoring: `MonitoringManager` owns the SharedPreferences snapshot
  and WorkManager scheduling. `NewAppReceiver` handles install
  broadcasts and the notification "Not now" action.
  `NewAppCheckWorker` is the 15-minute periodic check.
  `NotificationHelper` builds the notification with "Check this app"
  (opens `MainActivity` with the package) and "Not now" actions.
  `MainActivity` stores the pending package in a volatile field and
  Dart reads it once via `getPendingScanPackage()`.

## Backend

`backend/app/main.py` — FastAPI: `GET /`, `GET /health`, `POST /discover`. `config.py` reads
only `PRIVACYLENS_HOST` / `PRIVACYLENS_PORT` from the environment.
No secrets, no database, no auth in Phase 4. Discovery and assessment are stateless. Gemini's key lives only in the backend environment (GEMINI_API_KEY); the backend reports "configured" / "not configured" in /health and never returns the key.

## What changes in a later phase (not built now)

- Backend: add `google-genai` (official SDK), policy fetcher/parser,
  permission-to-data mapping, risk engine, `POST /analyze`.
- App: add local scan history (SQLite) — only after Phase 4 is
  verified on the real phone.
