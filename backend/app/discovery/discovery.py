"""The policy discovery investigation itself (Phase 3, corrected
in Phase 4-corrections).

One request investigates ONE app, in this order:
  1. Official Play Store listing — the app name, developer name
     and developer website, read from the real listing.
  2. Privacy Policy — ranked candidate links from the listing,
     then from the developer's website. Candidates are tried in
     rank order until one verifies; platform documents (Google's
     own policy) are rejected as irrelevant for non-Google apps,
     and the search continues with the next candidate instead of
     stopping at the first match. This fixes the Snapchat bug,
     where policies.google.com/privacy was reported as Snapchat's
     policy.
  3. Terms and Conditions — same ranked search.
  4. Data Safety — organised from the Play listing text into
     collected / shared / encryption / deletion / tracking, marked
     developer-declared (not an audit). Partial when only part
     could be read.
  5. Report — a plain-language summary built from the real steps.

The fetcher is injectable so tests can run with canned pages and
no network at all. In production it is safe_fetch.fetch_url.

Manual fallback: when automatic discovery fails, the Flutter app
lets the user paste a link or text. A manual URL is fetched with
the same SSRF protections and is always UNVERIFIED; pasted text
is never fetched and is always UNVERIFIED.
"""

from __future__ import annotations

from datetime import datetime, timezone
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


def _now() -> str:
    return datetime.now(timezone.utc).isoformat()


def _doc(status: str, detail: str, **kw) -> DocumentResult:
    kw.setdefault("retrieved_at", _now())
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
            # Developer identity comes from the listing itself:
            # the developer page link and the "Visit website" link.
            dev_info = parser.extract_developer_info(
                listing.text, listing.final_url or play_url
            )
            if dev_info["developer_name"]:
                developer_name = dev_info["developer_name"]
            if dev_info["website_url"]:
                developer_website = dev_info["website_url"]
            if developer_website is None:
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
            manual = self._fetch_manual(request.manual_url, app_name, developer_name, package)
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
            package_name=package,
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
            package_name=package,
            label="Terms and Conditions",
            listing_ok=listing.ok,
        )

        # --- Step 4: Data Safety ----------------------------------
        data_safety = self._data_safety(listing_text, listing.ok, play_url)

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

    def _fetch_manual(
        self, url: str, app_name: str, developer_name: str | None, package_name: str
    ) -> DocumentResult:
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
            package_name=package_name,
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
        package_name: str,
        label: str,
        listing_ok: bool,
    ) -> DocumentResult:
        if not listing_ok:
            return _doc(
                "unavailable",
                f"No {label} could be searched for, because the Play Store "
                "listing could not be loaded.",
            )
        # Ranked candidates from the listing, tried in order. A
        # candidate that is irrelevant, unverified, or fails to load
        # does NOT stop the search — the next candidate is tried.
        tried = 0
        last_detail = ""
        ranked = parser.rank_links(
            links, keywords, developer_name=developer_name, package_name=package_name
        )
        for candidate in ranked:
            if int(candidate["score"]) < 0:
                continue
            tried += 1
            doc = self._try_candidate(
                str(candidate["url"]),
                found_on="Google Play Store listing",
                app_name=app_name,
                developer_name=developer_name,
                developer_website=developer_website,
                package_name=package_name,
                label=label,
            )
            if doc.status in ("verified", "partial"):
                return doc
            last_detail = doc.detail
        # Fallback: search the developer's own website the same way.
        if fallback_site:
            site = self._fetch(fallback_site)
            if site.ok:
                site_links = parser.extract_links(site.text, site.final_url or fallback_site)
                site_ranked = parser.rank_links(
                    site_links,
                    keywords,
                    developer_name=developer_name,
                    package_name=package_name,
                )
                for candidate in site_ranked:
                    if int(candidate["score"]) < 0:
                        continue
                    tried += 1
                    doc = self._try_candidate(
                        str(candidate["url"]),
                        found_on="developer website",
                        app_name=app_name,
                        developer_name=developer_name,
                        developer_website=developer_website,
                        package_name=package_name,
                        label=label,
                    )
                    if doc.status in ("verified", "partial"):
                        return doc
                    last_detail = doc.detail
        if tried == 0:
            return _doc(
                "unavailable",
                f"No {label} link was found on the Play Store listing, "
                "and no developer website was listed there to check. "
                "Only platform or navigation links were present — those "
                "are never used as this app's policy.",
            )
        return _doc(
            "unavailable",
            f"{tried} candidate link(s) were checked for a {label}, but "
            f"none could be verified as this app's document. {last_detail}",
        )

    def _try_candidate(
        self,
        doc_url: str,
        *,
        found_on: str,
        app_name: str,
        developer_name: str | None,
        developer_website: str | None,
        package_name: str,
        label: str,
    ) -> DocumentResult:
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
            package_name=package_name,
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
    def _data_safety(listing_text: str, listing_ok: bool, play_url: str) -> DocumentResult:
        if not listing_ok:
            return _doc(
                "unavailable",
                "Data Safety could not be checked, because the Play Store "
                "listing could not be loaded.",
            )
        info = parser.extract_data_safety(listing_text)
        if not info["found"]:
            return _doc(
                "unavailable",
                "The Play Store loads its Data Safety section with JavaScript, "
                "which this check cannot read. Open the Play Store listing on "
                "your phone to see the full Data Safety section. "
                "Data Safety is developer-declared, not an independent audit.",
                source_url=play_url,
                source_name="Google Play Store listing",
                data=info,
            )
        return _doc(
            "partial",
            "Part of the Data Safety section could be read from the static "
            "page. It is developer-declared information, not an "
            "independent security audit. Open the Play Store listing on "
            "your phone for the complete section.",
            source_url=play_url,
            source_name="Google Play Store listing (partial)",
            excerpt=info["snippet"],
            text_length=len(info["snippet"]),
            word_count=len(info["snippet"].split()),
            data=info,
        )
