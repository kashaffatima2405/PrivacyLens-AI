"""Backend tests — Phase 1.

These are the only backend tests in Phase 1, because the backend
only has two endpoints. They run with pytest and need no network,
no database and no API key.
"""

from fastapi.testclient import TestClient

from app.main import app

client = TestClient(app)


def test_health_returns_ok():
    response = client.get("/health")
    assert response.status_code == 200
    body = response.json()
    assert body["status"] == "ok"
    assert body["service"] == "privacylens-backend"
    assert body["version"] == "0.7.0-premium"


def test_root_returns_service_info():
    response = client.get("/")
    assert response.status_code == 200
    body = response.json()
    assert body["service"] == "privacylens-backend"
    assert body["phase"] == "9"
    assert body["status"] == "ok"


def test_unknown_route_returns_404():
    response = client.get("/does-not-exist")
    assert response.status_code == 404


def test_health_has_no_extra_secrets():
    # The health response must never leak keys or config.
    response = client.get("/health")
    body = response.json()
    assert "key" not in str(body).lower()
    assert "token" not in str(body).lower()
