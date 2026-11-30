"""Request / response models for policy discovery (Phase 3).

Every displayed status must reflect actual execution:
  - "verified": the document link was found on the official Play
    Store listing or the developer's own website, and the document
    was fetched and read.
  - "unverified": the document was supplied by the user (manual URL
    or pasted text) or could not be tied to the official listing.
  - "unavailable": the link or document could not be found, or the
    fetch failed. Nothing is invented to fill the gap.
  - "partial": the document was fetched but truncated, or only part
    of it could be read (timeout, non-HTML, oversized response).
  - "irrelevant": the document belongs to someone else (for
    example Google's own platform policy found while checking a
    non-Google app). It is never used as evidence.
"""

from __future__ import annotations

import re
from typing import Literal

from pydantic import BaseModel, Field

StepStatus = Literal["verified", "unverified", "unavailable", "partial", "irrelevant"]

_PACKAGE_RE = re.compile(r"^[a-zA-Z][a-zA-Z0-9_]*(\.[a-zA-Z0-9_]+)+$")


class DiscoverRequest(BaseModel):
    """One app only. Extra fields are rejected — there is no way to
    send an installed-app inventory to this endpoint."""

    model_config = {"extra": "forbid"}

    package_name: str = Field(..., min_length=3, max_length=255)
    app_name: str = Field(..., min_length=1, max_length=255)
    developer_name: str | None = Field(default=None, max_length=255)
    # The user must approve sending this app's name/package to the
    # backend before any fetch happens. The Flutter app asks first.
    consent: bool = False
    # Manual fallback, used only when automatic discovery fails.
    manual_url: str | None = Field(default=None, max_length=2048)
    pasted_text: str | None = Field(default=None, max_length=100_000)

    def validated_package(self) -> str:
        if not _PACKAGE_RE.match(self.package_name):
            raise ValueError("package_name is not a valid Android package name.")
        return self.package_name


class DocumentResult(BaseModel):
    status: StepStatus
    source_url: str | None = None
    source_name: str | None = None
    detail: str
    excerpt: str | None = None
    text_length: int = 0
    word_count: int = 0
    # When this document was retrieved (UTC ISO-8601), so the
    # report can show evidence provenance.
    retrieved_at: str | None = None
    # Structured extra data, e.g. the organised Data Safety fields.
    data: dict | None = None


class DiscoveryStep(BaseModel):
    key: str
    title: str
    status: StepStatus
    detail: str
    source_url: str | None = None
    excerpt: str | None = None


class DiscoverResponse(BaseModel):
    package_name: str
    app_name: str
    developer_name: str | None = None
    play_store_url: str
    steps: list[DiscoveryStep]
    privacy_policy: DocumentResult
    terms: DocumentResult
    data_safety: DocumentResult
    developer_website: str | None = None
    summary: str
