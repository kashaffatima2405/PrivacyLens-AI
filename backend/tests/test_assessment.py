"""Tests for POST /assess and the assessment service (Phase 4).

Covers: consent enforcement (403 without consent, 422 with an
inventory field), local scoring without Gemini, Gemini unavailable
fallback (local analysis still complete), invalid AI findings
discarded, and missing-policy evidence staying unknown.
"""

import json

from fastapi.testclient import TestClient

from app.ai.gemini_client import GeminiClient
from app.assessment.models import AssessRequest
from app.assessment.service import AssessmentService
from app.main import app

client = TestClient(app)


def _body(**overrides):
    body = {
        "package_name": "com.example.test",
        "app_name": "Test App",
        "consent": True,
        "ai_consent": False,
        "permissions": [
            {
                "name": "android.permission.ACCESS_FINE_LOCATION",
                "granted": True,
                "protectionLevel": "dangerous",
            },
            {
                "name": "android.permission.INTERNET",
                "granted": True,
                "protectionLevel": "normal",
            },
        ],
    }
    body.update(overrides)
    return body


def test_assess_requires_consent():
    response = client.post("/assess", json=_body(consent=False))
    assert response.status_code == 403


def test_assess_rejects_inventory_field():
    body = _body()
    body["installed_apps"] = ["com.a", "com.b"]
    response = client.post("/assess", json=body)
    assert response.status_code == 422


def test_assess_rejects_bad_package():
    response = client.post("/assess", json=_body(package_name="not a package!"))
    assert response.status_code == 400


def test_assess_local_only_when_no_ai_consent():
    response = client.post("/assess", json=_body())
    assert response.status_code == 200
    data = response.json()
    # Location (15) + Internet normal (0) = 15, Low.
    assert data["score"] == 15
    assert data["level"] == "Low"
    assert data["ai_status"] == "not_consented"
    assert data["ai_model"] is None
    # No policy -> the location item is grey (unknown evidence).
    location = [i for i in data["items"] if i["category"] == "location"][0]
    assert location["section"] == "grey"
    assert any(f["kind"] == "unknown" for f in data["findings"])
    assert len(data["recommendations"]) >= 1
    assert data["summary"]


def _stub_verify(fetched_text):
    """Test stub for server-side verification: the document is
    confirmed as the fetched text says. In production the default
    verifier re-fetches the source URL."""

    def verify(doc, *, app_name, developer_name, package_name):
        return ("verified", "Verified (test stub).", fetched_text)

    return verify


def test_assess_with_policy_explaining_location():
    # Service-level: the backend re-verifies the document
    # server-side (stubbed here); the client-supplied status alone
    # is not trusted.
    service = AssessmentService(verify_fn=_stub_verify(
        "We collect your location to show nearby places."
    ))
    body = _body(
        policy={
            "status": "verified",
            "source_url": "https://example.com/privacy",
            "text": "We collect your location to show nearby places.",
        }
    )
    result = service.assess(AssessRequest(**body))
    location = [i for i in result.items if i.category == "location"][0]
    assert location.section == "orange"
    assert location.policyExplains is True
    assert result.policy_status == "verified"
    assert result.evidence_confidence in ("medium", "high")


def test_assess_with_silent_policy_is_red():
    service = AssessmentService(verify_fn=_stub_verify(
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
    location = [i for i in result.items if i.category == "location"][0]
    assert location.section == "red"
    assert any(
        f.kind == "confirmed" and "location" in f.title.lower()
        for f in result.findings
    )


def test_assess_gemini_failure_keeps_local_analysis():
    service = AssessmentService(
        gemini=GeminiClient(
            api_key="fake-key",
            generate_fn=lambda prompt: (_ for _ in ()).throw(
                RuntimeError("429 RESOURCE_EXHAUSTED")
            ),
        )
    )
    request = AssessRequest(**_body(ai_consent=True))
    result = service.assess(request)
    assert result.ai_status == "unavailable"
    assert "rate-limited" in (result.ai_reason or "")
    assert result.score == 15
    assert len(result.findings) >= 1


def test_assess_gemini_invalid_findings_discarded():
    payload = json.dumps(
        {
            "summary": "ok",
            "findings": [
                {"title": "", "detail": ""},  # empty: discarded
                {
                    "title": "No evidence finding",
                    "severity": "high",
                    "kind": "confirmed",
                    "detail": "Something bad.",
                    "evidence": [],  # no evidence: discarded
                },
                {
                    "title": "Real finding",
                    "severity": "medium",
                    "kind": "potential",
                    "category": "location",
                    "detail": "Location is shared with partners.",
                    "evidence": ["Policy says location is shared."],
                },
            ],
            "recommendations": ["Review location access."],
        }
    )
    service = AssessmentService(
        gemini=GeminiClient(api_key="fake-key", generate_fn=lambda prompt: payload)
    )
    request = AssessRequest(**_body(ai_consent=True))
    result = service.assess(request)
    assert result.ai_status == "available"
    gemini_findings = [f for f in result.findings if f.source == "gemini"]
    assert len(gemini_findings) == 1
    assert gemini_findings[0].title == "Real finding"
    assert any(r.title == "Review location access." for r in result.recommendations)


def test_assess_never_leaks_api_key():
    response = client.post("/assess", json=_body(ai_consent=True))
    body = response.text
    assert "GEMINI_API_KEY" not in body
    assert "fake-key" not in body
