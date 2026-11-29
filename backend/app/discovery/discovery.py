"""The policy discovery investigation itself (Phase 3).

One request investigates ONE app, in this order:
  1. Official Play Store listing — the app name, developer name
     and developer website, read from the real listing.
  2. Privacy Policy — a link on the Play listing, or on the
     developer's website homepage if the listing has none.
  3. Terms and Conditions — same search, with terms keywords.
  4. Data Safety — searched in the Play listing text. The Play
     Store loads Data Safety with JavaScript, so a static fetch
     usually cannot read it; that is reported honestly as
     "unavailable", never invented.
  5. Report — a plain-language summary built from the real steps.

The fetcher is injectable so tests can run with canned pages and
no network at all. In production it is safe_fetch.fetch_url.

Manual fallback: when automatic discovery fails, the Flutter app
lets the user paste a link or text. A manual URL is fetched with
the same SSRF protections and is always UNVERIFIED; pasted text
is never fetched and is always UNVERIFIED.
"""

from __future__ import annotations

from urllib.parse import quote

from . import parser
from .models import (
    DiscoverRequest,
    DiscoverResponse,
    DiscoveryStep,
    DocumentResult,
)
from .safe_fetch import FetchResult, fetch_url
from .verifier import verify_document

PRIVACY_KEYWORDS = ["privacy policy", "privacy", "privacypolicy"]
TERMS_KEYWORDS = [
    "terms of service",
    "terms and conditions",
    "terms of use",
    "terms",
]
WEBSITE_KEYWORDS = ["developer website", "website", "visit website", "official site"]


def play_store_url(package_name: str) -> str:
    return (
        "https://play.google.com/store/apps/details?id="
        + quote(package_name, safe="")
        + "&hl=en_US"
    )


def _doc(status: str, detail: str, **kw) -> DocumentResult:
    return DocumentResult(status=status, detail=detail, **kw)  # type: ignore[arg-type]


def _step(key: str, title: str, doc: DocumentResult) -> DiscoveryStep:
    return DiscoveryStep(
        key=key,
        title=title,
        status=doc.status,
        detail=doc.detail,
        source_url=doc.source_url,
        excerpt=doc.excerpt,
    )


class DiscoveryService:
    def __init__(self, fetcher=fetch_url) -> None:
        self._fetch = fetcher

    def discover(self, request: DiscoverRequest) -> DiscoverResponse:
        package = request.validated_package()
        play_url = play_store_url(package)
        app_name = request.app_name
        developer_name = request.developer_name
        developer_website: str | None = None

        # --- Step 1: official Play Store listing -------------------
        listing = self._fetch(play_url)
        if listing.ok:
            parsed = parser.extract_text(listing.text)
            links = parser.extract_links(listing.text, listing.final_url or play_url)
            # Developer name: prefer the one the user saw on the
            # phone (from PackageManager it is not available, so
            # the listing text is the source). Look for a link
            # labelled as the developer / website.
            website_link = parser.find_link(links, WEBSITE_KEYWORDS)
            if website_link:
                developer_website = website_link["url"]
            if parsed["title"]:
                # Play titles look like "App Name - Apps on Google Play".
                title = parsed["title"].split(" - ")[0].strip()
                if title:
                    app_name = title
            listing_doc = _doc(
                "verified",
                "The official Play Store listing was found and read.",
                source_url=listing.final_url or play_url,
                source_name="Google Play Store",
                excerpt=parser.excerpt(parsed["text"], 400),
                text_length=len(parsed["text"]),
                word_count=len(parsed["text"].split()),
            )
            listing_links = links
            listing_text = parsed["text"]
        else:
            listing_doc = _doc(
                "unavailable",
                f"The Play Store listing could not be loaded: {listing.reason} "
                "Automatic discovery stops here — use the manual link or "
                "pasted-text option below.",
                source_url=play_url,
                source_name="Google Play Store",
            )
            listing_links = []
            listing_text = ""

        # --- Manual fallback ---------------------------------------
        if request.pasted_text and request.pasted_text.strip():
            text = request.pasted_text.strip()
            manual = _doc(
                "unverified",
                "You pasted this text yourself, so PrivacyLens shows it "
                "as unconfirmed — it was not checked against the "
                "developer's official pages.",
                source_name="Pasted text (manual)",
                excerpt=parser.excerpt(text, 800),
                text_length=len(text),
                word_count=len(text.split()),
            )
            steps = [
                _step("app_info", "Finding official application information", listing_doc),
                _step("privacy_policy", "Finding Privacy Policy", manual),
                _step("terms", "Finding Terms and Conditions", _doc("unavailable", "No Terms document was searched for — you pasted text instead.")),
                _step("data_safety", "Checking Data Safety disclosures", _doc("unavailable", "Data Safety was not checked for pasted text.")),
            ]
            return DiscoverResponse(
                package_name=package,
                app_name=app_name,
                developer_name=developer_name,
                play_store_url=play_url,
                steps=steps,
                privacy_policy=manual,
                terms=_doc("unavailable", "No Terms document was searched for — you pasted text instead."),
                data_safety=_doc("unavailable", "Data Safety was not checked for pasted text."),
                developer_website=developer_website,
                summary="You pasted text to check. It is shown as unconfirmed, because it did not come from the app's official pages.",
            )

        if request.manual_url:
            manual = self._fetch_manual(request.manual_url, app_name, developer_name)
            steps = [
                _step("app_info", "Finding official application information", listing_doc),
                _step("privacy_policy", "Finding Privacy Policy", manual),
                _step("terms", "Finding Terms and Conditions", _doc("unavailable", "Only one manual link was checked.")),
                _step("data_safety", "Checking Data Safety disclosures", _doc("unavailable", "Data Safety was not checked for a manual link.")),
            ]
            return DiscoverResponse(
                package_name=package,
                app_name=app_name,
                developer_name=developer_name,
                play_store_url=play_url,
                steps=steps,
                privacy_policy=manual,
                terms=_doc("unavailable", "Only one manual link was checked."),
                data_safety=_doc("unavailable", "Data Safety was not checked for a manual link."),
                developer_website=developer_website,
                summary="The link you gave was checked. It is shown as unconfirmed, because it did not come from the app's official Play Store listing.",
            )

        # --- Steps 2 & 3: Privacy Policy and Terms ----------------
        privacy = self._find_document(
            links=listing_links,
            keywords=PRIVACY_KEYWORDS,
            fallback_site=developer_website,
            app_name=app_name,
            developer_name=developer_name,
            developer_website=developer_website,
            label="Privacy Policy",
            listing_ok=listing.ok,
        )
        terms = self._find_document(
            links=listing_links,
            keywords=TERMS_KEYWORDS,
            fallback_site=developer_website,
            app_name=app_name,
            developer_name=developer_name,
            developer_website=developer_website,
            label="Terms and Conditions",
            listing_ok=listing.ok,
        )

        # --- Step 4: Data Safety ----------------------------------
        data_safety = self._data_safety(listing_text, listing.ok)

        # --- Step 5: report ---------------------------------------
        found = [d for d in (privacy, terms) if d.status in ("verified", "partial")]
        if listing_doc.status == "unavailable":
            summary = (
                "The Play Store listing could not be loaded, so no official "
                "documents were found. Try the manual link or pasted-text "
                "option, or check again later."
            )
        elif not found:
            summary = (
                "No Privacy Policy or Terms document could be found on the "
                "official Play Store listing or the developer's website. "
                "That does not mean the app has none — it means this check "
                "could not find one automatically."
            )
        elif len(found) == 1:
            summary = (
                "One official document was found and read. The other could "
                "not be found automatically — try the manual option for it."
            )
        else:
            summary = (
                "Both the Privacy Policy and the Terms were found on official "
                "pages and read. Check the excerpts below, and remember: "
                "asking for sensitive permissions does not by itself mean "
                "an app is unsafe."
            )

        steps = [
            _step("app_info", "Finding official application information", listing_doc),
            _step("privacy_policy", "Finding Privacy Policy", privacy),
            _step("terms", "Finding Terms and Conditions", terms),
            _step("data_safety", "Checking Data Safety disclosures", data_safety),
        ]
        return DiscoverResponse(
            package_name=package,
            app_name=app_name,
            developer_name=developer_name,
            play_store_url=play_url,
            steps=steps,
            privacy_policy=privacy,
            terms=terms,
            data_safety=data_safety,
            developer_website=developer_website,
            summary=summary,
        )

    def _fetch_manual(self, url: str, app_name: str, developer_name: str | None) -> DocumentResult:
        result = self._fetch(url)
        if not result.ok:
            return _doc("unavailable", f"The link you gave could not be loaded: {result.reason}")
        parsed = parser.extract_text(result.text)
        status, detail = verify_document(
            document_url=result.final_url or url,
            document_text=parsed["text"],
            found_on=None,
            app_name=app_name,
            developer_name=developer_name,
            developer_website=None,
            truncated=result.truncated,
        )
        return _doc(
            status,
            detail,
            source_url=result.final_url or url,
            source_name="Manual link",
            excerpt=parser.excerpt(parsed["text"], 800),
            text_length=len(parsed["text"]),
            word_count=len(parsed["text"].split()),
        )

    def _find_document(
        self,
        *,
        links: list[dict[str, str]],
        keywords: list[str],
        fallback_site: str | None,
        app_name: str,
        developer_name: str | None,
        developer_website: str | None,
        label: str,
        listing_ok: bool,
    ) -> DocumentResult:
        if not listing_ok:
            return _doc(
                "unavailable",
                f"No {label} could be searched for, because the Play Store "
                "listing could not be loaded.",
            )
        link = parser.find_link(links, keywords)
        found_on: str | None = None
        if link is not None:
            found_on = "Google Play Store listing"
            doc_url = link["url"]
        elif fallback_site:
            site = self._fetch(fallback_site)
            if not site.ok:
                return _doc(
                    "unavailable",
                    f"No {label} link was found on the Play Store listing, "
                    "and the developer's website could not be loaded either.",
                )
            site_links = parser.extract_links(site.text, site.final_url or fallback_site)
            site_link = parser.find_link(site_links, keywords)
            if site_link is None:
                return _doc(
                    "unavailable",
                    f"No {label} link was found on the Play Store listing "
                    "or on the developer's website.",
                )
            found_on = "developer website"
            doc_url = site_link["url"]
        else:
            return _doc(
                "unavailable",
                f"No {label} link was found on the Play Store listing, "
                "and no developer website was listed there to check.",
            )
        result = self._fetch(doc_url)
        if not result.ok:
            return _doc(
                "unavailable",
                f"A {label} link was found, but the document could not be "
                f"loaded: {result.reason}",
                source_url=doc_url,
            )
        parsed = parser.extract_text(result.text)
        status, detail = verify_document(
            document_url=result.final_url or doc_url,
            document_text=parsed["text"],
            found_on=found_on,
            app_name=app_name,
            developer_name=developer_name,
            developer_website=developer_website,
            truncated=result.truncated,
        )
        return _doc(
            status,
            detail,
            source_url=result.final_url or doc_url,
            source_name=found_on,
            excerpt=parser.excerpt(parsed["text"], 800),
            text_length=len(parsed["text"]),
            word_count=len(parsed["text"].split()),
        )

    @staticmethod
    def _data_safety(listing_text: str, listing_ok: bool) -> DocumentResult:
        if not listing_ok:
            return _doc(
                "unavailable",
                "Data Safety could not be checked, because the Play Store "
                "listing could not be loaded.",
            )
        low = listing_text.lower()
        if "data safety" in low or "data collected" in low:
            idx = low.find("data safety")
            snippet = listing_text[max(0, idx - 100): idx + 600]
            return _doc(
                "partial",
                "The Play Store page mentions Data Safety, but the full "
                "Data Safety section is loaded with JavaScript, so only "
                "part of it could be read here. Open the Play Store listing "
                "on your phone for the complete section.",
                source_url=None,
                source_name="Google Play Store listing (partial)",
                excerpt=parser.excerpt(snippet, 600),
                text_length=len(snippet),
                word_count=len(snippet.split()),
            )
        return _doc(
            "unavailable",
            "The Play Store loads its Data Safety section with JavaScript, "
            "which this check cannot read. Open the Play Store listing on "
            "your phone to see the full Data Safety section.",
        )
