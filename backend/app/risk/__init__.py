"""Deterministic privacy risk scoring (Phase 4).

The scoring rules are documented in docs/RISK_SCORING.md and are
mirrored exactly by the Dart scorer
(mobile/lib/core/utils/risk_scorer.dart). The two implementations
must stay in sync: same category weights, same level bands, same
section rules. Tests in both languages pin the same cases.

The score is a privacy EXPOSURE score (0-100), not a probability
of hacking or data theft. It measures how much sensitive access
an app currently has, and whether its policy explains that access.
"""
