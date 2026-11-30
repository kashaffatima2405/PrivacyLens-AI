"""The assessment service (Phase 4, corrected in Phase 4-corrections).

Order of work — this is the agentic workflow, stages 5-8
(stages 1-4 run in the Flutter app / discovery service):
  5. Compare actual permissions with policy disclosures.
  6. Calculate the explainable privacy exposure score.
  7. Generate evidence-based findings using Gemini (only with
     explicit AI consent, only when configured).
  8. Recommend actionable privacy improvements.

EVIDENCE RULES (the Snapchat fix). The client-supplied
verification flags are NEVER trusted on their own:
  - Every document is re-verified server-side before it is used
    as evidence: its source URL is re-fetched (SSRF-safe) and
    the fetched text must match the supplied excerpt, or mention
    the app / developer, or come from the developer's own host.
  - A platform document (Google's own policy) for a non-Google
    app is IRRELEVANT and is excluded entirely.
  - Only verified (or partial) documents are evidence. A partial
    document is INCOMPLETE evidence: a category it does not
    mention is "unknown", never a confirmed mismatch.
  - Missing documents are unknown (grey), never confirmed red.
  - User-supplied documents (manual link / pasted text) are
    never presented as confirmed official app practices. They
    are reported as unverified and are NOT sent to Gemini.
  - Findings are grouped by capability (one finding per
    category), so three storage permissions produce one finding,
    not three identical ones.
  - Gemini findings are validated: every finding must cite
    evidence that actually appears in the verified evidence or
    the permission data, and a "confirmed" finding is downgraded
    to "potential" when no complete verified document supports it.

Because the same verified evidence set is used for the progress
stages and for the final report, the two can no longer disagree
(the Snapchat bug: progress showed 0 unexplained / 7 unknown
while the report marked 5 permissions as confirmed high-risk).
"""

from __future__ import annotations

import re
from dataclasses import dataclass, field

from ..ai.gemini_client import GeminiClient, GeminiUnavailable, build_assessment_prompt
from ..discovery import parser as discovery_parser
from ..discovery.safe_fetch import fetch_url
from ..discovery.verifier import verify_document
from ..risk.scorer import CATEGORY_KEYWORDS, score_permissions
from .models import (
    AssessRequest,
    AssessResponse,
    DocumentInput,
    FindingOut,
    RecommendationOut,
    RiskItemOut,
)

# Policy-text keywords for data-practice checks. A match means the
# practice is MENTIONED in the policy — not that it happens. The
# absence of a match means "not mentioned", never "does not happen".
DATA_PRACTICE_KEYWORDS: dict[str, list[str]] = {
    "third-party sharing": ["third party", "third-party", "share with", "shared with"],
    "tracking": ["track", "tracking", "advertising identifier", "analytics"],
    "retention": ["retain", "retention", "store your data", "keep your data"],
    "deletion": ["delete", "deletion", "remove your data", "request deletion"],
}


def _norm(text: str) -> str:
    return re.sub(r"\s+", " ", text).strip().lower()


@dataclass
class VerifiedEvidence:
    """The single evidence set used by the whole assessment."""

    policy_text: str = ""
    terms_text: str = ""
    data_safety_text: str = ""
    # A verified (or partial) policy/terms document exists.
    policy_available: bool = False
    # At least one verified, complete (not truncated) document exists.
    policy_complete: bool = False
    policy_status: str = "unavailable"
    terms_status: str = "unavailable"
    # Documents that were supplied but excluded, with reasons.
    excluded: list[str] = field(default_factory=list)
    # User-supplied text that could not be verified (shown only
    # as unverified, never as confirmed evidence).
    unverified_text: str = ""


def server_verify_document(
    doc: DocumentInput,
    *,
    app_name: str,
    developer_name: str | None,
    package_name: str,
    fetcher=fetch_url,
) -> tuple[str, str, str]:
    """Re-verifies one client-supplied document server-side.

    Returns (status, detail, fetched_text). The fetched text is
    the evidence used downstream — never the client-supplied text
    on its own. A fetch failure, a platform document for an
    unrelated app, or a text mismatch all downgrade the document
    to unverified / irrelevant.
    """
    url = (doc.source_url or "").strip()
    if not url:
        return (
            "unverified",
            "No source link was supplied, so the document could not be re-checked.",
            "",
        )
    result = fetcher(url)
    if not result.ok:
        return (
            "unverified",
            f"The document link could not be re-loaded ({result.reason}), "
            "so it is treated as unconfirmed.",
            "",
        )
    parsed = discovery_parser.extract_text(result.text)
    fetched = parsed["text"]
    if not fetched.strip():
        return (
            "unverified",
            "The document link loaded but contained no readable text.",
            "",
        )
    host = discovery_parser.host_of(result.final_url or url)
    if host in discovery_parser.PLATFORM_HOSTS and not discovery_parser.is_google_developer(
        developer_name, package_name
    ):
        return (
            "irrelevant",
            "This is a platform document (Google's own policy or help "
            "page), not this app's policy, so it is not used as evidence.",
            "",
        )
    if result.truncated:
        return (
            "partial",
            "The document was re-loaded, but only part of it could be read.",
            fetched,
        )
    # Strongest check: the supplied excerpt actually appears in
    # the document that was just fetched.
    excerpt = _norm(doc.excerpt or doc.text or "")
    if len(excerpt) >= 40 and excerpt[:120] in _norm(fetched):
        return (
            "verified",
            "Re-loaded from its source link; the supplied excerpt matches the document.",
            fetched,
        )
    status, detail = verify_document(
        document_url=result.final_url or url,
        document_text=fetched,
        found_on="server re-check",
        app_name=app_name,
        developer_name=developer_name,
        developer_website=None,
        truncated=False,
        package_name=package_name,
    )
    return status, detail, fetched


def _collect_evidence(
    request: AssessRequest,
    verify_fn=None,
) -> VerifiedEvidence:
    """Builds the single verified evidence set for this request."""
    ev = VerifiedEvidence()
    verify = verify_fn or server_verify_document
    for label, doc in (("Privacy Policy", request.policy), ("Terms", request.terms)):
        if doc is None:
            continue
        supplied = (doc.text or doc.excerpt or "").strip()
        if doc.status in ("verified", "partial") and doc.source_url:
            status, detail, fetched = verify(
                doc,
                app_name=request.app_name,
                developer_name=request.developer_name,
                package_name=request.validated_package(),
            )
            if status in ("verified", "partial"):
                text = fetched or supplied
                if label == "Privacy Policy":
                    ev.policy_text = text
                    ev.policy_status = status
                else:
                    ev.terms_text = text
                    ev.terms_status = status
                ev.policy_available = True
                if status == "verified":
                    ev.policy_complete = True
            elif status == "irrelevant":
                ev.excluded.append(f"{label}: {detail}")
                if label == "Privacy Policy":
                    ev.policy_status = "irrelevant"
                else:
                    ev.terms_status = "irrelevant"
            else:
                ev.excluded.append(f"{label}: {detail}")
                if supplied:
                    ev.unverified_text += f"\n{supplied}"
                if label == "Privacy Policy":
                    ev.policy_status = "unverified"
                else:
                    ev.terms_status = "unverified"
        else:
            # No verifiable source: user-supplied or unavailable.
            if supplied:
                ev.unverified_text += f"\n{supplied}"
                ev.excluded.append(
                    f"{label}: supplied without a verifiable official "
                    "source, so it is shown as unconfirmed and is not "
                    "used as confirmed evidence."
                )
            if label == "Privacy Policy":
                ev.policy_status = doc.status or "unavailable"
            else:
                ev.terms_status = doc.status or "unavailable"
    if request.data_safety:
        ev.data_safety_text = (request.data_safety.text or request.data_safety.excerpt or "")
    return ev


def _grouped_findings(score: dict, ev: VerifiedEvidence) -> list[FindingOut]:
    """One finding per capability (category), not one per permission."""
    findings: list[FindingOut] = []
    grouped: dict[str, dict] = {}
    for item in score["items"]:
        if item["section"] not in ("red", "grey"):
            continue
        key = item["category"]
        entry = grouped.setdefault(
            key, {"section": item["section"], "permissions": [], "item": item}
        )
        entry["permissions"].append(item["permission"])
        # The worst section wins for the group.
        if item["section"] == "red":
            entry["section"] = "red"
    for category, entry in grouped.items():
        item = entry["item"]
        perms = entry["permissions"]
        perms_label = ", ".join(sorted({p.split(".")[-1] for p in perms}))
        if entry["section"] == "red":
            findings.append(
                FindingOut(
                    title=f"{category.title()} access is not explained by the policy",
                    severity="high",
                    kind="confirmed",
                    category=category,
                    detail=(
                        f"This app can {item['canAccess'].lower()} and the "
                        "permission is currently granted. The privacy policy "
                        "and terms were found, read and verified, but they do "
                        "not explain why the app needs this access. "
                        f"{item['whySensitive']} "
                        f"Permissions: {perms_label}."
                    ),
                    evidence=[
                        f"Granted (Android PackageManager): {perms_label}.",
                        "The verified policy and terms text does not "
                        f"mention {category}.",
                    ],
                    source="local",
                )
            )
        else:
            if ev.policy_available and not ev.policy_complete:
                reason = (
                    "The retrieved policy document was only partly read, "
                    "so the absence of an explanation is not proof of "
                    "anything — the evidence is incomplete."
                )
            elif ev.unverified_text.strip():
                reason = (
                    "Only an unverified document was supplied for this "
                    "app, so it cannot be treated as the developer's "
                    "official policy."
                )
            else:
                reason = (
                    "No privacy policy could be found to check. This is "
                    "insufficient evidence — it is not proof the app "
                    "is safe, and not proof it is unsafe."
                )
            findings.append(
                FindingOut(
                    title=f"{category.title()} access cannot be checked against a policy",
                    severity="medium",
                    kind="unknown",
                    category=category,
                    detail=(
                        f"This app can {item['canAccess'].lower()} and the "
                        f"permission is currently granted, but {reason} "
                        f"Permissions: {perms_label}."
                    ),
                    evidence=[
                        f"Granted (Android PackageManager): {perms_label}.",
                        "No verified privacy policy document was available.",
                    ],
                    source="local",
                )
            )
    return findings


def _data_practice_findings(ev: VerifiedEvidence) -> list[FindingOut]:
    findings: list[FindingOut] = []
    verified_text = f"{ev.policy_text}\n{ev.terms_text}"
    if verified_text.strip():
        combined = verified_text.lower()
        for practice, keywords in DATA_PRACTICE_KEYWORDS.items():
            matched = [k for k in keywords if k in combined]
            if matched:
                findings.append(
                    FindingOut(
                        title=f"The policy mentions {practice}",
                        severity="medium",
                        kind="potential",
                        category="policy",
                        detail=(
                            f"The verified policy or terms mention "
                            f"{practice} (words found: "
                            f"{', '.join(sorted(set(matched)))}). Read that "
                            "section to see exactly what it says it does."
                        ),
                        evidence=[f"Verified policy/terms text contains: {matched[0]}."],
                        source="local",
                    )
                )
            elif ev.policy_complete:
                findings.append(
                    FindingOut(
                        title=f"The policy does not mention {practice}",
                        severity="low",
                        kind="unknown",
                        category="policy",
                        detail=(
                            f"The verified policy and terms were read in "
                            f"full and do not mention {practice}. That does "
                            "not prove the app does not do it — only that "
                            "the complete documents do not say so."
                        ),
                        evidence=[
                            "The verified policy/terms text was searched "
                            f"for {practice} keywords; none were found."
                        ],
                        source="local",
                    )
                )
            else:
                findings.append(
                    FindingOut(
                        title=f"{practice}: could not be fully checked",
                        severity="low",
                        kind="unknown",
                        category="policy",
                        detail=(
                            f"The retrieved policy document was incomplete, "
                            f"so {practice} could not be fully checked. "
                            "The absence of a mention in a partial document "
                            "is not evidence either way."
                        ),
                        evidence=[
                            "The policy document was only partly retrieved."
                        ],
                        source="local",
                    )
                )
    if ev.unverified_text.strip():
        findings.append(
            FindingOut(
                title="A user-supplied document could not be verified",
                severity="low",
                kind="unknown",
                category="policy",
                detail=(
                    "A document was supplied by the user (a link or pasted "
                    "text) that could not be confirmed as this app's "
                    "official policy. Its statements are shown as "
                    "unconfirmed and are not used as confirmed evidence."
                ),
                evidence=["Document supplied by the user, status unverified."],
                source="local",
            )
        )
    return findings


def _local_recommendations(score: dict, policy_url: str | None) -> list[RecommendationOut]:
    recs: list[RecommendationOut] = []
    seen: set[str] = set()
    for item in score["items"]:
        if item["section"] in ("red", "orange") and item["category"] not in seen:
            seen.add(item["category"])
            cat = item["category"]
            recs.append(
                RecommendationOut(
                    title=f"Review {cat} access",
                    detail=(
                        f"{cat.title()} access is currently granted. "
                        f"{item['whySensitive']} Check whether the app "
                        "really needs it, in Android settings."
                    ),
                    action="settings",
                )
            )
    if policy_url:
        recs.append(
            RecommendationOut(
                title="Read the relevant privacy policy section",
                detail=(
                    "The policy section about data collection is the best "
                    "place to check what the app says it does with your "
                    "information."
                ),
                action="policy",
            )
        )
    elif not score.get("policy_available"):
        recs.append(
            RecommendationOut(
                title="No privacy policy was found",
                detail=(
                    "PrivacyLens could not find an official privacy policy "
                    "for this app. Be cautious about granting sensitive "
                    "permissions to an app with no published policy."
                ),
                action="settings",
            )
        )
    recs.append(
        RecommendationOut(
            title="Open Android application permission settings",
            detail=(
                "Review or change any permission yourself in the app's "
                "Android settings. PrivacyLens never changes permissions "
                "for you."
            ),
            action="settings",
        )
    )
    return recs


def _evidence_completeness(ev: VerifiedEvidence, data_safety_available: bool) -> tuple[int, str, str]:
    """Returns (percent, confidence, summary). Formula documented
    in docs/RISK_SCORING.md: verified policy 50, partial 25;
    verified terms 30, partial 15; data safety available 20."""
    percent = 0
    if ev.policy_status == "verified":
        percent += 50
    elif ev.policy_status == "partial":
        percent += 25
    if ev.terms_status == "verified":
        percent += 30
    elif ev.terms_status == "partial":
        percent += 15
    if data_safety_available:
        percent += 20
    if percent >= 80:
        confidence = "high"
    elif percent >= 40:
        confidence = "medium"
    else:
        confidence = "low"
    if ev.policy_complete:
        summary = (
            "The privacy policy and terms were verified from official "
            "sources, so the comparison is based on complete evidence."
        )
    elif ev.policy_available:
        summary = (
            "Only part of the official policy could be retrieved, so "
            "some checks are based on incomplete evidence."
        )
    elif ev.excluded:
        summary = (
            "The documents found could not be verified as this app's "
            "official policy, so they were excluded and the comparison "
            "is based on permissions only."
        )
    else:
        summary = (
            "No official privacy policy could be found, so the "
            "comparison is based on permissions only and missing "
            "evidence is reported as unknown."
        )
    return percent, confidence, summary


class AssessmentService:
    def __init__(self, gemini: GeminiClient | None = None, verify_fn=None) -> None:
        self._gemini = gemini
        # Injectable for tests: (doc, *, app_name, developer_name,
        # package_name) -> (status, detail, fetched_text).
        self._verify_fn = verify_fn

    def assess(self, request: AssessRequest) -> AssessResponse:
        package = request.validated_package()
        ev = _collect_evidence(request, self._verify_fn)
        data_safety_available = bool(
            request.data_safety
            and request.data_safety.status in ("verified", "partial")
            and (request.data_safety.text or request.data_safety.excerpt)
        )
        data_safety_text = (
            (request.data_safety.text or request.data_safety.excerpt or "")
            if request.data_safety
            else ""
        )
        permissions = [
            {
                "name": p.name,
                "granted": p.granted,
                "protectionLevel": p.protectionLevel,
            }
            for p in request.permissions
        ]
        score = score_permissions(
            permissions,
            policy_text=ev.policy_text,
            terms_text=ev.terms_text,
            policy_available=ev.policy_available,
            policy_complete=ev.policy_complete,
        )
        score["policy_available"] = ev.policy_available

        # Group items by category for the response: each item lists
        # all permissions of its capability group.
        by_category: dict[str, list[str]] = {}
        for item in score["items"]:
            by_category.setdefault(item["category"], []).append(item["permission"])

        findings = _grouped_findings(score, ev)
        findings.extend(_data_practice_findings(ev))
        recommendations = _local_recommendations(
            score,
            request.policy.source_url if request.policy else None,
        )

        ai_status: str = "disabled"
        ai_model: str | None = None
        ai_summary: str | None = None
        ai_reason: str | None = None

        if not request.ai_consent:
            ai_status = "not_consented"
            ai_reason = (
                "You did not approve sending this app's data to Gemini, "
                "so no AI analysis was run. The local analysis below is "
                "complete."
            )
        elif self._gemini is None or not self._gemini.enabled:
            ai_status = "disabled"
            ai_reason = (
                "Gemini is not configured on this backend (no API key), "
                "so no AI analysis was run. The local analysis below is "
                "complete."
            )
        else:
            ai_status = "unavailable"
            ai_model = self._gemini.model
            permissions_summary = "\n".join(
                f"- {p['name']} (granted={p['granted']}, "
                f"protection={p['protectionLevel']})"
                for p in permissions
            ) or "(no permissions reported)"
            # Gemini receives ONLY verified evidence. Unverified /
            # user-supplied documents are never sent to Gemini.
            prompt = build_assessment_prompt(
                app_name=request.app_name,
                package_name=package,
                permissions_summary=permissions_summary,
                policy_text=ev.policy_text,
                terms_text=ev.terms_text,
                data_safety=data_safety_text,
                local_score=score["score"],
                local_level=score["level"],
                language=request.language,
            )
            try:
                parsed = self._gemini.generate_assessment(prompt)
                ai_findings, discarded = self._validate_ai_findings(
                    parsed.get("findings", []),
                    evidence_text=f"{ev.policy_text}\n{ev.terms_text}\n{data_safety_text}",
                    permissions_summary=permissions_summary,
                    policy_complete=ev.policy_complete,
                )
                findings.extend(ai_findings)
                for raw in parsed.get("recommendations", []):
                    if isinstance(raw, str) and raw.strip():
                        recommendations.append(
                            RecommendationOut(
                                title=raw.strip()[:120],
                                detail="Suggested by Gemini, based on the evidence above.",
                                action="settings",
                            )
                        )
                ai_status = "available"
                ai_summary = str(parsed.get("summary", "")).strip() or None
                if discarded:
                    note = (
                        f" {discarded} Gemini finding(s) could not be matched "
                        "to the evidence, so they were not shown."
                    )
                    ai_summary = (ai_summary or "") + note
            except GeminiUnavailable as exc:
                ai_status = "unavailable"
                ai_reason = exc.reason

        if score["score"] <= 24:
            summary = (
                f"{request.app_name} currently has little access to private "
                "information. Review the sections below for the details."
            )
        elif score["score"] <= 49:
            summary = (
                f"{request.app_name} has some access to private information. "
                "The red and orange sections below are worth a quick look."
            )
        elif score["score"] <= 74:
            summary = (
                f"{request.app_name} has a lot of access to private "
                "information. Review the red sections below."
            )
        else:
            summary = (
                f"{request.app_name} has very broad access to private "
                "information. Review the red sections below carefully."
            )

        _, confidence, evidence_summary = _evidence_completeness(ev, data_safety_available)

        return AssessResponse(
            package_name=package,
            app_name=request.app_name,
            score=score["score"],
            level=score["level"],
            items=[
                RiskItemOut(**item, permissions=by_category.get(item["category"], [item["permission"]]))
                for item in score["items"]
            ],
            findings=findings,
            recommendations=recommendations,
            policy_available=ev.policy_available,
            ai_status=ai_status,  # type: ignore[arg-type]
            ai_model=ai_model,
            ai_summary=ai_summary,
            ai_reason=ai_reason,
            summary=summary,
            evidence_confidence=confidence,
            evidence_summary=evidence_summary,
            policy_status=ev.policy_status,
            terms_status=ev.terms_status,
            excluded_documents=ev.excluded,
        )

    @staticmethod
    def _validate_ai_findings(
        raw_findings,
        *,
        evidence_text: str,
        permissions_summary: str,
        policy_complete: bool,
    ) -> tuple[list[FindingOut], int]:
        """Validates Gemini findings against the real evidence.

        - Every finding must cite at least one piece of evidence
          that actually appears in the verified evidence text or
          in the permission data. Otherwise it is discarded.
        - A "confirmed" finding is downgraded to "potential" when
          no complete verified document supports it, so Gemini
          cannot turn unknown evidence into a confirmed fact.
        Returns (kept findings, number discarded).
        """
        evidence_low = _norm(evidence_text)
        perms_low = permissions_summary.lower()
        kept: list[FindingOut] = []
        discarded = 0
        if not isinstance(raw_findings, list):
            return kept, 0
        for raw in raw_findings:
            if not isinstance(raw, dict):
                discarded += 1
                continue
            title = str(raw.get("title", "")).strip()
            detail = str(raw.get("detail", "")).strip()
            if not title or not detail:
                discarded += 1
                continue
            severity = raw.get("severity") if raw.get("severity") in ("low", "medium", "high") else "medium"
            kind = raw.get("kind") if raw.get("kind") in ("confirmed", "potential", "unknown") else "potential"
            evidence = raw.get("evidence")
            if not isinstance(evidence, list) or not evidence:
                discarded += 1
                continue
            evidence_strs = [str(e) for e in evidence][:5]
            # At least one cited piece must be found in the real
            # evidence (a quote of 8+ chars) or name a real
            # permission / category.
            cited = False
            for piece in evidence_strs:
                piece_low = piece.lower().strip()
                if len(piece_low) >= 8 and piece_low in evidence_low:
                    cited = True
                    break
                if any(
                    cat in piece_low
                    for cat in CATEGORY_KEYWORDS
                    if CATEGORY_KEYWORDS[cat]
                ):
                    cited = True
                    break
                if "permission" in piece_low and any(
                    name.lower() in piece_low or name.split(".")[-1].lower() in piece_low
                    for name in perms_low.splitlines()
                ):
                    cited = True
                    break
            if not cited:
                discarded += 1
                continue
            if kind == "confirmed" and not policy_complete:
                kind = "potential"
                detail += (
                    " (Note: this was downgraded from 'confirmed' — no "
                    "complete verified policy supports it as a fact.)"
                )
            kept.append(
                FindingOut(
                    title=title,
                    severity=severity,
                    kind=kind,
                    category=str(raw.get("category", "")),
                    detail=detail,
                    evidence=evidence_strs,
                    source="gemini",
                )
            )
        return kept, discarded
