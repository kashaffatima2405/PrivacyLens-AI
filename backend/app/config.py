"""Backend settings for Phase 1.

No secrets live here. Phase 1 has no API keys at all — Gemini
integration is Phase 2 and will use the official ``google-genai``
SDK with the key only in a backend ``.env`` file, never in the
Flutter app and never committed to git.
"""

import os


class Settings:
    service_name: str = "privacylens-backend"
    version: str = "0.1.0-phase1"
    host: str = os.environ.get("PRIVACYLENS_HOST", "127.0.0.1")
    port: int = int(os.environ.get("PRIVACYLENS_PORT", "8000"))


settings = Settings()
