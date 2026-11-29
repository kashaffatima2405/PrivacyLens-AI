"""Parser and verifier tests — Phase 3. No network."""

from app.discovery import parser
from app.discovery.verifier import verify_document

SAMPLE_HTML = """
<html><head><title>Test App - Apps on Google Play</title></head>
<body>
<script>var secret = 1;</script>
<style>.x { color: red; }</style>
<p>Test App is a useful app by Example Dev.</p>
<a href="https://example.com/privacy">Privacy Policy</a>
<a href="https://example.com/terms">Terms of Service</a>
<a href="/relative">Relative link</a>
</body></html>
"""


def test_extract_text_drops_script_and_style():
    parsed = parser.extract_text(SAMPLE_HTML)
    assert parsed["title"] == "Test App - Apps on Google Play"
    assert "secret" not in parsed["text"]
    assert "color: red" not in parsed["text"]
    assert "Test App is a useful app" in parsed["text"]


def test_extract_links_resolves_relative_urls():
    links = parser.extract_links(SAMPLE_HTML, "https://play.google.com/store/apps/details?id=com.example")
    by_text = {link["text"]: link["url"] for link in links}
    assert by_text["Privacy Policy"] == "https://example.com/privacy"
    assert by_text["Relative link"].startswith("https://play.google.com/relative")


def test_find_link_by_keyword():
    links = parser.extract_links(SAMPLE_HTML, "https://play.google.com/")
    found = parser.find_link(links, ["privacy policy", "privacy"])
    assert found is not None
    assert found["url"] == "https://example.com/privacy"
    assert parser.find_link(links, ["nonexistent keyword"]) is None


def test_verify_verified_when_found_on_play_and_mentions_app():
    status, _ = verify_document(
        document_url="https://example.com/privacy",
        document_text="This is the Privacy Policy for Test App.",
        found_on="Google Play Store listing",
        app_name="Test App",
        developer_name="Example Dev",
        developer_website="https://example.com",
    )
    assert status == "verified"


def test_verify_unverified_for_manual_source():
    status, _ = verify_document(
        document_url="https://example.com/privacy",
        document_text="This is the Privacy Policy for Test App.",
        found_on=None,
        app_name="Test App",
        developer_name="Example Dev",
        developer_website="https://example.com",
    )
    assert status == "unverified"


def test_verify_partial_when_truncated():
    status, _ = verify_document(
        document_url="https://example.com/privacy",
        document_text="This is the Privacy Policy for Test App.",
        found_on="Google Play Store listing",
        app_name="Test App",
        developer_name="Example Dev",
        developer_website="https://example.com",
        truncated=True,
    )
    assert status == "partial"


def test_verify_unverified_when_document_does_not_mention_app_or_dev():
    status, _ = verify_document(
        document_url="https://other.example/policy",
        document_text="A policy for a completely different product.",
        found_on="Google Play Store listing",
        app_name="Test App",
        developer_name="Example Dev",
        developer_website="https://example.com",
    )
    assert status == "unverified"
