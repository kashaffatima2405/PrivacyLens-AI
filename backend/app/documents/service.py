"""Local document analysis for the Phase 5 scanner.

Deterministic keyword checks only — no claim is ever made that
the backend "knows" what an app or a document does. A match means
the words appear in the text; a non-match means the words do not
appear. Suspicious requests (passwords, one-time codes, bank
details) are flagged as "potential" so the user can look twice,
never as proof of wrongdoing.

Gemini findings, when the user consents, are validated the same
way as in the assessment service: every finding must quote words
that actually appear in the submitted text.
"""

from __future__ import annotations

import re

from ..ai.gemini_client import (
    GeminiClient,
    GeminiUnavailable,
    build_document_prompt,
)
from .models import (
    AnalyzeDocumentRequest,
    AnalyzeDocumentResponse,
    DocumentFindingOut,
)

# (category, keywords, title, detail, severity)
_LOCAL_RULES: list[tuple[str, list[str], str, str, str]] = [
    (
        "consent",
        ["consent", "i agree", "you agree", "by using", "accept"],
        "The document asks for consent",
        "The text contains consent language — words like 'consent' or "
        "'agree'. Read what exactly you are agreeing to before you accept.",
        "medium",
    ),
    (
        "tracking",
        ["track", "tracking", "cookie", "advertising id", "advertising identifier", "analytics"],
        "The document mentions tracking",
        "The text mentions tracking, cookies, or analytics. That usually "
        "means the service records how you use it.",
        "medium",
    ),
    (
        "sharing",
        ["share", "shared with", "third party", "third-party", "disclose"],
        "The document mentions sharing your information",
        "The text says information is shared with other parties. Check "
        "who those parties are and what they receive.",
        "medium",
    ),
    (
        "collection",
        ["collect", "we collect", "data collected", "personal information", "personal data"],
        "The document describes collecting information",
        "The text describes information being collected. Check which "
        "kinds of information are listed.",
        "low",
    ),
    (
        "suspicious",
        ["password", "enter your password", "one-time code", "otp", "verification code", "bank account", "card number", "credit card", "pin code"],
        "The document asks for sensitive credentials",
        "The text asks for a password, a one-time code, or payment "
        "details. A real privacy policy almost never asks for these. "
        "Do not send credentials through a document or a form you do "
        "not trust.",
        "high",
    ),
    (
        "permissions",
        ["permission", "allow access", "access your", "camera", "microphone", "location"],
        "The document mentions permissions or device access",
        "The text mentions permissions or access to your device. Check "
        "exactly which access it asks for and why.",
        "medium",
    ),
]


def local_findings(text: str) -> list[DocumentFindingOut]:
    low = text.lower()
    findings: list[DocumentFindingOut] = []
    for category, keywords, title, detail, severity in _LOCAL_RULES:
        matched = [k for k in keywords if k in low]
        if not matched:
            continue
        # Quote the first matching sentence as evidence.
        quote = ""
        for sentence in re.split(r"[.\n]", text):
            s = sentence.strip()
            if s and matched[0] in s.lower():
                quote = s[:200]
                break
        findings.append(
            DocumentFindingOut(
                title=title,
                severity=severity,  # type: ignore[arg-type]
                kind="potential",
                category=category,
                detail=detail,
                evidence=[quote] if quote else [f"Text contains: {matched[0]}."],
                source="local",
            )
        )
    return findings


class DocumentService:
    def __init__(self, gemini: GeminiClient | None = None) -> None:
        self._gemini = gemini

    def analyze(self, request: AnalyzeDocumentRequest) -> AnalyzeDocumentResponse:
        text = request.text.strip()
        findings = local_findings(text)

        ai_status: str = "disabled"
        ai_model: str | None = None
        ai_summary: str | None = None
        ai_reason: str | None = None

        if not request.ai_consent:
            ai_status = "not_consented"
            ai_reason = (
                "You did not approve sending this text to Gemini, so no "
                "AI analysis was run. The local findings below are complete."
            )
        elif self._gemini is None or not self._gemini.enabled:
            ai_status = "disabled"
            ai_reason = (
                "Gemini is not configured on this backend (no API key), "
                "so no AI analysis was run. The local findings below are "
                "complete."
            )
        else:
            ai_status = "unavailable"
            ai_model = self._gemini.model
            prompt = build_document_prompt(
                title=request.title,
                kind=request.kind,
                text=text,
                language=request.language,
            )
            try:
                parsed = self._gemini.generate_assessment(prompt)
                kept = 0
                for raw in parsed.get("findings", []):
                    if not isinstance(raw, dict):
                        continue
                    title = str(raw.get("title", "")).strip()
                    detail = str(raw.get("detail", "")).strip()
                    if not title or not detail:
                        continue
                    evidence = raw.get("evidence")
                    if not isinstance(evidence, list) or not evidence:
                        continue
                    # Every cited piece must appear in the submitted text.
                    low = text.lower()
                    cited = any(
                        len(str(e).strip()) >= 8 and str(e).strip().lower() in low
                        for e in evidence
                    )
                    if not cited:
                        continue
                    severity = (
                        raw.get("severity")
                        if raw.get("severity") in ("low", "medium", "high")
                        else "medium"
                    )
                    kind = (
                        raw.get("kind")
                        if raw.get("kind") in ("confirmed", "potential", "unknown")
                        else "potential"
                    )
                    # A document review can never "confirm" a practice
                    # from one text alone.
                    if kind == "confirmed":
                        kind = "potential"
                    findings.append(
                        DocumentFindingOut(
                            title=title,
                            severity=severity,
                            kind=kind,
                            category=str(raw.get("category", "")),
                            detail=detail,
                            evidence=[str(e) for e in evidence][:5],
                            source="gemini",
                        )
                    )
                    kept += 1
                ai_status = "available"
                ai_summary = str(parsed.get("summary", "")).strip() or None
                if kept == 0:
                    ai_summary = (
                        (ai_summary or "")
                        + " No Gemini finding could be matched to the "
                        "submitted text, so none were shown."
                    ).strip()
            except GeminiUnavailable as exc:
                ai_status = "unavailable"
                ai_reason = exc.reason

        if findings:
            summary = (
                f"Found {len(findings)} privacy point(s) in this "
                f"{request.kind}. Review the findings below — the "
                "suspicious ones first."
            )
        else:
            summary = (
                "No privacy-related statements were found in this text. "
                "That does not mean the document is safe — only that none "
                "of the checked phrases appeared."
            )
        return AnalyzeDocumentResponse(
            title=request.title,
            kind=request.kind,
            transmitted_chars=len(text),
            findings=findings,
            ai_status=ai_status,  # type: ignore[arg-type]
            ai_model=ai_model,
            ai_summary=ai_summary,
            ai_reason=ai_reason,
            summary=summary,
        )
