"""
services/ats/ats_engine.py
──────────────────────────────────────────────────────────────────────────────
ATS Engine — the top-level orchestrator.

Calls every analyzer in sequence, collects results, passes them to
score_calculator and suggestion_generator, then returns a complete
ats_report dict ready for database storage.
──────────────────────────────────────────────────────────────────────────────
"""
from __future__ import annotations

import logging
from datetime import datetime, timezone

from config import ATS_WEIGHTS, ATS_ENGINE_VERSION
from services.ats import (
    contact_analyzer,
    structure_analyzer,
    formatting_analyzer,
    skills_analyzer,
    experience_analyzer,
    project_analyzer,
    education_analyzer,
    keyword_analyzer,
    action_verb_analyzer,
    grammar_analyzer,
    suggestion_generator,
    score_calculator,
)

logger = logging.getLogger(__name__)


def run(resume: dict) -> dict:
    """
    Run all analyzers on a resume document and return a complete ats_report.

    Args:
        resume: Full resume document from MongoDB (as a Python dict).

    Returns:
        ats_report dict with:
          overall_score, section_scores, section_details,
          strengths, weaknesses, suggestions,
          missing_sections, missing_keywords,
          generated_at, version
    """
    logger.info("[ATS] Starting analysis for resume_id=%s", resume.get("resume_id", "?"))

    # ── Run every analyzer ────────────────────────────────────────────────────
    results: dict[str, dict] = {}

    try:
        results["contact"] = contact_analyzer.analyze(resume, max_score=ATS_WEIGHTS["contact"])
    except Exception as exc:
        logger.warning("[ATS] contact_analyzer failed: %s", exc)
        results["contact"] = _empty_result(ATS_WEIGHTS["contact"])

    try:
        results["structure"] = structure_analyzer.analyze(resume, max_score=ATS_WEIGHTS["structure"])
    except Exception as exc:
        logger.warning("[ATS] structure_analyzer failed: %s", exc)
        results["structure"] = _empty_result(ATS_WEIGHTS["structure"])

    try:
        results["formatting"] = formatting_analyzer.analyze(resume, max_score=ATS_WEIGHTS["formatting"])
    except Exception as exc:
        logger.warning("[ATS] formatting_analyzer failed: %s", exc)
        results["formatting"] = _empty_result(ATS_WEIGHTS["formatting"])

    try:
        results["skills"] = skills_analyzer.analyze(resume, max_score=ATS_WEIGHTS["skills"])
    except Exception as exc:
        logger.warning("[ATS] skills_analyzer failed: %s", exc)
        results["skills"] = _empty_result(ATS_WEIGHTS["skills"])

    try:
        results["experience"] = experience_analyzer.analyze(resume, max_score=ATS_WEIGHTS["experience"])
    except Exception as exc:
        logger.warning("[ATS] experience_analyzer failed: %s", exc)
        results["experience"] = _empty_result(ATS_WEIGHTS["experience"])

    try:
        results["projects"] = project_analyzer.analyze(resume, max_score=ATS_WEIGHTS["projects"])
    except Exception as exc:
        logger.warning("[ATS] project_analyzer failed: %s", exc)
        results["projects"] = _empty_result(ATS_WEIGHTS["projects"])

    try:
        results["education"] = education_analyzer.analyze(resume, max_score=ATS_WEIGHTS["education"])
    except Exception as exc:
        logger.warning("[ATS] education_analyzer failed: %s", exc)
        results["education"] = _empty_result(ATS_WEIGHTS["education"])

    try:
        results["keywords"] = keyword_analyzer.analyze(resume, max_score=ATS_WEIGHTS["keywords"])
    except Exception as exc:
        logger.warning("[ATS] keyword_analyzer failed: %s", exc)
        results["keywords"] = _empty_result(ATS_WEIGHTS["keywords"])

    try:
        results["action_verbs"] = action_verb_analyzer.analyze(resume, max_score=ATS_WEIGHTS["action_verbs"])
    except Exception as exc:
        logger.warning("[ATS] action_verb_analyzer failed: %s", exc)
        results["action_verbs"] = _empty_result(ATS_WEIGHTS["action_verbs"])

    try:
        results["grammar"] = grammar_analyzer.analyze(resume, max_score=ATS_WEIGHTS["grammar"])
    except Exception as exc:
        logger.warning("[ATS] grammar_analyzer failed: %s", exc)
        results["grammar"] = _empty_result(ATS_WEIGHTS["grammar"])

    # ── Calculate final scores ────────────────────────────────────────────────
    try:
        scored = score_calculator.calculate(results)
    except Exception as exc:
        logger.exception("[ATS] score_calculator failed: %s", exc)
        scored = {
            "overall_score": 0, "section_scores": {},
            "strengths": [], "weaknesses": [], "label": "Poor",
        }

    # ── Generate suggestions ──────────────────────────────────────────────────
    try:
        suggestions = suggestion_generator.generate(results)
    except Exception as exc:
        logger.warning("[ATS] suggestion_generator failed: %s", exc)
        suggestions = []

    # ── Extract cross-cutting fields ──────────────────────────────────────────
    missing_sections = results.get("structure", {}).get("missing_sections", [])
    missing_keywords = results.get("keywords", {}).get("missing_keywords", [])

    # Flatten per-section details for storage
    section_details = {
        key: {
            "score":           res.get("score", 0),
            "max_score":       res.get("max_score", ATS_WEIGHTS.get(key, 0)),
            "strengths":       res.get("strengths", []),
            "weaknesses":      res.get("weaknesses", []),
            "recommendations": res.get("recommendations", []),
        }
        for key, res in results.items()
    }

    report = {
        "overall_score":   scored["overall_score"],
        "label":           scored["label"],
        "section_scores":  scored["section_scores"],
        "section_details": section_details,
        "strengths":       scored["strengths"],
        "weaknesses":      scored["weaknesses"],
        "suggestions":     suggestions,
        "missing_sections": missing_sections,
        "missing_keywords": missing_keywords,
        "generated_at":    datetime.now(timezone.utc).isoformat(),
        "version":         ATS_ENGINE_VERSION,
    }

    logger.info(
        "[ATS] Analysis complete — overall_score=%d label=%s",
        report["overall_score"], report["label"]
    )
    return report


# ── Helpers ───────────────────────────────────────────────────────────────────

def _empty_result(max_score: int) -> dict:
    """Fallback result when an analyzer raises an exception."""
    return {
        "score":           0,
        "max_score":       max_score,
        "strengths":       [],
        "weaknesses":      ["Analyzer encountered an error"],
        "recommendations": [],
    }
