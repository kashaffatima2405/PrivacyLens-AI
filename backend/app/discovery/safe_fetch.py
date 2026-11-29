"""SSRF-safe HTTPS fetching (Phase 3).

Protections, all enforced before and during every fetch:
  - Only https:// URLs, no userinfo, no localhost / .local hosts,
    only port 443 (or no explicit port).
  - Every resolved IP address of the host must be a public IP.
    Private, loopback, link-local (including 169.254.169.254),
    multicast, reserved and unspecified addresses are rejected.
    DNS is resolved again on each redirect, so a redirect to a
    private address is rejected too.
  - At most 3 redirects, each re-validated, each https-only.
  - Bounded timeout (10 s) and at most 2 attempts.
  - Oversized responses are cut off at 2 MB and reported as
    truncated, never read fully into memory.
  - Only text/html (and text/plain) bodies are returned as text;
    other content types are reported, not parsed as documents.
  - Fetched content is treated as untrusted data: it is never
    executed, never used as a prompt, and never stored. Document
    text is returned to the user as text only.

A fetch failure never raises an exception to the caller: it
returns a FetchResult with ok=False and a plain-language reason,
so the discovery service can report "unavailable" honestly.
"""

from __future__ import annotations

import ipaddress
import socket
from dataclasses import dataclass
from urllib.parse import urlparse

import httpx

MAX_REDIRECTS = 3
MAX_BYTES = 2 * 1024 * 1024
TIMEOUT_SECONDS = 10.0
MAX_ATTEMPTS = 2
USER_AGENT = "PrivacyLens/0.3 (Android privacy guardian; +https://privacylens.app)"


@dataclass
class FetchResult:
    ok: bool
    url: str
    final_url: str | None = None
    status_code: int | None = None
    text: str = ""
    content_type: str = ""
    truncated: bool = False
    reason: str = ""


def validate_url(url: str) -> tuple[bool, str]:
    """Returns (ok, reason). Pure function, unit-tested."""
    try:
        parsed = urlparse(url)
    except Exception:
        return False, "That link could not be read."
    if parsed.scheme != "https":
        return False, "Only secure (https) links are fetched."
    if not parsed.hostname:
        return False, "That link has no website address."
    if parsed.username or parsed.password:
        return False, "Links with a username or password are not fetched."
    host = parsed.hostname.lower()
    if host in ("localhost",) or host.endswith(".local") or host.endswith(".localhost"):
        return False, "Local addresses are never fetched."
    if parsed.port is not None and parsed.port != 443:
        return False, "Only the standard secure port (443) is fetched."
    ok, reason = host_is_public(host)
    if not ok:
        return False, reason
    return True, ""


def host_is_public(host: str) -> tuple[bool, str]:
    """Resolves the host and rejects every non-public IP."""
    try:
        infos = socket.getaddrinfo(host, 443, proto=socket.IPPROTO_TCP)
    except (socket.gaierror, UnicodeError):
        return False, "That website address could not be found."
    if not infos:
        return False, "That website address could not be found."
    for info in infos:
        sockaddr = info[4]
        if not sockaddr:
            continue
        try:
            ip = ipaddress.ip_address(sockaddr[0])
        except ValueError:
            return False, "That website address is not valid."
        if not ip.is_global:
            return (
                False,
                "That address is a private or local network address, "
                "so it is never fetched.",
            )
    return True, ""


def fetch_url(url: str, client: httpx.Client | None = None) -> FetchResult:
    """Fetches one URL with the protections above. Never raises."""
    ok, reason = validate_url(url)
    if not ok:
        return FetchResult(ok=False, url=url, reason=reason)

    own_client = client is None
    client = client or httpx.Client(
        timeout=TIMEOUT_SECONDS,
        follow_redirects=False,
        headers={"User-Agent": USER_AGENT, "Accept": "text/html, text/plain"},
    )
    try:
        current = url
        for _ in range(MAX_ATTEMPTS):
            result = _fetch_once(client, current)
            if result.ok or result.reason != "transient":
                return result
            # One retry for transient network errors only.
            result = _fetch_once(client, current)
            return result
        return FetchResult(ok=False, url=url, reason="Could not load the page.")
    finally:
        if own_client:
            client.close()


def _fetch_once(client: httpx.Client, url: str) -> FetchResult:
    current = url
    for _redirect in range(MAX_REDIRECTS + 1):
        try:
            with client.stream("GET", current) as response:
                if response.status_code in (301, 302, 303, 307, 308):
                    location = response.headers.get("location")
                    if not location:
                        return FetchResult(
                            ok=False,
                            url=url,
                            reason="The page redirected without a destination.",
                        )
                    # Resolve relative redirects against the current URL.
                    from urllib.parse import urljoin

                    nxt = urljoin(current, location)
                    ok, reason = validate_url(nxt)
                    if not ok:
                        return FetchResult(ok=False, url=url, reason=reason)
                    current = nxt
                    continue
                if response.status_code != 200:
                    return FetchResult(
                        ok=False,
                        url=url,
                        final_url=current,
                        status_code=response.status_code,
                        reason=f"The page returned HTTP {response.status_code}.",
                    )
                content_type = response.headers.get("content-type", "")
                if "text/html" not in content_type and "text/plain" not in content_type:
                    return FetchResult(
                        ok=False,
                        url=url,
                        final_url=current,
                        status_code=200,
                        content_type=content_type,
                        reason="That link did not return a readable document.",
                    )
                chunks: list[bytes] = []
                total = 0
                truncated = False
                for chunk in response.iter_bytes(chunk_size=65536):
                    total += len(chunk)
                    if total > MAX_BYTES:
                        truncated = True
                        break
                    chunks.append(chunk)
                body = b"".join(chunks)
                text = body.decode("utf-8", errors="replace")
                return FetchResult(
                    ok=True,
                    url=url,
                    final_url=current,
                    status_code=200,
                    text=text,
                    content_type=content_type,
                    truncated=truncated,
                    reason="The document was only partly read."
                    if truncated
                    else "",
                )
        except httpx.TimeoutException:
            return FetchResult(
                ok=False, url=url, reason="The page took too long to load."
            )
        except (httpx.ConnectError, httpx.ReadError):
            return FetchResult(ok=False, url=url, reason="transient")
        except httpx.HTTPError:
            return FetchResult(
                ok=False, url=url, reason="Could not load the page."
            )
    return FetchResult(
        ok=False, url=url, reason="The page redirected too many times."
    )
