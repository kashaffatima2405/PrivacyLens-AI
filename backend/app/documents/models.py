"""Request / response models for POST /analyze-document (Phase 5).

The scanner sends text the user selected (from an image, a PDF,
a URL, or pasted text) for a privacy review. Only the text the
user reviewed and approved is sent — never a whole file, never
an inventory, never anything the user did not choose.

Limits: at most 20,000 characters of text per request. Larger
input is rejected with 400 so the user can trim it first.
"""

from __future__ import annotations

from typing import Literal

from pydantic import BaseModel, Field

MAX_DOCUMENT_CHARS = 20_000

DocumentKind = Literal["image", "pdf", "url", "text"]


class AnalyzeDocumentRequest(BaseModel):
    """One document only. Extra fields are rejected."""

    model_config = {"extra": "forbid"}

    # A short title for the document, e.g. the file name.
    title: str = Field(default="Document", max_length=255)
    kind: DocumentKind = "text"
    # The exact text the user reviewed in the app.
    text: str = Field(..., min_length=1, max_length=MAX_DOCUMENT_CHARS)
    # Where the text came from, when known (a URL the user gave).
    source_url: str | None = Field(default=None, max_length=2048)
    # Consent to analyse this text on the backend.
    consent: bool = False
    # Separate, explicit consent to send it on to Gemini.
    ai_consent: bool = False
    # Phase 8: language for the Gemini summary/findings
    # ("en" | "ur" | "ur-roman"). Local findings stay English.
    language: Literal["en", "ur", "ur-roman"] = "en"


class DocumentFindingOut(BaseModel):
    title: str
    severity: Literal["low", "medium", "high"]
    kind: Literal["confirmed", "potential", "unknown"]
    category: str = ""
    detail: str
    evidence: list[str] = Field(default_factory=list)
    source: Literal["local", "gemini"]


class AnalyzeDocumentResponse(BaseModel):
    title: str
    kind: str
    transmitted_chars: int
    findings: list[DocumentFindingOut]
    ai_status: Literal["available", "unavailable", "disabled", "not_consented"]
    ai_model: str | None = None
    ai_summary: str | None = None
    ai_reason: str | None = None
    summary: str
