"""Backend settings for Phase 7 (final).

No secrets live here. The Gemini API key comes only from the
environment (GEMINI_API_KEY) — never from a file committed to git,
never from the Flutter app, and never logged. See backend/.env.example.
"""

import os


class Settings:
    service_name: str = "privacylens-backend"
    version: str = "0.7.0-premium"
    host: str = os.environ.get("PRIVACYLENS_HOST", "127.0.0.1")
    port: int = int(os.environ.get("PRIVACYLENS_PORT", "8000"))
    # Discovery fetch limits (Phase 3). Configurable by environment.
    fetch_timeout_seconds: float = float(
        os.environ.get("PRIVACYLENS_FETCH_TIMEOUT", "10")
    )
    fetch_max_bytes: int = int(
        os.environ.get("PRIVACYLENS_FETCH_MAX_BYTES", str(2 * 1024 * 1024))
    )
    # Gemini (Phase 4). The key is read from the environment only.
    # An empty key means Gemini is disabled and the local analysis
    # is used alone — the backend still starts and works.
    gemini_api_key: str | None = os.environ.get("GEMINI_API_KEY") or None
    gemini_model: str = os.environ.get("GEMINI_MODEL", "gemini-2.5-flash")
    gemini_timeout_seconds: int = int(os.environ.get("GEMINI_TIMEOUT", "30"))
    # Rate limiting (Phase 6): max POST requests per minute per IP
    # across /discover, /assess and /analyze-document. 0 disables
    # the limiter (local testing only, never in production).
    rate_limit_per_minute: int = int(
        os.environ.get("PRIVACYLENS_RATE_LIMIT_PER_MINUTE", "60")
    )
    # Document scanner limit (Phase 5).
    max_document_chars: int = int(
        os.environ.get("PRIVACYLENS_MAX_DOCUMENT_CHARS", "20000")
    )


settings = Settings()
