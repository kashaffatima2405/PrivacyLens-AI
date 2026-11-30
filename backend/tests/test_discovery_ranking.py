"""Regression tests for the Phase 4-corrections discovery bug.

The Snapchat case: the Play Store listing correctly linked to
Snapchat, but the old first-match find_link() returned
https://policies.google.com/privacy — Google's own platform
policy — as Snapchat's policy. The discovery algorithm must rank
candidates, reject platform documents for unrelated apps, and
continue with the next candidate when one fails verification.
"""

from app.discovery.discovery import DiscoveryService
from app.discovery.models import DiscoverRequest
from app.discovery.parser import extract_developer_info, rank_links
from app.discovery.safe_fetch import FetchResult

# A Play listing for Snapchat: the first privacy link is Google's
# own platform policy (footer/navigation), the real one is the
# developer's link further down.
SNAPCHAT_LISTING = """
<html><head><title>Snapchat - Apps on Google Play</title></head>
<body>
<p>Snapchat by Snap Inc. Share the moment.</p>
<a href="https://policies.google.com/privacy">Privacy Policy</a>
<a href="https://policies.google.com/terms?hl=en-US">Terms of Service</a>
<a href="https://snapchat.com/privacy/privacy-policy">Privacy Policy</a>
<a href="https://snapchat.com/safety">Safety</a>
<a href="https://play.google.com/store/apps/dev?id=7072809780653183518">Snap Inc.</a>
<a href="https://www.snapchat.com/">Visit website</a>
</body></html>
"""

SNAP_POLICY = """
<html><head><title>Snapchat Privacy Policy</title></head>
<body><p>Snapchat Privacy Policy. Snap Inc. collects your location
and camera photos to provide the service. We collect your contacts
to find friends.</p></body></html>
"""

GOOGLE_LISTING = """
<html><head><title>Google Maps - Apps on Google Play</title></head>
<body>
<p>Google Maps by Google LLC. Navigate your world.</p>
<a href="https://policies.google.com/privacy">Privacy Policy</a>
<a href="https://policies.google.com/terms">Terms of Service</a>
<a href="https://play.google.com/store/apps/dev?id=5700313618786177705">Google LLC</a>
<a href="https://maps.google.com/">Visit website</a>
</body></html>
"""

GOOGLE_POLICY = """
<html><head><title>Google Privacy Policy</title></head>
<body><p>Google Privacy Policy. Google LLC collects location data
to provide Google Maps.</p></body></html>
"""


def _snap_fetch(url: str) -> FetchResult:
    if "play.google.com" in url:
        return FetchResult(ok=True, url=url, final_url=url, text=SNAPCHAT_LISTING)
    if url == "https://snapchat.com/privacy/privacy-policy":
        return FetchResult(ok=True, url=url, final_url=url, text=SNAP_POLICY)
    if url == "https://policies.google.com/privacy":
        return FetchResult(
            ok=True, url=url, final_url=url,
            text="<html><body><p>Google Privacy Policy. Google collects data.</p></body></html>",
        )
    return FetchResult(ok=False, url=url, reason="Not found (fake).")


def _google_fetch(url: str) -> FetchResult:
    if "play.google.com" in url:
        return FetchResult(ok=True, url=url, final_url=url, text=GOOGLE_LISTING)
    if url == "https://policies.google.com/privacy":
        return FetchResult(ok=True, url=url, final_url=url, text=GOOGLE_POLICY)
    return FetchResult(ok=False, url=url, reason="Not found (fake).")


def test_platform_link_is_ranked_last_for_unrelated_app():
    from app.discovery.parser import extract_links

    links = extract_links(SNAPCHAT_LISTING, "https://play.google.com/store/apps/details?id=com.snapchat.android")
    ranked = rank_links(links, ["privacy policy", "privacy", "privacypolicy"], package_name="com.snapchat.android")
    assert ranked
    # The developer's own policy link ranks first; Google's platform
    # link ranks last with a negative score.
    assert ranked[0]["url"] == "https://snapchat.com/privacy/privacy-policy"
    platform = [c for c in ranked if c["url"] == "https://policies.google.com/privacy"][0]
    assert int(platform["score"]) < 0


def test_snapchat_discovery_uses_developer_policy_not_google_platform():
    service = DiscoveryService(fetcher=_snap_fetch)
    result = service.discover(DiscoverRequest(
        package_name="com.snapchat.android",
        app_name="Snapchat",
        consent=True,
    ))
    assert result.privacy_policy.status == "verified"
    assert result.privacy_policy.source_url == "https://snapchat.com/privacy/privacy-policy"
    assert "policies.google.com" not in (result.privacy_policy.source_url or "")
    assert "Snap Inc" in (result.privacy_policy.excerpt or "")
    assert result.developer_name == "Snap Inc."
    assert result.developer_website == "https://www.snapchat.com/"


def test_google_app_may_use_google_hosted_policy():
    service = DiscoveryService(fetcher=_google_fetch)
    result = service.discover(DiscoverRequest(
        package_name="com.google.android.apps.maps",
        app_name="Google Maps",
        developer_name="Google LLC",
        consent=True,
    ))
    assert result.privacy_policy.status == "verified"
    assert result.privacy_policy.source_url == "https://policies.google.com/privacy"


def test_search_continues_after_first_candidate_fails_verification():
    # The first candidate loads but is unrelated (no app/dev mention
    # and a different host); the second candidate verifies.
    listing = """
    <html><head><title>Test App - Apps on Google Play</title></head>
    <body><p>Test App by Example Dev.</p>
    <a href="https://ads.example.com/privacy">Privacy Policy</a>
    <a href="https://example.com/privacy">Privacy Policy</a>
    </body></html>
    """

    def fetch(url: str) -> FetchResult:
        if "play.google.com" in url:
            return FetchResult(ok=True, url=url, final_url=url, text=listing)
        if url == "https://ads.example.com/privacy":
            return FetchResult(ok=True, url=url, final_url=url,
                               text="<html><body><p>Ad network policy. We collect ad identifiers.</p></body></html>")
        if url == "https://example.com/privacy":
            return FetchResult(ok=True, url=url, final_url=url,
                               text="<html><body><p>Privacy Policy for Test App by Example Dev.</p></body></html>")
        return FetchResult(ok=False, url=url, reason="Not found (fake).")

    service = DiscoveryService(fetcher=fetch)
    result = service.discover(DiscoverRequest(
        package_name="com.example.testapp", app_name="Test App", consent=True,
    ))
    assert result.privacy_policy.status == "verified"
    assert result.privacy_policy.source_url == "https://example.com/privacy"


def test_developer_info_extracted_from_listing():
    info = extract_developer_info(
        SNAPCHAT_LISTING, "https://play.google.com/store/apps/details?id=com.snapchat.android"
    )
    assert info["developer_name"] == "Snap Inc."
    assert info["website_url"] == "https://www.snapchat.com/"
    assert info["developer_page_url"] is not None


def test_data_safety_is_organised_not_a_snippet():
    from app.discovery.parser import extract_data_safety

    listing_text = (
        "About this app. Data safety. This app may collect Location "
        "data. Data is encrypted in transit. You can request that data "
        "be deleted. This app may share Personal info with third parties."
    )
    info = extract_data_safety(listing_text)
    assert info["found"] is True
    assert "Location" in info["categories"]
    assert info["encryption_in_transit"] is True
    assert info["deletion_supported"] is True
    assert "developer-declared" in info["note"]
    assert info["data_collected"]
    assert info["data_shared"]


def test_data_safety_unavailable_when_section_absent():
    from app.discovery.parser import extract_data_safety

    info = extract_data_safety("About this app. A useful app.")
    assert info["found"] is False
    assert info["encryption_in_transit"] is None
