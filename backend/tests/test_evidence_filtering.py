"""Regression tests for the Phase 4-corrections evidence bug.

The Snapchat case: the progress screen correctly showed "No
official policy document found, 0 unexplained, 7 unknown", but
the final report marked camera, microphone, contacts, location
and storage as CONFIRMED high-risk access unexplained by the
policy — because service.py used unverified / unrelated document
text as evidence. These tests pin the corrected behaviour:
  - unverified documents are never confirmed evidence,
  - missing documents are unknown, not confirmed mismatches,
  - partial documents are incomplete evidence, not red,
  - client-supplied verification flags are not trusted without
    server-side verification,
  - findings are grouped by capability (one storage finding, not
    three), and progress-stage results match the final report.
"""

import json

from app.ai.gemini_client import GeminiClient
from app.assessment.models import AssessRequest
from app.assessment.service import AssessmentService


def _body(**overrides):
    body = {
        "package_name": "com.snapchat.android",
        "app_name": "Snapchat",
        "consent": True,
        "ai_consent": False,
        "permissions": [
            {"name": "android.permission.CAMERA", "granted": True, "protectionLevel": "dangerous"},
            {"name": "android.permission.RECORD_AUDIO", "granted": True, "protectionLevel": "dangerous"},
            {"name": "android.permission.READ_CONTACTS", "granted": True, "protectionLevel": "dangerous"},
            {"name": "android.permission.ACCESS_FINE_LOCATION", "granted": True, "protectionLevel": "dangerous"},
            {"name": "android.permission.READ_MEDIA_IMAGES", "granted": True, "protectionLevel": "dangerous"},
            {"name": "android.permission.READ_MEDIA_VIDEO", "granted": True, "protectionLevel": "dangerous"},
            {"name": "android.permission.READ_EXTERNAL_STORAGE", "granted": True, "protectionLevel": "dangerous"},
        ],
    }
    body.update(overrides)
    return body


def _verify_ok(fetched_text):
    def verify(doc, *, app_name, developer_name, package_name):
        return ("verified", "Verified (test stub).", fetched_text)

    return verify


def _verify_fails(doc, *, app_name, developer_name, package_name):
    return (
        "unverified",
        "The document could not be re-verified (test stub).",
        "",
    )


def test_unverified_google_platform_doc_is_excluded():
    # The exact Snapchat bug: a Google platform policy supplied as
    # the app's policy must not produce confirmed red findings.
    service = AssessmentService(verify_fn=_verify_fails)
    body = _body(
        policy={
            "status": "verified",  # client claims verified — not trusted
            "source_url": "https://policies.google.com/privacy",
            "text": "Google Privacy Policy. We collect location and camera data.",
        }
    )
    result = service.assess(AssessRequest(**body))
    assert result.policy_available is False
    assert result.policy_status == "unverified"
    assert result.excluded_documents
    # Every granted sensitive permission is unknown (grey), none red.
    assert all(i.section == "grey" for i in result.items if i.granted and i.protectionLevel == "dangerous")
    assert not any(
        f.kind == "confirmed" and f.category in ("camera", "microphone", "contacts", "location", "storage")
        for f in result.findings
    )
    # Progress-stage consistency: the report agrees with "0
    # unexplained, 7 unknown" — no confirmed mismatch findings.
    assert not any(f.title.startswith("Camera access is not explained") for f in result.findings)


def test_missing_policy_produces_unknown_not_confirmed():
    service = AssessmentService()
    result = service.assess(AssessRequest(**_body()))
    assert result.policy_available is False
    assert all(i.section == "grey" for i in result.items if i.granted)
    assert all(f.kind == "unknown" for f in result.findings if f.category != "policy")
    assert result.evidence_confidence == "low"


def test_partial_document_is_incomplete_not_red():
    # A verified but truncated policy that does not mention the
    # category is incomplete evidence — grey, never red.
    service = AssessmentService(
        verify_fn=lambda doc, **kw: ("partial", "Partial (test stub).", "We collect your name only.")
    )
    body = _body(
        policy={
            "status": "partial",
            "source_url": "https://example.com/privacy",
            "text": "We collect your name only.",
        }
    )
    result = service.assess(AssessRequest(**body))
    assert result.policy_available is True
    assert all(i.section == "grey" for i in result.items if i.granted)
    assert not any(f.kind == "confirmed" for f in result.findings)


def test_duplicate_storage_findings_are_grouped():
    service = AssessmentService(verify_fn=_verify_ok(
        "We collect your name and email address only."
    ))
    body = _body(
        policy={
            "status": "verified",
            "source_url": "https://example.com/privacy",
            "text": "We collect your name and email address only.",
        }
    )
    result = service.assess(AssessRequest(**body))
    storage_findings = [f for f in result.findings if f.category == "storage"]
    # Three storage permissions (images, video, external storage)
    # produce ONE finding that lists all three.
    assert len(storage_findings) == 1
    assert "READ_MEDIA_IMAGES" in storage_findings[0].detail


def test_gemini_confirmed_is_downgraded_without_verified_evidence():
    payload = json.dumps({
        "summary": "ok",
        "findings": [
            {
                "title": "Camera data is sold",
                "severity": "high",
                "kind": "confirmed",
                "category": "camera",
                "detail": "The app sells camera data.",
                "evidence": ["Camera permission is granted."],
            }
        ],
        "recommendations": [],
    })
    service = AssessmentService(
        gemini=GeminiClient(api_key="x", generate_fn=lambda prompt: payload)
    )
    result = service.assess(AssessRequest(**_body(ai_consent=True)))
    gemini_findings = [f for f in result.findings if f.source == "gemini"]
    assert len(gemini_findings) == 1
    # No complete verified policy exists, so "confirmed" must not
    # survive: it is downgraded to "potential".
    assert gemini_findings[0].kind == "potential"
    assert "downgraded" in gemini_findings[0].detail


def test_gemini_finding_without_real_evidence_is_discarded():
    payload = json.dumps({
        "summary": "ok",
        "findings": [
            {
                "title": "Secret data theft",
                "severity": "high",
                "kind": "confirmed",
                "category": "camera",
                "detail": "The app steals your photos.",
                "evidence": ["A secret internal report says so."],
            }
        ],
        "recommendations": [],
    })
    service = AssessmentService(
        gemini=GeminiClient(api_key="x", generate_fn=lambda prompt: payload)
    )
    result = service.assess(AssessRequest(**_body(ai_consent=True)))
    gemini_findings = [f for f in result.findings if f.source == "gemini"]
    assert gemini_findings == []
    assert result.ai_status == "available"


def test_progress_and_report_agree_on_unknown_count():
    # The Snapchat progress screen showed 0 unexplained / 7 unknown.
    # The final report must show the same: 0 red items, 7 grey items.
    service = AssessmentService()
    result = service.assess(AssessRequest(**_body()))
    red = [i for i in result.items if i.section == "red"]
    grey = [i for i in result.items if i.section == "grey"]
    assert len(red) == 0
    assert len(grey) == 7
    unknown_findings = [f for f in result.findings if f.kind == "unknown"]
    assert unknown_findings  # one per capability group


def test_indrive_foreground_service_score():
    # inDrive physical test: 52 requested, 36 allowed, 16 not
    # allowed, 11 runtime, 34 auto-granted, 1 sensitive allowed,
    # score 2/100. The sensitive permission is POST_NOTIFICATIONS
    # (weight 2); foreground-service microphone/location must add 0.
    service = AssessmentService()
    body = {
        "package_name": "com.indrive",
        "app_name": "inDrive",
        "consent": True,
        "ai_consent": False,
        "permissions": [
            {"name": "android.permission.POST_NOTIFICATIONS", "granted": True, "protectionLevel": "dangerous"},
            {"name": "android.permission.FOREGROUND_SERVICE_MICROPHONE", "granted": True, "protectionLevel": "normal"},
            {"name": "android.permission.FOREGROUND_SERVICE_LOCATION", "granted": True, "protectionLevel": "normal"},
            {"name": "android.permission.ACCESS_FINE_LOCATION", "granted": False, "protectionLevel": "dangerous"},
            {"name": "android.permission.RECORD_AUDIO", "granted": False, "protectionLevel": "dangerous"},
            {"name": "android.permission.INTERNET", "granted": True, "protectionLevel": "normal"},
        ],
    }
    result = service.assess(AssessRequest(**body))
    assert result.score == 2
    assert result.level == "Low"
    mic = [i for i in result.items if i.permission == "android.permission.FOREGROUND_SERVICE_MICROPHONE"][0]
    assert mic.category == "foreground_service"
    assert mic.weight == 0
    assert "does not by itself" in mic.policyNote
