"""Tests for the Phase 6 rate limiter (POST /discover, /assess,
/analyze-document). The limiter is in-memory and per client IP;
tests lower the limit through settings and restore it afterwards.
"""

from fastapi.testclient import TestClient

from app.config import settings
from app.main import app, _request_log

client = TestClient(app)


def _body():
    return {
        "package_name": "com.example.test",
        "app_name": "Test App",
        "consent": True,
        "ai_consent": False,
        "permissions": [],
    }


def test_rate_limit_blocks_after_limit():
    old_limit = settings.rate_limit_per_minute
    _request_log.clear()
    settings.rate_limit_per_minute = 3
    try:
        for _ in range(3):
            response = client.post("/assess", json=_body())
            assert response.status_code == 200
        response = client.post("/assess", json=_body())
        assert response.status_code == 429
        assert response.headers.get("Retry-After") == "60"
        assert "Too many requests" in response.text
    finally:
        settings.rate_limit_per_minute = old_limit
        _request_log.clear()


def test_rate_limit_does_not_block_get_endpoints():
    old_limit = settings.rate_limit_per_minute
    _request_log.clear()
    settings.rate_limit_per_minute = 1
    try:
        for _ in range(3):
            response = client.get("/health")
            assert response.status_code == 200
    finally:
        settings.rate_limit_per_minute = old_limit
        _request_log.clear()
