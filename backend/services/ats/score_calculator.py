"""
services/ats/score_calculator.py
──────────────────────────────────────────────────────────────────────────────
Combines all individual analyzer scores using weights from ats_weights.py.

Returns:
  overall_score   — weighted sum (0–100)
  section_scores  — dict of section → { score, max_score, pct }
  strengths       — aggregated from all analyzers
  weaknesses      — aggregated from all analyzers
  label           — "Excellent" / "Good" / "Average" / "Poor"
──────────────────────────────────────────────────────────────────────────────
"""
from __future__ import annotations

import logging
from config import ATS_WEIGHTS, ATS_SCORE_EXCELLENT, ATS_SCORE_GOOD, ATS_SCORE_AVERAGE

logger = logging.getLogger(__name__)


def calculate(analyzer_results: dict) -> dict:
    """
    Build final score from all analyzer results.

    Args:
        analyzer_results: {
            "contact":      { score, max_score, strengths, weaknesses, ... },
            "structure":    { score, max_score, ... },
            ... (one per analyzer key matching ATS_WEIGHTS)
        }

    Returns:
        Full score dict with overall_score, section_scores, strengths, weaknesses, label.
    """
    overall_score = 0
    section_scores: dict[str, dict] = {}
    all_strengths: list[str] = []
    all_weaknesses: list[str] = []

    for key, max_allowed in ATS_WEIGHTS.items():
        result = analyzer_results.get(key, {})
        raw_score = result.get("score", 0)
        raw_max   = result.get("max_score", max_allowed)

        # Normalize raw score to this section's max weight
        if raw_max > 0:
            normalized = round((raw_score / raw_max) * max_allowed)
        else:
            normalized = 0
        normalized = max(0, min(normalized, max_allowed))

        pct = round((normalized / max_allowed) * 100) if max_allowed else 0

        section_scores[key] = {
            "score":     normalized,
            "max_score": max_allowed,
            "pct":       pct,
        }
        overall_score += normalized

        # Aggregate strengths & weaknesses (top 3 per section)
        all_strengths.extend(result.get("strengths", [])[:3])
        all_weaknesses.extend(result.get("weaknesses", [])[:3])

    overall_score = max(0, min(overall_score, 100))

    # ── Label ──────────────────────────────────────────────────────────────────
    if overall_score >= ATS_SCORE_EXCELLENT:
        label = "Excellent"
    elif overall_score >= ATS_SCORE_GOOD:
        label = "Good"
    elif overall_score >= ATS_SCORE_AVERAGE:
        label = "Average"
    else:
        label = "Poor"

    return {
        "overall_score": overall_score,
        "section_scores": section_scores,
        "strengths":      all_strengths[:10],
        "weaknesses":     all_weaknesses[:10],
        "label":          label,
    }
