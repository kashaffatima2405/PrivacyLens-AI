"""Policy discovery (Phase 3).

Modular services, one responsibility each:
  - safe_fetch: SSRF-safe HTTPS fetching (private IPs, redirects,
    oversized responses, timeouts, retries).
  - parser: HTML text / link extraction with the standard library.
  - verifier: decides whether a discovered document really belongs
    to the selected app or its developer.
  - discovery: the Play Store investigation itself, step by step.

The backend is stateless: nothing is stored, no database, no
files are written, and no user document is kept after the
response is sent. Only one app is investigated per request —
there is no endpoint that accepts an installed-app inventory.
"""
