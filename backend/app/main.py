"""PrivacyLens AI backend — Phase 7 (final).

Endpoints:
  GET  /          — service info, no data.
  GET  /health    — health check used by the testing checklist.
  POST /discover  — policy discovery for ONE app, with the user's
                   explicit consent. Stateless: nothing is stored,
                   no database, no files, no inventory is accepted.
  POST /assess    — privacy risk assessment for ONE app: local
                   deterministic scoring + policy comparison, and
                   Gemini AI findings only with explicit AI consent
                   and only when Gemini is configured. The local
                   analysis is always returned, even when Gemini is
                   unavailable. Documents are re-verified server-side
                   before use as evidence.
  POST /analyze-document — privacy review of text the user selected
                   in the scanner (image OCR, PDF, URL, pasted text),
                   with separate AI consent. Stateless, size-limited.

Rate limiting (Phase 6): POST endpoints are limited to
PRIVACYLENS_RATE_LIMIT_PER_MINUTE requests per minute per client
IP (default 60) to protect the public API and the Gemini quota.
Exceeding it returns 429. The limiter is in-memory and per-process;
for multi-process production deployments, put a reverse proxy
rate limit in front (see docs/DEPLOYMENT.md).

Deliberately NOT here:
  - No scan storage, no authentication, no database.
  - The Flutter app sends only one selected app's data per request
    — never the installed-app inventory.
  - The Gemini API key is never in a response, a log, or the repo.
"""

import os
import time
from collections import defaultdict

from fastapi import FastAPI, HTTPException, Request
from fastapi.responses import JSONResponse

from .ai.gemini_client import GeminiClient
from .assessment.models import AssessRequest, AssessResponse
from .assessment.service import AssessmentService
from .config import settings
from .discovery.discovery import DiscoveryService
from .discovery.models import DiscoverRequest, DiscoverResponse
from .documents.models import AnalyzeDocumentRequest, AnalyzeDocumentResponse
from .documents.service import DocumentService

app = FastAPI(
    title="PrivacyLens AI Backend",
    version=settings.version,
    description="Phase 7: health check, policy discovery, risk assessment with Gemini, document scanner.",
)

_discovery = DiscoveryService()


def _gemini_key_from_env():
    """Reads the Gemini key from the environment (never from code)."""
    return os.environ.get("GEMINI_API_KEY") or None


_gemini = GeminiClient(
    api_key=_gemini_key_from_env(),
    model=settings.gemini_model,
    timeout_seconds=settings.gemini_timeout_seconds,
)
_assessment = AssessmentService(_gemini)
_documents = DocumentService(_gemini)

# --- Simple in-memory rate limiter --------------------------------
# client IP -> list of request timestamps (seconds). Old entries
# are dropped on each check, so memory stays bounded.
_RATE_LIMITED_PATHS = {"/discover", "/assess", "/analyze-document"}
_request_log: dict[str, list[float]] = defaultdict(list)


def _rate_limited(client_ip: str) -> bool:
    limit = settings.rate_limit_per_minute
    if limit <= 0:
        return False
    now = time.monotonic()
    window_start = now - 60.0
    hits = [t for t in _request_log[client_ip] if t > window_start]
    if len(hits) >= limit:
        _request_log[client_ip] = hits
        return True
    hits.append(now)
    _request_log[client_ip] = hits
    return False


@app.middleware("http")
async def rate_limit_middleware(request: Request, call_next):
    if request.method == "POST" and request.url.path in _RATE_LIMITED_PATHS:
        client_ip = request.client.host if request.client else "unknown"
        if _rate_limited(client_ip):
            return JSONResponse(
                status_code=429,
                content={
                    "detail": (
                        "Too many requests. Please wait a minute and try "
                        "again. This limit protects the service and the "
                        "Gemini quota."
                    )
                },
                headers={"Retry-After": "60"},
            )
    return await call_next(request)


@app.get("/")
def root() -> dict[str, str]:
    return {
        "service": settings.service_name,
        "version": settings.version,
        "phase": "9",
        "status": "ok",
        "gemini": "configured" if settings.gemini_api_key else "not configured",
    }


@app.get("/health")
def health() -> dict[str, str]:
    return {
        "status": "ok",
        "service": settings.service_name,
        "version": settings.version,
        "gemini": "configured" if settings.gemini_api_key else "not configured",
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


@app.post("/assess", response_model=AssessResponse)
def assess(request: AssessRequest) -> AssessResponse:
    if not request.consent:
        raise HTTPException(
            status_code=403,
            detail="Consent is required: approve sending this app's data "
            "to the backend before an assessment runs.",
        )
    try:
        request.validated_package()
    except ValueError as exc:
        raise HTTPException(status_code=400, detail=str(exc)) from exc
    return _assessment.assess(request)


@app.post("/analyze-document", response_model=AnalyzeDocumentResponse)
def analyze_document(request: AnalyzeDocumentRequest) -> AnalyzeDocumentResponse:
    if not request.consent:
        raise HTTPException(
            status_code=403,
            detail="Consent is required: approve sending this document's "
            "text to the backend before analysis runs.",
        )
    if len(request.text) > settings.max_document_chars:
        raise HTTPException(
            status_code=400,
            detail=(
                f"This text is {len(request.text)} characters, over the "
                f"{settings.max_document_chars}-character limit. Remove "
                "some text and try again."
            ),
        )
    return _documents.analyze(request)
