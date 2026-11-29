"""URL security tests — Phase 3.

These test the SSRF protections directly. No network is needed:
IP literals and localhost are rejected without DNS, and http /
userinfo / non-443 ports are rejected by parsing alone.
"""

from app.discovery.safe_fetch import host_is_public, validate_url


def test_http_is_rejected():
    ok, reason = validate_url("http://example.com/privacy")
    assert not ok
    assert "https" in reason.lower()


def test_localhost_is_rejected():
    ok, _ = validate_url("https://localhost/privacy")
    assert not ok


def test_private_ip_is_rejected():
    ok, _ = validate_url("https://10.0.0.1/privacy")
    assert not ok
    ok, _ = validate_url("https://192.168.1.1/admin")
    assert not ok


def test_metadata_endpoint_is_rejected():
    # 169.254.169.254 is the cloud metadata address — link-local.
    ok, _ = validate_url("https://169.254.169.254/latest/meta-data/")
    assert not ok


def test_userinfo_is_rejected():
    ok, _ = validate_url("https://user:pass@example.com/")
    assert not ok


def test_non_443_port_is_rejected():
    ok, _ = validate_url("https://example.com:8080/privacy")
    assert not ok


def test_host_is_public_rejects_loopback():
    ok, _ = host_is_public("127.0.0.1")
    assert not ok


def test_host_is_public_rejects_private():
    ok, _ = host_is_public("10.1.2.3")
    assert not ok
