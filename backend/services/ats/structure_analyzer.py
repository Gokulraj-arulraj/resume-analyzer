"""
services/ats/structure_analyzer.py
──────────────────────────────────────────────────────────────────────────────
Analyzes whether a resume contains the expected sections.

Detects these canonical sections:
    summary / objective    — nice to have
    education              — required
    experience             — required
    projects               — important
    skills                 — required
    certifications         — nice to have
    languages              — nice to have

Returns a score (0 – max_score) and lists of present / missing sections.
──────────────────────────────────────────────────────────────────────────────
"""
from __future__ import annotations

import logging

logger = logging.getLogger(__name__)

# ─── Section definitions ──────────────────────────────────────────────────────

_SECTIONS = {
    "education":       {"field": "education",       "required": True,  "label": "Education"},
    "experience":      {"field": "experience",      "required": True,  "label": "Work Experience"},
    "skills":          {"field": "raw_skills",      "required": True,  "label": "Skills"},
    "projects":        {"field": "projects",        "required": False, "label": "Projects"},
    "certifications":  {"field": "certifications",  "required": False, "label": "Certifications"},
    "languages":       {"field": "languages",       "required": False, "label": "Languages"},
    "summary":         {"field": "summary",         "required": False, "label": "Summary / Objective"},
}


def analyze(resume: dict, max_score: int = 10) -> dict:
    """
    Evaluate which resume sections are present.

    A section is considered present when its corresponding field is
    non-empty (list with ≥1 item, or non-empty string).
    """
    required_sections = [k for k, v in _SECTIONS.items() if v["required"]]
    optional_sections = [k for k, v in _SECTIONS.items() if not v["required"]]

    present: list[str] = []
    missing: list[str] = []

    for key, meta in _SECTIONS.items():
        field_val = resume.get(meta["field"])
        is_present = bool(
            field_val and (
                (isinstance(field_val, list) and len(field_val) > 0) or
                (isinstance(field_val, str)  and field_val.strip())
            )
        )
        if is_present:
            present.append(meta["label"])
        else:
            missing.append(meta["label"])

    # Score calculation
    required_total   = len(required_sections)
    required_present = sum(
        1 for k in required_sections
        if _SECTIONS[k]["label"] in present
    )
    optional_present = sum(
        1 for k in optional_sections
        if _SECTIONS[k]["label"] in present
    )

    # Required sections dominate (70% of score), optional sections add up to 30%
    req_score  = (required_present / required_total) * (max_score * 0.70) if required_total else 0
    opt_score  = (optional_present / len(optional_sections)) * (max_score * 0.30) if optional_sections else 0
    score = round(req_score + opt_score)
    score = max(0, min(score, max_score))

    strengths: list[str] = []
    weaknesses: list[str] = []
    recommendations: list[str] = []

    for label in present:
        strengths.append(f"{label} section detected")

    for label in missing:
        if any(_SECTIONS[k]["label"] == label and _SECTIONS[k]["required"]
               for k in _SECTIONS):
            weaknesses.append(f"Missing required section: {label}")
            recommendations.append(f"Add a dedicated '{label}' section")
        else:
            recommendations.append(f"Consider adding a '{label}' section to strengthen your resume")

    return {
        "score":            score,
        "max_score":        max_score,
        "strengths":        strengths,
        "weaknesses":       weaknesses,
        "recommendations":  recommendations,
        "present_sections": present,
        "missing_sections": missing,
    }
