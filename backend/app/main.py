"""PrivacyLens AI backend — Phase 1 minimal foundation.

Only two endpoints exist in Phase 1:
  GET /        — service info, no data.
  GET /health  — health check used by the testing checklist.

Deliberately NOT in Phase 1 (do not add them here):
  - No Gemini integration (Phase 2, official google-genai SDK).
  - No policy discovery, no scan storage, no authentication,
    no database. Adding any of those now would violate the
    Phase 1 scope and the "no unnecessary dependencies" rule.
  - The Flutter app does NOT call this backend in Phase 1.
    App listing and permission inspection are fully on-device
    via the Kotlin platform channel.
"""

from fastapi import FastAPI

from .config import settings

app = FastAPI(
    title="PrivacyLens AI Backend",
    version=settings.version,
    description="Phase 1 foundation: health check only.",
)


@app.get("/")
def root() -> dict[str, str]:
    return {
        "service": settings.service_name,
        "version": settings.version,
        "phase": "1",
        "status": "ok",
    }


@app.get("/health")
def health() -> dict[str, str]:
    return {
        "status": "ok",
        "service": settings.service_name,
        "version": settings.version,
    }
