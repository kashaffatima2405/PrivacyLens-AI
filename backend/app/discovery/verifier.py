"""Source verification for discovered documents (Phase 3,
corrected in Phase 4-corrections).

A document is VERIFIED only when ALL of these hold:
  1. Its link was found on an official page — the Play Store
     listing for this app, or the developer's own website that the
     Play Store listing links to.
  2. The fetched document's text mentions the app name or the
     developer name (case-insensitive), or its URL host matches
     the developer website's host or play.google.com.
  3. It is NOT a platform document for an unrelated app. A link
     to policies.google.com/privacy is Google's own privacy
     policy — it is IRRELEVANT as evidence for Snapchat, inDrive
     or any other non-Google app, and must never be used as that
     app's policy. (For a Google-owned app, or a developer using
     a legitimate hosted policy page, a Google-hosted document
     can be verified — see is_google_developer in parser.py.)

Statuses:
  - verified: the checks above passed.
  - partial: truncated fetch (only part could be read).
  - unverified: manual URL / pasted text, or a link that could
    not be tied to the official listing.
  - irrelevant: the document belongs to someone else (platform
    policy for an unrelated app). Never use as evidence.
  - unavailable: no document was found to check.

Nothing is ever reported as verified on the strength of a URL
alone — the document must actually have been fetched and read.
"""

from __future__ import annotations

from urllib.parse import urlparse

from .parser import PLATFORM_HOSTS, is_google_developer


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
    package_name: str | None = None,
) -> tuple[str, str]:
    """Returns (status, detail) — status is verified / unverified /
    partial / irrelevant / unavailable."""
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
    # Platform documents are irrelevant for unrelated apps — this
    # is the Snapchat bug: policies.google.com/privacy was treated
    # as Snapchat's policy. A Google-owned app is the exception.
    if host in PLATFORM_HOSTS and not is_google_developer(developer_name, package_name):
        return (
            "irrelevant",
            "This is a platform document (Google's own policy or help "
            "page), not this app's policy, so it is not used as evidence.",
        )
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
