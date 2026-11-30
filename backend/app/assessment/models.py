"""Request / response models for POST /assess (Phase 4)."""

from __future__ import annotations

from typing import Literal

from pydantic import BaseModel, Field

from ..discovery.models import DiscoverRequest


class PermissionInput(BaseModel):
    name: str = Field(..., max_length=255)
    granted: bool = False
    protectionLevel: str = "unknown"


class DocumentInput(BaseModel):
    """One document the client claims to have retrieved.

    NOTE: the client-supplied ``status`` is NOT trusted. The
    service re-verifies every document server-side (re-fetching
    its source URL) before using it as evidence. A document whose
    status cannot be confirmed is treated as unverified, and an
    irrelevant document (e.g. a platform policy for an unrelated
    app) is excluded entirely.
    """

    status: str = "unavailable"
    source_url: str | None = None
    source_name: str | None = None
    excerpt: str | None = None
    text: str | None = None
    truncated: bool = False
    retrieved_at: str | None = None
    word_count: int = 0


class AssessRequest(BaseModel):
    """One app only. Extra fields are rejected — no inventory."""

    model_config = {"extra": "forbid"}

    package_name: str = Field(..., min_length=3, max_length=255)
    app_name: str = Field(..., min_length=1, max_length=255)
    developer_name: str | None = Field(default=None, max_length=255)
    # Consent to send this app's data to the backend for analysis.
    consent: bool = False
    # Separate, explicit consent to send it on to Gemini (Google cloud).
    ai_consent: bool = False
    # Phase 8: language for the Gemini summary/findings
    # ("en" | "ur" | "ur-roman"). Local findings stay English;
    # the app localizes its own summaries in Dart.
    language: Literal["en", "ur", "ur-roman"] = "en"
    permissions: list[PermissionInput] = Field(default_factory=list)
    policy: DocumentInput | None = None
    terms: DocumentInput | None = None
    data_safety: DocumentInput | None = None

    def validated_package(self) -> str:
        return DiscoverRequest(
            package_name=self.package_name,
            app_name=self.app_name,
            consent=self.consent,
        ).validated_package()


class RiskItemOut(BaseModel):
    permission: str
    category: str
    granted: bool
    protectionLevel: str
    weight: int
    section: Literal["red", "orange", "green", "grey"]
    canAccess: str
    whySensitive: str
    policyExplains: bool | None = None
    policyNote: str
    # All permissions in the same capability group (for findings
    # grouped by category). The first entry is ``permission``.
    permissions: list[str] = Field(default_factory=list)


class FindingOut(BaseModel):
    title: str
    severity: Literal["low", "medium", "high"]
    kind: Literal["confirmed", "potential", "unknown"]
    category: str = ""
    detail: str
    evidence: list[str] = Field(default_factory=list)
    source: Literal["local", "gemini"]


class RecommendationOut(BaseModel):
    title: str
    detail: str
    action: Literal["settings", "policy"]


class AssessResponse(BaseModel):
    package_name: str
    app_name: str
    score: int
    level: str
    items: list[RiskItemOut]
    findings: list[FindingOut]
    recommendations: list[RecommendationOut]
    policy_available: bool
    ai_status: Literal["available", "unavailable", "disabled", "not_consented"]
    ai_model: str | None = None
    ai_summary: str | None = None
    ai_reason: str | None = None
    summary: str
    # Evidence provenance (Phase 4-corrections): what was actually
    # verified, how complete the evidence is, and what was excluded.
    evidence_confidence: str = "low"
    evidence_summary: str = ""
    policy_status: str = "unavailable"
    terms_status: str = "unavailable"
    excluded_documents: list[str] = Field(default_factory=list)
