"""
services/ats/contact_analyzer.py
──────────────────────────────────────────────────────────────────────────────
Analyzes the contact information completeness of a resume.

Checks: name, email, phone, linkedin, github, portfolio.
Returns a score (0 – max_score) and structured feedback.
──────────────────────────────────────────────────────────────────────────────
"""
from __future__ import annotations

import logging

logger = logging.getLogger(__name__)


def analyze(resume: dict, max_score: int = 5) -> dict:
    """
    Args:
        resume:    Full resume document from MongoDB.
        max_score: Maximum points this section can earn (from ats_weights).

    Returns:
        {
            "score": int,
            "max_score": int,
            "strengths": [str],
            "weaknesses": [str],
            "recommendations": [str],
            "missing_fields": [str],
            "present_fields": [str],
        }
    """
    fields = {
        "name":      ("candidate_name", "Full name"),
        "email":     ("email",          "Email address"),
        "phone":     ("phone",          "Phone number"),
        "linkedin":  ("linkedin",       "LinkedIn profile"),
        "github":    ("github",         "GitHub profile"),
        "portfolio": ("portfolio",      "Portfolio/website"),
    }

    # Required fields (name, email, phone) carry the most weight
    required = {"name", "email", "phone"}
    present: list[str] = []
    missing: list[str] = []

    for key, (field, label) in fields.items():
        value = resume.get(field, "")
        if value and str(value).strip():
            present.append(label)
        else:
            missing.append(label)

    # Score calculation: required fields are weighted 3× optional ones
    required_missing = sum(
        1 for k, (f, _) in fields.items()
        if k in required and not str(resume.get(f, "")).strip()
    )
    optional_present = sum(
        1 for k, (f, _) in fields.items()
        if k not in required and str(resume.get(f, "")).strip()
    )

    # Start from max, deduct for missing required fields
    score = max_score
    score -= required_missing * max(1, max_score // 3)
    # Bonus for optional fields (linkedin, github, portfolio)
    optional_bonus = min(optional_present * (max_score // 10), max_score // 5)
    score += optional_bonus
    score = max(0, min(score, max_score))

    strengths: list[str] = []
    weaknesses: list[str] = []
    recommendations: list[str] = []

    if not str(resume.get("candidate_name", "")).strip():
        weaknesses.append("Candidate name is missing")
        recommendations.append("Add your full name at the top of the resume")
    else:
        strengths.append("Full name is present")

    if not str(resume.get("email", "")).strip():
        weaknesses.append("Email address is missing")
        recommendations.append("Include a professional email address")
    else:
        strengths.append("Email address is present")

    if not str(resume.get("phone", "")).strip():
        weaknesses.append("Phone number is missing")
        recommendations.append("Add a phone number for easy recruiter contact")
    else:
        strengths.append("Phone number is present")

    if not str(resume.get("linkedin", "")).strip():
        recommendations.append("Add your LinkedIn profile URL to increase credibility")
    else:
        strengths.append("LinkedIn profile included")

    if not str(resume.get("github", "")).strip():
        recommendations.append("Add your GitHub profile to showcase real code")
    else:
        strengths.append("GitHub profile included")

    return {
        "score":           score,
        "max_score":       max_score,
        "strengths":       strengths,
        "weaknesses":      weaknesses,
        "recommendations": recommendations,
        "missing_fields":  missing,
        "present_fields":  present,
    }
