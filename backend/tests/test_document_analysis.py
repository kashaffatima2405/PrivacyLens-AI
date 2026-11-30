"""Tests for the Phase 5 document scanner backend (POST
/analyze-document) and the Phase 6 Gemini client corrections.

Covers: consent enforcement, the 20,000-character size limit,
local keyword findings (including suspicious credential requests),
AI-disabled fallback, truncated / malformed Gemini replies, and
bounded retries (transient errors retried once, auth errors never).
"""

import json

import pytest
from fastapi.testclient import TestClient

from app.ai.gemini_client import GeminiClient, GeminiUnavailable, _salvage_json
from app.documents.models import AnalyzeDocumentRequest
from app.documents.service import DocumentService
from app.main import app

client = TestClient(app)


def _request(**kw):
    body = {
        "title": "Test document",
        "kind": "text",
        "text": "This privacy policy says we collect your location and share it with third parties.",
        "consent": True,
        "ai_consent": False,
    }
    body.update(kw)
    return body


def test_analyze_requires_consent():
    response = client.post("/analyze-document", json=_request(consent=False))
    assert response.status_code == 403


def test_analyze_rejects_oversized_text():
    response = client.post("/analyze-document", json=_request(text="x" * 20001))
    assert response.status_code == 422  # Pydantic max_length


def test_analyze_local_findings_only_without_ai_consent():
    response = client.post("/analyze-document", json=_request())
    assert response.status_code == 200
    data = response.json()
    assert data["ai_status"] == "not_consented"
    assert data["transmitted_chars"] == len(_request()["text"])
    titles = [f["title"] for f in data["findings"]]
    assert any("tracking" in t.lower() or "sharing" in t.lower() or "collect" in t.lower() for t in titles)
    assert all(f["source"] == "local" for f in data["findings"])


def test_suspicious_credential_request_is_flagged():
    service = DocumentService()
    result = service.analyze(AnalyzeDocumentRequest(**_request(
        text="To continue, enter your password and the one-time code we sent you.",
    )))
    suspicious = [f for f in result.findings if f.category == "suspicious"]
    assert len(suspicious) == 1
    assert suspicious[0].severity == "high"
    assert suspicious[0].kind == "potential"  # never "confirmed"


def test_no_privacy_statements_found_is_honest():
    service = DocumentService()
    result = service.analyze(AnalyzeDocumentRequest(**_request(
        text="The weather today is sunny and warm.",
    )))
    assert result.findings == []
    assert "No privacy-related statements" in result.summary


def test_analyze_ai_disabled_falls_back_to_local():
    service = DocumentService(gemini=GeminiClient(api_key=None))
    result = service.analyze(AnalyzeDocumentRequest(**_request(ai_consent=True)))
    assert result.ai_status == "disabled"
    assert result.findings  # local findings still complete


def test_gemini_document_finding_must_quote_the_text():
    payload = json.dumps({
        "summary": "ok",
        "findings": [
            {
                "title": "Invented claim",
                "severity": "high",
                "kind": "confirmed",
                "detail": "The document sells your data.",
                "evidence": ["A secret clause says so."],
            },
            {
                "title": "Location sharing",
                "severity": "medium",
                "kind": "potential",
                "detail": "The text says location is shared.",
                "evidence": ["share it with third parties"],
            },
        ],
        "recommendations": [],
    })
    service = DocumentService(
        gemini=GeminiClient(api_key="x", generate_fn=lambda prompt: payload)
    )
    result = service.analyze(AnalyzeDocumentRequest(**_request(ai_consent=True)))
    gemini_findings = [f for f in result.findings if f.source == "gemini"]
    assert len(gemini_findings) == 1
    assert gemini_findings[0].title == "Location sharing"
    # A document review can never "confirm" a practice.
    assert gemini_findings[0].kind == "potential"


# --- Gemini client corrections (Phase 4-corrections) ---


def test_truncated_json_is_salvaged_when_complete():
    # The 2048-token failure mode: a reply cut off mid-object.
    raw = json.dumps({"summary": "ok", "findings": [{"title": "T", "detail": "D"}]})
    cut = raw[:-3]  # remove the closing "}]}"
    client = GeminiClient(api_key="x", generate_fn=lambda prompt: cut)
    result = client.generate_assessment("hello")
    assert result["summary"] == "ok"
    assert client.last_diagnostics["truncated"] is True


def test_garbage_is_discarded_not_invented():
    assert _salvage_json("not json at all") is None
    assert _salvage_json("") is None
    client = GeminiClient(api_key="x", generate_fn=lambda prompt: "not json at all")
    with pytest.raises(GeminiUnavailable):
        client.generate_assessment("hello")


def test_transient_error_is_retried_once_then_succeeds():
    calls = {"n": 0}
    payload = json.dumps({"summary": "ok", "findings": []})

    def flaky(prompt):
        calls["n"] += 1
        if calls["n"] == 1:
            raise RuntimeError("429 RESOURCE_EXHAUSTED: quota exceeded")
        return payload

    client = GeminiClient(api_key="x", generate_fn=flaky)
    result = client.generate_assessment("hello")
    assert result["summary"] == "ok"
    assert calls["n"] == 2
    assert client.last_diagnostics["attempts"] == 2


def test_auth_error_is_not_retried():
    calls = {"n": 0}

    def bad_key(prompt):
        calls["n"] += 1
        raise RuntimeError("401 API key not valid")

    client = GeminiClient(api_key="x", generate_fn=bad_key)
    with pytest.raises(GeminiUnavailable) as excinfo:
        client.generate_assessment("hello")
    assert calls["n"] == 1
    assert "configured key" in excinfo.value.reason


def test_diagnostics_record_response_length():
    payload = json.dumps({"summary": "ok", "findings": []})
    client = GeminiClient(api_key="x", generate_fn=lambda prompt: payload)
    client.generate_assessment("hello")
    assert client.last_diagnostics["response_length"] == len(payload)
    assert client.last_diagnostics["truncated"] is False
    assert "prompt" not in str(client.last_diagnostics)
