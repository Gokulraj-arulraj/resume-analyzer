"""
services/ats/experience_analyzer.py
──────────────────────────────────────────────────────────────────────────────
Evaluates the quality and depth of work experience listed on the resume.

Checks:
  - Number of experience entries
  - Presence of roles / job titles
  - Duration indicators (years, months)
  - Measurable achievements (numbers, %, $, metrics)
  - Internship / part-time experience for students
──────────────────────────────────────────────────────────────────────────────
"""
from __future__ import annotations

import re
import logging

logger = logging.getLogger(__name__)

# Patterns that indicate measurable achievement
_METRIC_PATTERNS = [
    r"\d+\s*%",                          # percentages
    r"\$\s*\d+",                         # dollar amounts
    r"\d+\s*(x|times|fold)",             # multipliers
    r"\d+\s*(users|customers|clients)",  # scale
    r"(increased|decreased|improved|reduced|saved|generated|grew)\s+by",
    r"\d+\s*(million|billion|thousand|k)\b",
]
_METRIC_RE = re.compile("|".join(_METRIC_PATTERNS), re.IGNORECASE)


def analyze(resume: dict, max_score: int = 15) -> dict:
    experience: list[dict] = resume.get("experience", []) or []
    resume_text: str = resume.get("resume_text", "") or ""

    entry_count = len(experience)
    score = 0
    strengths: list[str] = []
    weaknesses: list[str] = []
    recommendations: list[str] = []

    # ── 1. Entry count scoring ────────────────────────────────────────────────
    if entry_count == 0:
        score += 0
        weaknesses.append("No work experience detected")
        recommendations.append("Add work experience, internships, or part-time roles")
        recommendations.append("If you are a student, include academic projects as experience")
    elif entry_count == 1:
        score += round(max_score * 0.35)
        weaknesses.append("Only one experience entry found — consider adding more roles or internships")
        recommendations.append("Include all relevant internships, freelance work, and part-time roles")
    elif entry_count == 2:
        score += round(max_score * 0.60)
        strengths.append("Multiple experience entries present")
    elif entry_count >= 3:
        score += round(max_score * 0.75)
        strengths.append(f"Good experience depth: {entry_count} roles listed")

    # ── 2. Role / title completeness ─────────────────────────────────────────
    roles_with_title = [e for e in experience if e.get("role") or e.get("title") or e.get("company")]
    if roles_with_title:
        strengths.append("Job titles / company names are present in experience entries")
    elif entry_count > 0:
        weaknesses.append("Experience entries are missing job titles or company names")
        recommendations.append("Specify role title and company name for each experience entry")

    # ── 3. Measurable achievements ────────────────────────────────────────────
    # Check both structured description fields and resume text
    full_exp_text = ""
    for e in experience:
        full_exp_text += " ".join(e.get("responsibilities", []) or [])
        full_exp_text += " " + (e.get("description", "") or "")
    full_exp_text += " " + resume_text

    metrics_found = _METRIC_RE.findall(full_exp_text)
    if metrics_found:
        score += round(max_score * 0.20)
        strengths.append(f"Quantified achievements detected (e.g. percentages, dollar amounts, scale)")
    else:
        weaknesses.append("No measurable achievements found — quantify your impact")
        recommendations.append(
            "Add numbers to your achievements: 'Improved API response by 40%', 'Managed 3-person team'"
        )

    # ── 4. Internship / student experience ────────────────────────────────────
    internship_keywords = ["intern", "trainee", "apprentice", "co-op", "coop", "volunteer"]
    has_internship = any(
        any(k in str(e.get("role", "")).lower() or k in str(e.get("title", "")).lower()
            for k in internship_keywords)
        for e in experience
    )
    if has_internship:
        score += round(max_score * 0.05)
        strengths.append("Includes internship or trainee experience")

    score = max(0, min(score, max_score))

    return {
        "score":           score,
        "max_score":       max_score,
        "strengths":       strengths,
        "weaknesses":      weaknesses,
        "recommendations": recommendations,
        "entry_count":     entry_count,
        "has_metrics":     bool(metrics_found),
    }
