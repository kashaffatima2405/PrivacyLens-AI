# Deployment — Phase 8

How to run PrivacyLens AI in production, or as a release APK for the demo. Nothing here has been deployed yet — there is **no live deployment URL**, and none is invented in this document.

## 1. Backend — Render blueprint (recommended for the demo)

`render.yaml` at the project root defines the backend as a Render
web service (Docker, free tier). **Nothing has been deployed with
it — no URL exists until someone runs it.**

1. Push the project to GitHub (never push `.env` or a key).
2. In Render: **New > Blueprint**, pick the repo.
3. Render asks for `GEMINI_API_KEY` (marked `sync: false` in the
   blueprint, so it is never read from the file). Paste it there.
4. Render builds `backend/Dockerfile` and runs it. Check
   `https://<your-service>.onrender.com/health`.
5. Point the Flutter app at it when building the release APK:

```powershell
flutter build apk --release --dart-define=PRIVACYLENS_BACKEND_URL=https://<your-service>.onrender.com
```

Free-tier note: Render's free service sleeps after inactivity, so
the first request after a pause can take ~30–60 seconds. That is
fine for the demo; tap the backend address in Settings > Test
connection first and wait for it to wake up.

## 2. Backend — Docker (recommended)

### Build

```bash
docker build -f backend/Dockerfile -t privacylens-backend:0.6.0-phase8 .
```

The image is `python:3.12-slim`, installs only `backend/requirements.txt`, copies only `backend/app`, and runs uvicorn on `$PORT` (or 8000). `.dockerignore` keeps `.env`, tests, and `__pycache__` out.

### Run locally (Docker)

```bash
docker run --rm -p 8000:8000 \
  -e GEMINI_API_KEY=<redacted> \
  -e GEMINI_MODEL=gemini-2.5-flash \
  privacylens-backend:0.6.0-phase8
```

Then check:

```bash
curl http://127.0.0.1:8000/health
```

Expected: `{"status":"ok","version":"0.6.0-phase8","phase":"8","gemini":"configured"}` (or `"not configured"` without a key).

### Free / affordable hosts

Any host that runs a Docker image or a Python web service works. Examples that offer a free tier (check their current terms — free tiers change):

- **Render** — Web Service → "Deploy an existing image" or connect the repo and set the Dockerfile path to `backend/Dockerfile`. Set environment variables `GEMINI_API_KEY`, `GEMINI_MODEL`, `PRIVACYLENS_RATE_LIMIT_PER_MINUTE`. Render sets `$PORT` automatically.
- **Railway** — New Project → Deploy from GitHub, or `railway up` with the Dockerfile. Set the same variables.
- **Fly.io** — `fly launch` from the repo root with the Dockerfile. Set secrets with `fly secrets set GEMINI_API_KEY=<redacted>`.

On any host:

1. Set `GEMINI_API_KEY` in the **host's secret store**, never in a file or in the repo.
2. Leave `PRIVACYLENS_HOST` unset (the container binds `0.0.0.0`).
3. Keep `PRIVACYLENS_RATE_LIMIT_PER_MINUTE=60` (or lower for a demo).
4. Use the host's HTTPS URL. The backend has no TLS of its own — the host provides it.
5. Note the public HTTPS URL (e.g. `https://privacylens-backend.onrender.com`). **That URL does not exist yet** — fill it in only after you actually deploy.

### Production environment variables

| Variable | Required | Default | Notes |
| --- | --- | --- | --- |
| `GEMINI_API_KEY` | No (Gemini disabled without it) | — | Secret. Backend only. Rotate if ever exposed. |
| `GEMINI_MODEL` | No | `gemini-2.5-flash` | Any supported Gemini model. |
| `PRIVACYLENS_PORT` | No | `8000` | Hosts usually set `PORT` instead; the Dockerfile honours `PRIVACYLENS_PORT`. |
| `PRIVACYLENS_HOST` | No | `127.0.0.1` | Local runs only; Docker binds `0.0.0.0`. |
| `PRIVACYLENS_RATE_LIMIT_PER_MINUTE` | No | `60` | `0` disables (local testing only). |
| `PRIVACYLENS_MAX_DOCUMENT_CHARS` | No | `20000` | Max text per document-analysis request. |

### Health and smoke checks (after deploy)

```bash
curl https://<your-deployed-host>/health
curl -X POST https://<your-deployed-host>/discover \
  -H 'Content-Type: application/json' \
  -d '{"package_name":"com.snapchat.android","app_name":"Snapchat"}'
```

`/health` must return 200 with `"status":"ok"`. The discover call must return the Play listing URL and **no** `policies.google.com` document as the app's policy (regression test for the Snapchat bug).

### Without Docker (systemd / plain server)

```bash
cd backend
python3.12 -m venv .venv
.venv/bin/pip install -r requirements.txt
GEMINI_API_KEY=<redacted> .venv/bin/uvicorn app.main:app --host 0.0.0.0 --port 8000
```

Put it behind a reverse proxy (nginx/Caddy) for HTTPS, and run it under a process manager (systemd) with `Restart=always`.

## 2. Flutter app — release APK

### Point the app at the production backend

The production URL is baked in at build time with a dart-define. The Settings-saved URL still wins if the user set one (unless it is the `127.0.0.1` default, in which case the baked-in URL is used):

```powershell
flutter build apk --release --dart-define=PRIVACYLENS_BACKEND_URL=https://<your-deployed-host>
```

**Do not** put `192.168.100.6`, any `192.168.*` address, or `127.0.0.1` in a release build. Those only work on the local network, and the release build is for a real backend.

If no production backend exists yet, build without the dart-define — the app will use the Settings URL (default `http://127.0.0.1:8000`, which the user replaces with the laptop's Wi-Fi IP for local demos).

### Unsigned release APK (demo / sideload)

```powershell
cd mobile
flutter build apk --release
```

APK: `mobile\build\app\outputs\flutter-apk\app-release.apk`

Install on the phone (USB or wireless ADB connected):

```powershell
adb install -r build\app\outputs\flutter-apk\app-release.apk
```

### Signed release APK (for sharing / Play Store)

1. Create a keystore **once** (keep it outside the repo, back it up — losing it means you can never update the app under the same package name):

   ```powershell
   keytool -genkey -v -keystore E:\keys\privacylens-release.jks -alias privacylens -keyalg RSA -keysize 2048 -validity 10000
   ```

2. Create `mobile\android\key.properties` (git-ignored, never commit it):

   ```
   storePassword=<your store password>
   keyPassword=<your key password>
   keyAlias=privacylens
   storeFile=E:\\keys\\privacylens-release.jks
   ```

3. Build:

   ```powershell
   flutter build apk --release
   ```

   `android/app/build.gradle.kts` already reads `key.properties` when present and falls back to the debug key otherwise, so an unsigned debug-style build still works without it.

4. Verify the signature:

   ```powershell
   apksigner verify --print-certs build\app\outputs\flutter-apk\app-release.apk
   ```

### Play Store — not the demo path

`QUERY_ALL_PACKAGES` (listing all installed apps) needs a Permissions Declaration Form and a review that takes days, and the app also needs a signed release, a privacy policy URL, and store assets. For the buildathon demo, sideload the APK. See `docs/LIMITATIONS.md`.

## 3. What deployment does NOT include

- No database, no user accounts, no analytics — nothing to provision.
- No background worker — the backend is a single stateless process.
- No file storage — documents are processed in memory and not retained.
- The backend does **not** serve the Flutter app; the APK is installed directly on the phone.

## 4. Rollback

- Backend: redeploy the previous image/tag, or `docker run` the previous version. The backend is stateless, so rollback is just swapping the image.
- App: install the previous APK over the current one (`adb install -r <old-apk>`). Scan history is local and survives; the notified/decided sets survive too.
