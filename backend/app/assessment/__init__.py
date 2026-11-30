"""Privacy assessment (Phase 4).

POST /assess runs the local, deterministic analysis first (risk
score, policy comparison, recommendations) and then, only with
explicit AI consent and only when Gemini is configured, asks
Gemini for evidence-based findings. The local analysis is always
returned, even when Gemini is unavailable.
"""
