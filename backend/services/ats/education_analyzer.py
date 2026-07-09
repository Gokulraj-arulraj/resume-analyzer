"""
services/ats/education_analyzer.py
──────────────────────────────────────────────────────────────────────────────
Evaluates the education section of a resume.

Checks:
  - Degree level detected (PhD > Master > Bachelor > Associate > Diploma)
  - Institution / college name present
  - Graduation year present
  - Field of study / major present
──────────────────────────────────────────────────────────────────────────────
"""
from __future__ import annotations

import re
import logging

logger = logging.getLogger(__name__)

# Degree level hierarchy — higher is better
_DEGREE_LEVELS = {
    5: ["phd", "ph.d", "doctorate", "doctor of philosophy"],
    4: ["master", "m.tech", "mtech", "m.s.", "ms", "mba", "m.e.", "me", "m.sc", "msc"],
    3: ["bachelor", "b.tech", "btech", "b.e.", "be", "b.sc", "bsc", "b.a.", "ba", "b.com", "bcom"],
    2: ["associate", "diploma", "polytechnic"],
    1: ["high school", "secondary", "12th", "10+2", "ssc", "hsc"],
}

# STEM field of study keywords that are particularly valued
_STEM_FIELDS = [
    "computer science", "information technology", "software engineering",
    "electrical", "electronics", "mechanical", "data science",
    "artificial intelligence", "machine learning", "cybersecurity",
    "computer engineering", "information systems",
]


def analyze(resume: dict, max_score: int = 10) -> dict:
    education: list[dict] = resume.get("education", []) or []
    resume_text: str = (resume.get("resume_text", "") or "").lower()

    strengths: list[str] = []
    weaknesses: list[str] = []
    recommendations: list[str] = []
    score = 0

    if not education:
        # Try to detect from raw text
        degree_in_text = any(
            any(kw in resume_text for kw in kws)
            for kws in _DEGREE_LEVELS.values()
        )
        if degree_in_text:
            score = round(max_score * 0.5)
            weaknesses.append("Education detected in text but not well-structured")
            recommendations.append("Structure your education with separate entries for degree, college, and year")
        else:
            score = 0
            weaknesses.append("No education information detected")
            recommendations.append("Add your highest degree, college name, and graduation year")
        return {
            "score": score, "max_score": max_score,
            "strengths": strengths, "weaknesses": weaknesses,
            "recommendations": recommendations,
            "degree_level": 0, "entry_count": 0,
        }

    best_degree_level = 0
    has_institution = False
    has_year = False
    has_field = False

    for edu in education:
        edu_str = " ".join(str(v) for v in edu.values()).lower()

        # Determine degree level
        for level, keywords in _DEGREE_LEVELS.items():
            if any(kw in edu_str for kw in keywords):
                best_degree_level = max(best_degree_level, level)
                break

        # Institution presence
        if edu.get("institution") or edu.get("college") or edu.get("university") or edu.get("school"):
            has_institution = True
        else:
            # Check raw text
            for kw in ["university", "college", "institute", "school of"]:
                if kw in edu_str:
                    has_institution = True
                    break

        # Year presence
        if edu.get("year") or edu.get("graduation_year") or re.search(r"\b(19|20)\d{2}\b", edu_str):
            has_year = True

        # Field of study / STEM
        if any(field in edu_str for field in _STEM_FIELDS):
            has_field = True

    # ── Score calculation ─────────────────────────────────────────────────────
    # Degree level: up to 60%
    degree_score = (best_degree_level / 5) * (max_score * 0.60)
    # Institution: 20%
    inst_score   = (max_score * 0.20) if has_institution else 0
    # Year: 10%
    year_score   = (max_score * 0.10) if has_year else 0
    # STEM field: 10%
    field_score  = (max_score * 0.10) if has_field else 0

    score = round(degree_score + inst_score + year_score + field_score)
    score = max(0, min(score, max_score))

    # Feedback
    if best_degree_level >= 3:
        strengths.append(f"Bachelor's degree or higher detected")
    elif best_degree_level >= 2:
        strengths.append("Diploma / Associate degree detected")
        recommendations.append("Consider pursuing a bachelor's degree to meet more job requirements")
    else:
        weaknesses.append("No recognized degree detected")
        recommendations.append("Clearly state your degree (e.g., B.Tech Computer Science)")

    if has_institution:
        strengths.append("College / university name is present")
    else:
        weaknesses.append("Institution name is missing from education section")
        recommendations.append("Add the name of your college or university")

    if has_year:
        strengths.append("Graduation year is present")
    else:
        recommendations.append("Add your graduation year (or expected graduation year)")

    if has_field:
        strengths.append("STEM / technical field of study detected")

    return {
        "score":           score,
        "max_score":       max_score,
        "strengths":       strengths,
        "weaknesses":      weaknesses,
        "recommendations": recommendations,
        "degree_level":    best_degree_level,
        "entry_count":     len(education),
    }
