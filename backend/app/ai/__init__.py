"""Gemini AI integration (Phase 4).

The official google-genai Python SDK, backend only. The API key
lives only in the backend environment (GEMINI_API_KEY) — never in
the Flutter app, never in GitHub, never in logs, never in API
responses. When no key is configured, or Gemini is unavailable,
the backend still returns the full local analysis; the AI part is
reported as unavailable, never faked.
"""
