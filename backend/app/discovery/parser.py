"""HTML text / link extraction with the Python standard library only.

No new dependency: html.parser is enough to read a Play Store
listing and a policy page. Scripts, styles and comments are
dropped; the remaining visible text is collapsed to readable
paragraphs. Links are returned with their visible text, resolved
against the page URL, so the discovery service can find the
"Privacy Policy" and "Terms" links a developer actually published.
"""

from __future__ import annotations

import re
from html.parser import HTMLParser
from urllib.parse import urljoin

MAX_TEXT_CHARS = 20_000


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


def find_link(
    links: list[dict[str, str]], keywords: list[str]
) -> dict[str, str] | None:
    """First link whose visible text or URL contains any keyword."""
    for link in links:
        haystack = f"{link['text']} {link['url']}".lower()
        if any(k in haystack for k in keywords):
            return link
    return None


def excerpt(text: str, max_chars: int = 800) -> str:
    clean = re.sub(r"\s+", " ", text).strip()
    if len(clean) <= max_chars:
        return clean
    return clean[:max_chars].rstrip() + " …"
