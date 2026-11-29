"""Policy discovery tests — Phase 3.

The discovery service is tested with a fake fetcher (canned HTML,
no network), so the Play Store investigation, the manual fallback
and the failure paths are all exercised offline. The API-level
tests use the real service with the same fake pages replaced by
the real fetcher only for the consent / validation paths, which
do not fetch anything.
"""

from fastapi.testclient import TestClient

from app.discovery.discovery import DiscoveryService
from app.discovery.models import DiscoverRequest
from app.discovery.safe_fetch import FetchResult
from app.main import app

PLAY_HTML = """
<html><head><title>Test App - Apps on Google Play</title></head>
<body>
<p>Test App by Example Dev. A useful app.</p>
<a href="https://example.com/privacy">Privacy Policy</a>
<a href="https://example.com/terms">Terms of Service</a>
<a href="https://example.com/">Developer website</a>
</body></html>
"""

POLICY_HTML = """
<html><head><title>Privacy Policy</title></head>
<body><p>This is the Privacy Policy for Test App by Example Dev.
We collect nothing. We share nothing.</p></body></html>
"""

TERMS_HTML = """
<html><head><title>Terms</title></head>
<body><p>These are the Terms of Service for Test App by Example Dev.
Use the app nicely.</p></body></html>
"""


def _fake_fetch(url: str) -> FetchResult:
    if "play.google.com" in url:
        return FetchResult(ok=True, url=url, final_url=url, text=PLAY_HTML)
    if url == "https://example.com/privacy":
        return FetchResult(ok=True, url=url, final_url=url, text=POLICY_HTML)
    if url == "https://example.com/terms":
        return FetchResult(ok=True, url=url, final_url=url, text=TERMS_HTML)
    if url == "https://example.com/":
        return FetchResult(ok=True, url=url, final_url=url, text=PLAY_HTML)
    return FetchResult(ok=False, url=url, reason="Not found (fake).")


def _request(**kw):
    base = {
        "package_name": "com.example.testapp",
        "app_name": "Test App",
        "consent": True,
    }
    base.update(kw)
    return DiscoverRequest(**base)


def test_discover_happy_path_verifies_both_documents():
    service = DiscoveryService(fetcher=_fake_fetch)
    result = service.discover(_request())
    assert result.play_store_url.startswith(
        "https://play.google.com/store/apps/details?id=com.example.testapp"
    )
    assert result.privacy_policy.status == "verified"
    assert result.privacy_policy.source_url == "https://example.com/privacy"
    assert "We collect nothing" in (result.privacy_policy.excerpt or "")
    assert result.terms.status == "verified"
    assert result.terms.source_url == "https://example.com/terms"
    # Data Safety is JavaScript-rendered: honestly unavailable.
    assert result.data_safety.status == "unavailable"
    assert "JavaScript" in result.data_safety.detail
    keys = [step.key for step in result.steps]
    assert keys == ["app_info", "privacy_policy", "terms", "data_safety"]
    assert result.summary


def test_discover_listing_failure_reports_unavailable_not_invented():
    def failing(url: str) -> FetchResult:
        return FetchResult(ok=False, url=url, reason="The page took too long to load.")

    service = DiscoveryService(fetcher=failing)
    result = service.discover(_request())
    assert result.privacy_policy.status == "unavailable"
    assert result.terms.status == "unavailable"
    assert result.data_safety.status == "unavailable"
    assert "could not be loaded" in result.summary.lower() or "could not" in result.summary.lower()
    # Nothing invented: no excerpts, no source documents.
    assert result.privacy_policy.excerpt is None
    assert result.privacy_policy.source_url is None or "play.google.com" in (
        result.privacy_policy.source_url or ""
    )


def test_discover_pasted_text_is_unverified_and_never_fetched():
    calls: list[str] = []

    def counting(url: str) -> FetchResult:
        calls.append(url)
        return _fake_fetch(url)

    service = DiscoveryService(fetcher=counting)
    result = service.discover(
        _request(pasted_text="This is some text I pasted about the app.")
    )
    assert result.privacy_policy.status == "unverified"
    assert "pasted" in (result.privacy_policy.excerpt or "").lower()
    # Only the Play listing was fetched; the pasted text was not.
    assert calls == [
        "https://play.google.com/store/apps/details?id=com.example.testapp&hl=en_US"
    ]


def test_discover_manual_private_url_is_not_fetched():
    client = TestClient(app)
    response = client.post(
        "/discover",
        json={
            "package_name": "com.example.testapp",
            "app_name": "Test App",
            "consent": True,
            "manual_url": "https://169.254.169.254/latest/meta-data/",
        },
    )
    # The request is accepted, but the private URL is refused by the
    # SSRF guard — the document is reported unavailable, not fetched.
    assert response.status_code == 200
    body = response.json()
    assert body["privacy_policy"]["status"] == "unavailable"


def test_discover_requires_consent():
    client = TestClient(app)
    response = client.post(
        "/discover",
        json={
            "package_name": "com.example.testapp",
            "app_name": "Test App",
            "consent": False,
        },
    )
    assert response.status_code == 403


def test_discover_rejects_bad_package_name():
    client = TestClient(app)
    response = client.post(
        "/discover",
        json={
            "package_name": "not a package!",
            "app_name": "Test App",
            "consent": True,
        },
    )
    assert response.status_code == 400


def test_discover_rejects_extra_fields_including_inventory():
    client = TestClient(app)
    response = client.post(
        "/discover",
        json={
            "package_name": "com.example.testapp",
            "app_name": "Test App",
            "consent": True,
            "installed_apps": ["com.example.a", "com.example.b"],
        },
    )
    # Extra fields are forbidden — there is no way to send an inventory.
    assert response.status_code == 422
