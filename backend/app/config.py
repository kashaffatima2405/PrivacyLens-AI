"""Backend settings for Phase 3.

No secrets live here. Phase 3 has no API keys at all — Gemini
integration is a later phase and will use the official
``google-genai`` SDK with the key only in a backend ``.env``
file, never in the Flutter app and never committed to git.
"""

import os


class Settings:
    service_name: str = "privacylens-backend"
    version: str = "0.3.0-phase3"
    host: str = os.environ.get("PRIVACYLENS_HOST", "127.0.0.1")
    port: int = int(os.environ.get("PRIVACYLENS_PORT", "8000"))
    # Discovery fetch limits (Phase 3). Configurable by environment.
    fetch_timeout_seconds: float = float(
        os.environ.get("PRIVACYLENS_FETCH_TIMEOUT", "10")
    )
    fetch_max_bytes: int = int(
        os.environ.get("PRIVACYLENS_FETCH_MAX_BYTES", str(2 * 1024 * 1024))
    )


settings = Settings()
