# Architecture — Phase 1

## Layers

```
Flutter UI (presentation/)
  -> AppRepository (data/repositories/)
    -> AppScannerService (data/services/, MethodChannel)
      -> AppScannerPlugin.kt (Kotlin, FlutterPlugin)
        -> Android PackageManager
```

The backend is separate and is NOT called by the app in Phase 1.
It exists only as a foundation (`GET /health`) for Phase 2.

## Why this shape

- **Separation of concerns:** screens do UI only, the repository is the
  only boundary the screens depend on, the service only translates
  channel data, and Kotlin only talks to PackageManager.
- **Testability:** search is a pure function (`core/utils/app_filter.dart`),
  models parse plain maps, and the service can be mocked with a fake
  MethodChannel (see `mobile/test/app_scanner_service_test.dart`).
- **No unnecessary dependencies:** Phase 1 uses zero third-party Dart
  packages and only `fastapi` + `uvicorn` in Python. No state-management
  package, no HTTP client, no database, no auth.

## MethodChannel contract

Channel: `com.privacylens/app_scanner`

| Method | Argument | Returns |
| --- | --- | --- |
| `getInstalledApps` | — | List of `{packageName, appName, isSystemApp, versionName, iconBase64}` sorted by name |
| `getAppPermissions` | `{packageName}` | `{packageName, appName, permissions: [{name, granted, protectionLevel, label, description, group}]}` |
| `getDeviceInfo` | — | `{sdkInt, release, manufacturer, model, supported}` |

Errors are returned as `result.error(code, message, null)` with codes
`APP_NOT_FOUND`, `PERMISSION_ERROR`, `INVALID_ARGUMENT`, `CHANNEL_ERROR`.
Dart converts every one to a typed `AppScannerException`.

## Native details

- `getInstalledApps` uses `getInstalledApplications()` with
  `ApplicationInfoFlags` on API 33+ and the deprecated int overload
  below that. Icons are scaled to 96 px, PNG-encoded and Base64-encoded
  in Kotlin; a failed icon returns `null` and the UI shows a letter tile.
- `getAppPermissions` uses `getPackageInfo(GET_PERMISSIONS)` with
  `PackageInfoFlags` on API 33+. Granted state comes from
  `requestedPermissionsFlags & REQUESTED_PERMISSION_GRANTED`.
  Protection level comes from `PermissionInfo.protectionLevel`
  masked with `PROTECTION_MASK_BASE`.
- All native work runs on a background thread; results are posted
  to the main thread with a `Handler(Looper.getMainLooper())`
  so the UI never blocks while ~100 icons load.

## Backend

`backend/app/main.py` — FastAPI, two routes only. `config.py` reads
only `PRIVACYLENS_HOST` / `PRIVACYLENS_PORT` from the environment.
No secrets, no database, no auth in Phase 1.

## What changes in Phase 2 (not built now)

- Backend: add `google-genai` (official SDK), policy fetcher/parser,
  permission-to-data mapping, risk engine, `POST /analyze`.
- App: add a backend client, a policy/manual-scan screen, a report
  screen, and local scan history (SQLite) — only after Phase 1 is
  verified on the real phone.
