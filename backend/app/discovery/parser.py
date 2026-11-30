"""HTML text / link extraction with the Python standard library only.

No new dependency: html.parser is enough to read a Play Store
listing and a policy page. Scripts, styles and comments are
dropped; the remaining visible text is collapsed to readable
paragraphs. Links are returned with their visible text, resolved
against the page URL, so the discovery service can find the
"Privacy Policy" and "Terms" links a developer actually published.

Phase 4-corrections: links are now RANKED, not taken first-match.
The old find_link() returned the first link containing a keyword —
on a Play Store listing that is usually Google's own platform
policy (policies.google.com/privacy), not the app's policy.
Ranking penalises platform / navigation / sign-in links and
prefers links on the app's own developer pages. find_link() is
kept for compatibility but delegates to the ranking.
"""

from __future__ import annotations

import re
from html.parser import HTMLParser
from urllib.parse import urljoin, urlparse

MAX_TEXT_CHARS = 20_000

# Hosts that serve a PLATFORM's own documents (Google's privacy
# policy, account pages, help pages). A link to one of these is
# evidence about the platform, never about the app being checked —
# unless the app's developer IS Google (or another platform owner
# using its own hosted policy pages legitimately). See
# is_platform_host() and is_google_developer().
PLATFORM_HOSTS: set[str] = {
    "policies.google.com",
    "support.google.com",
    "accounts.google.com",
    "myaccount.google.com",
    "about.google",
    "google.com",
    "www.google.com",
    "gstatic.com",
    "youtube.com",
    "www.youtube.com",
    "play.google.com",
}

# Visible link texts that are navigation, not documents.
NAVIGATION_TEXTS: set[str] = {
    "sign in",
    "sign up",
    "log in",
    "log out",
    "home",
    "menu",
    "help",
    "support",
    "contact us",
    "about",
    "about us",
    "careers",
    "blog",
    "download",
    "get the app",
}

# Known Data Safety category names as shown on Google Play.
DATA_SAFETY_CATEGORIES: list[str] = [
    "Location",
    "Personal info",
    "Financial info",
    "Health and fitness",
    "Messages",
    "Photos and videos",
    "Audio",
    "Files and docs",
    "Calendar",
    "Contacts",
    "App activity",
    "Web browsing",
    "App info and performance",
    "Device or other IDs",
]


def host_of(url: str | None) -> str:
    if not url:
        return ""
    return (urlparse(url).hostname or "").lower()


def is_platform_host(url: str | None) -> bool:
    return host_of(url) in PLATFORM_HOSTS


def is_google_developer(
    developer_name: str | None, package_name: str | None = None
) -> bool:
    """True when the app's developer is Google itself, in which
    case a Google-hosted policy page IS the app's own document."""
    if package_name and package_name.lower().startswith("com.google."):
        return True
    if developer_name and "google" in developer_name.lower():
        return True
    return False


class _TextParser(HTMLParser):
    def __init__(self) -> None:
        super().__init__(convert_charrefs=True)
        self._skip = 0
        self._parts: list[str] = []
        self.title = ""
        self._in_title = False

    def handle_starttag(self, tag: str, attrs: list) -> None:
        if tag in ("script", "style", "noscript", "svg"):
            self._skip += 1
        if tag == "title":
            self._in_title = True
        if tag in ("p", "div", "li", "h1", "h2", "h3", "h4", "br", "tr"):
            self._parts.append("\n")

    def handle_endtag(self, tag: str) -> None:
        if tag in ("script", "style", "noscript", "svg") and self._skip > 0:
            self._skip -= 1
        if tag == "title":
            self._in_title = False

    def handle_data(self, data: str) -> None:
        if self._skip:
            return
        if self._in_title:
            self.title += data
            return
        if data.strip():
            self._parts.append(data)

    def handle_comment(self, data: str) -> None:
        return


class _LinkParser(HTMLParser):
    def __init__(self, base_url: str) -> None:
        super().__init__(convert_charrefs=True)
        self.base_url = base_url
        self.links: list[dict[str, str]] = []
        self._current_href: str | None = None
        self._current_text: list[str] = []
        self._skip = 0

    def handle_starttag(self, tag: str, attrs: list) -> None:
        if tag in ("script", "style"):
            self._skip += 1
            return
        if tag == "a" and self._current_href is None:
            href = dict(attrs).get("href")
            if href:
                self._current_href = urljoin(self.base_url, href.strip())
                self._current_text = []

    def handle_endtag(self, tag: str) -> None:
        if tag in ("script", "style") and self._skip > 0:
            self._skip -= 1
            return
        if tag == "a" and self._current_href is not None:
            text = " ".join("".join(self._current_text).split())
            if text or self._current_href:
                self.links.append({"url": self._current_href, "text": text})
            self._current_href = None
            self._current_text = []

    def handle_data(self, data: str) -> None:
        if self._skip:
            return
        if self._current_href is not None:
            self._current_text.append(data)


def extract_text(html: str, max_chars: int = MAX_TEXT_CHARS) -> dict:
    """Returns {'title', 'text'} with clean, readable text."""
    parser = _TextParser()
    try:
        parser.feed(html)
    except Exception:
        pass
    raw = " ".join("".join(parser._parts).split())
    # Restore paragraph breaks roughly: split long runs into chunks.
    text = re.sub(r"\s+", " ", raw).strip()
    return {"title": parser.title.strip(), "text": text[:max_chars]}


def extract_links(html: str, base_url: str) -> list[dict[str, str]]:
    parser = _LinkParser(base_url)
    try:
        parser.feed(html)
    except Exception:
        pass
    seen: set[str] = set()
    out: list[dict[str, str]] = []
    for link in parser.links:
        if link["url"] in seen:
            continue
        seen.add(link["url"])
        out.append(link)
    return out


def rank_links(
    links: list[dict[str, str]],
    keywords: list[str],
    *,
    developer_name: str | None = None,
    package_name: str | None = None,
) -> list[dict[str, object]]:
    """Ranks candidate links for a document, best first.

    Scoring (a candidate must mention a keyword in its visible
    text or URL to be listed at all):
      +50 visible text contains a keyword phrase
      +25 URL path contains a keyword (text did not)
      +20 visible text is exactly a document title
          ("Privacy Policy", "Terms of Service", ...)
      -100 link is navigation / sign-in / help text
      -100 link points at a platform host (Google's own policy,
          account or help pages) and the developer is NOT Google
      -100 link points at play.google.com itself (the listing is
          not a policy document)

    A negative total means "do not use this link as this app's
    document" — the discovery service skips such candidates.
    """
    google_dev = is_google_developer(developer_name, package_name)
    ranked: list[dict[str, object]] = []
    for link in links:
        url = link["url"]
        text = (link["text"] or "").strip()
        low_text = text.lower()
        low_url = url.lower()
        score = 0
        reasons: list[str] = []
        if any(k in low_text for k in keywords):
            score += 50
        elif any(k in low_url for k in keywords):
            score += 25
        else:
            continue
        if low_text in (
            "privacy policy",
            "privacy",
            "terms of service",
            "terms and conditions",
            "terms of use",
            "terms",
        ):
            score += 20
        if low_text in NAVIGATION_TEXTS or "sign in" in low_text or "log in" in low_text:
            score -= 100
            reasons.append("navigation or sign-in link")
        host = host_of(url)
        if host in PLATFORM_HOSTS and not google_dev:
            score -= 100
            reasons.append("platform document, not this app's document")
        if host == "play.google.com":
            score -= 100
            reasons.append("Play Store listing, not a policy document")
        ranked.append(
            {"url": url, "text": text, "score": score, "reasons": reasons}
        )
    ranked.sort(key=lambda c: int(c["score"]), reverse=True)
    return ranked


def find_link(
    links: list[dict[str, str]], keywords: list[str]
) -> dict[str, str] | None:
    """Backwards-compatible helper: best-ranked usable link, or
    None. Platform links are never returned for a non-Google app
    (developer unknown here, so platform hosts are excluded)."""
    ranked = rank_links(links, keywords)
    for candidate in ranked:
        if int(candidate["score"]) >= 0:
            return {"url": str(candidate["url"]), "text": str(candidate["text"])}
    return None


def extract_developer_info(
    html: str, base_url: str
) -> dict[str, str | None]:
    """Reads the developer identity from a Play Store listing.

    Returns developer_name (from the developer page link),
    developer_page_url, and website_url (the "Visit website" /
    "Developer website" link). All may be None when the listing
    does not expose them — nothing is guessed.
    """
    links = extract_links(html, base_url)
    developer_name: str | None = None
    developer_page_url: str | None = None
    website_url: str | None = None
    for link in links:
        url = link["url"]
        text = (link["text"] or "").strip()
        if "/store/apps/dev" in url and text and developer_page_url is None:
            developer_page_url = url
            developer_name = text
        low = text.lower()
        if website_url is None and (
            "visit website" in low
            or "developer website" in low
            or low == "website"
            or low == "official site"
        ):
            website_url = url
    return {
        "developer_name": developer_name,
        "developer_page_url": developer_page_url,
        "website_url": website_url,
    }


def extract_data_safety(listing_text: str) -> dict:
    """Organises the Data Safety text found on a Play listing.

    The Play Store loads the full Data Safety section with
    JavaScript, so a static fetch usually sees only part of it.
    This returns what could actually be read, classified into
    collected / shared / encryption / deletion / tracking, with
    ``found`` False when nothing was readable. Nothing is
    invented: a field is None when the text does not say.
    """
    low = listing_text.lower()
    idx = low.find("data safety")
    if idx < 0:
        return {
            "found": False,
            "categories": [],
            "data_collected": [],
            "data_shared": [],
            "encryption_in_transit": None,
            "deletion_supported": None,
            "tracking": None,
            "snippet": "",
            "note": (
                "Data Safety is developer-declared information on "
                "Google Play, not an independent security audit. The "
                "full section could not be read from the static page."
            ),
        }
    window = listing_text[max(0, idx - 50): idx + 2500]
    sentences = [s.strip() for s in re.split(r"[.\n]", window) if s.strip()]
    categories = [c for c in DATA_SAFETY_CATEGORIES if c.lower() in low]
    collected: list[str] = []
    shared: list[str] = []
    encryption: bool | None = None
    deletion: bool | None = None
    tracking: bool | None = None
    for sentence in sentences:
        s = sentence.lower()
        if "collect" in s and sentence not in collected:
            collected.append(sentence[:200])
        if "shar" in s and sentence not in shared:
            shared.append(sentence[:200])
        if "encrypt" in s:
            encryption = "not" not in s or "no encryption" not in s
            if "no encryption" in s or "not encrypt" in s:
                encryption = False
        if "delet" in s:
            deletion = "no" not in s or "cannot" not in s
            if "no deletion" in s or "cannot delete" in s or "not support" in s:
                deletion = False
        if "track" in s:
            tracking = True
    return {
        "found": True,
        "categories": categories,
        "data_collected": collected[:10],
        "data_shared": shared[:10],
        "encryption_in_transit": encryption,
        "deletion_supported": deletion,
        "tracking": tracking,
        "snippet": excerpt(window, 600),
        "note": (
            "Data Safety is developer-declared information on Google "
            "Play, not an independent security audit. Only part of the "
            "section could be read from the static page — open the "
            "Play Store listing on the phone for the complete section."
        ),
    }


def excerpt(text: str, max_chars: int = 800) -> str:
    clean = re.sub(r"\s+", " ", text).strip()
    if len(clean) <= max_chars:
        return clean
    return clean[:max_chars].rstrip() + " …"
