"""Source verification for discovered documents (Phase 3).

A document is VERIFIED only when BOTH of these hold:
  1. Its link was found on an official page — the Play Store
     listing for this app, or the developer's own website that the
     Play Store listing links to.
  2. The fetched document's text mentions the app name or the
     developer name (case-insensitive), or its URL host matches
     the developer website's host or play.google.com.

Otherwise it is UNVERIFIED (manual URL / pasted text, or a link
that could not be tied to the official listing) or PARTIAL
(truncated fetch). Nothing is ever reported as verified on the
strength of a URL alone — the document must actually have been
fetched and read.
"""

from __future__ import annotations

from urllib.parse import urlparse


def _host(url: str | None) -> str:
    if not url:
        return ""
    return (urlparse(url).hostname or "").lower()


def verify_document(
    *,
    document_url: str | None,
    document_text: str,
    found_on: str | None,
    app_name: str,
    developer_name: str | None,
    developer_website: str | None,
    truncated: bool = False,
) -> tuple[str, str]:
    """Returns (status, detail) — status is verified / unverified / partial."""
    if truncated:
        return (
            "partial",
            "The document was found, but only part of it could be read, "
            "so this summary may be incomplete.",
        )
    if not document_url or not document_text.strip():
        return "unavailable", "No document was found to check."
    if found_on is None:
        return (
            "unverified",
            "This document was supplied by you (a link or pasted text), "
            "so PrivacyLens could not confirm it belongs to this app's developer.",
        )
    host = _host(document_url)
    dev_host = _host(developer_website)
    mentions_app = app_name.lower() in document_text.lower()
    mentions_dev = bool(
        developer_name and developer_name.lower() in document_text.lower()
    )
    host_matches = bool(dev_host) and host == dev_host
    play_host = host == "play.google.com"
    if host_matches or play_host or mentions_app or mentions_dev:
        return (
            "verified",
            f"Found on the official listing ({found_on}) and the document "
            "was read. Its wording matches this app or its developer.",
        )
    return (
        "unverified",
        "The link was found on an official page, but the document itself "
        "does not mention this app or its developer, so it is shown as "
        "unconfirmed rather than verified.",
    )
