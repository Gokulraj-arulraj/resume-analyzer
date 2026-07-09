"""
services/ats/suggestion_generator.py
──────────────────────────────────────────────────────────────────────────────
Aggregates weaknesses from all analyzers and produces a prioritized,
actionable suggestions list.

All logic is 100% rule-based — no Gemini, no external AI.
──────────────────────────────────────────────────────────────────────────────
"""
from __future__ import annotations

import logging

logger = logging.getLogger(__name__)


def generate(analyzer_results: dict) -> list[str]:
    """
    Build a de-duplicated, prioritized list of improvement suggestions
    by collecting all recommendations from each analyzer result.

    Priority order (highest first):
      1. Contact (foundational — must-have)
      2. Structure (critical for ATS parsing)
      3. Skills (biggest score weight)
      4. Experience + Projects (tied for second weight)
      5. Keywords (ATS filters)
      6. Grammar
      7. Formatting
      8. Education
      9. Action Verbs

    Args:
        analyzer_results: dict keyed by analyzer name, each value is
                          the result dict from that analyzer.

    Returns:
        Ordered list of unique suggestion strings.
    """
    priority_order = [
        "contact",
        "structure",
        "skills",
        "experience",
        "projects",
        "keywords",
        "grammar",
        "formatting",
        "education",
        "action_verbs",
    ]

    suggestions: list[str] = []
    seen: set[str] = set()

    def _add(text: str) -> None:
        # Normalize and deduplicate
        key = text.strip().lower()[:80]
        if key and key not in seen:
            seen.add(key)
            suggestions.append(text.strip())

    for section in priority_order:
        result = analyzer_results.get(section, {})
        for rec in result.get("recommendations", []):
            _add(rec)

    # Also add weaknesses that don't already have a recommendation
    for section in priority_order:
        result = analyzer_results.get(section, {})
        for weakness in result.get("weaknesses", []):
            # Only add if not already surfaced as a recommendation
            key = weakness.strip().lower()[:80]
            if key and key not in seen:
                # Convert weakness statement to an actionable suggestion
                _add(f"Address: {weakness}")

    return suggestions[:20]  # Return top 20 suggestions maximum
