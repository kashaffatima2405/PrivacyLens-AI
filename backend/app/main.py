"""PrivacyLens AI backend — Phase 3.

Endpoints:
  GET  /          — service info, no data.
  GET  /health    — health check used by the testing checklist.
  POST /discover  — policy discovery for ONE app, with the user's
                   explicit consent. Stateless: nothing is stored,
                   no database, no files, no inventory is accepted.

Deliberately NOT here (do not add them in Phase 3):
  - No Gemini integration (a later phase, official google-genai SDK).
  - No scan storage, no authentication, no database.
  - The Flutter app sends only one selected app's name and package
    per discovery request — never the installed-app inventory.
"""

from fastapi import FastAPI, HTTPException

from .config import settings
from .discovery.discovery import DiscoveryService
from .discovery.models import DiscoverRequest, DiscoverResponse

app = FastAPI(
    title="PrivacyLens AI Backend",
    version=settings.version,
    description="Phase 3: health check + policy discovery for one app.",
)

_discovery = DiscoveryService()


@app.get("/")
def root() -> dict[str, str]:
    return {
        "service": settings.service_name,
        "version": settings.version,
        "phase": "3",
        "status": "ok",
    }


@app.get("/health")
def health() -> dict[str, str]:
    return {
        "status": "ok",
        "service": settings.service_name,
        "version": settings.version,
    }


@app.post("/discover", response_model=DiscoverResponse)
def discover(request: DiscoverRequest) -> DiscoverResponse:
    if not request.consent:
        raise HTTPException(
            status_code=403,
            detail="Consent is required: approve sending this app's name "
            "and package name to the backend before discovery runs.",
        )
    try:
        request.validated_package()
    except ValueError as exc:
        raise HTTPException(status_code=400, detail=str(exc)) from exc
    return _discovery.discover(request)
