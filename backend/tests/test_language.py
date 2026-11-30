"""Phase 8 — bilingual Gemini language tests.

Pins:
- POST /assess and POST /analyze-document accept a ``language``
  field ("en" | "ur" | "ur-roman"), default "en".
- An invalid language is rejected (422).
- The prompt sent to Gemini contains the language instruction
  for "ur" and "ur-roman", and none for "en".
- Local analysis is unchanged by the language choice.
"""

from __future__ import annotations

import json

import pytest
from fastapi.testclient import TestClient

from app.ai.gemini_client import LANGUAGE_INSTRUCTIONS, build_assessment_prompt, build_document_prompt
from app.main import app


@pytest.fixture(scope="module")
def client() -> TestClient:
    return TestClient(app)


def _assess_body(**overrides):
    body = {
        "package_name": "com.example.test",
        "app_name": "Test App",
        "consent": True,
        "ai_consent": True,
        "permissions": [
            {"name": "android.permission.CAMERA", "granted": True, "protectionLevel": "dangerous"},
        ],
    }
    body.update(overrides)
    return body


def test_assessment_prompt_has_urdu_instruction():
    prompt = build_assessment_prompt(
        app_name="Test",
        package_name="com.example.test",
        permissions_summary="- CAMERA",
        policy_text="",
        terms_text="",
        data_safety="",
        local_score=12,
        local_level="Low",
        language="ur",
    )
    assert "Urdu" in prompt
    assert "Urdu script" in prompt


def test_assessment_prompt_roman_urdu_instruction():
    prompt = build_assessment_prompt(
        app_name="Test",
        package_name="com.example.test",
        permissions_summary="- CAMERA",
        policy_text="",
        terms_text="",
        data_safety="",
        local_score=12,
        local_level="Low",
        language="ur-roman",
    )
    assert "Roman Urdu" in prompt


def test_assessment_prompt_english_has_no_language_note():
    prompt = build_assessment_prompt(
        app_name="Test",
        package_name="com.example.test",
        permissions_summary="- CAMERA",
        policy_text="",
        terms_text="",
        data_safety="",
        local_score=12,
        local_level="Low",
        language="en",
    )
    assert "LANGUAGE:" not in prompt


def test_document_prompt_has_urdu_instruction():
    prompt = build_document_prompt(
        title="Doc", kind="text", text="We collect your location.", language="ur"
    )
    assert "Urdu" in prompt
    assert LANGUAGE_INSTRUCTIONS["ur"] in prompt


def test_assess_accepts_language_and_scores_locally(client: TestClient):
    resp = client.post("/assess", json=_assess_body(language="ur"))
    assert resp.status_code == 200, resp.text
    body = resp.json()
    # No key configured here: local analysis only, but the request
    # itself is accepted and scored.
    assert body["score"] == 12
    assert body["level"] == "Low"
    assert body["ai_status"] in ("disabled", "unavailable", "not_consented")


def test_assess_rejects_invalid_language(client: TestClient):
    resp = client.post("/assess", json=_assess_body(language="fr"))
    assert resp.status_code == 422


def test_analyze_document_accepts_language(client: TestClient):
    resp = client.post(
        "/analyze-document",
        json={
            "title": "Doc",
            "kind": "text",
            "text": "We collect your location for ads.",
            "consent": True,
            "ai_consent": False,
            "language": "ur-roman",
        },
    )
    assert resp.status_code == 200, resp.text
    body = resp.json()
    assert body["ai_status"] in ("disabled", "unavailable", "not_consented")
    assert body["transmitted_chars"] > 0


def test_analyze_document_rejects_invalid_language(client: TestClient):
    resp = client.post(
        "/analyze-document",
        json={
            "title": "Doc",
            "kind": "text",
            "text": "Hello.",
            "consent": True,
            "ai_consent": False,
            "language": "de",
        },
    )
    assert resp.status_code == 422
