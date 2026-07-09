"""
services/ats/action_verb_analyzer.py
──────────────────────────────────────────────────────────────────────────────
Rewards resumes that open experience / project bullet points with strong,
results-oriented action verbs.

Strategy:
  - Collect all bullet point lines from resume text
  - Check the first word of each bullet
  - Compare against a curated list of strong resume verbs
──────────────────────────────────────────────────────────────────────────────
"""
from __future__ import annotations

import re
import logging

logger = logging.getLogger(__name__)

# ─── Strong resume action verbs ───────────────────────────────────────────────
STRONG_ACTION_VERBS: set[str] = {
    # Building
    "built",  "developed",  "designed",  "created",  "engineered",
    "architected", "constructed", "launched", "shipped", "released",
    # Improving
    "optimized", "improved", "enhanced", "upgraded", "modernized",
    "refactored", "accelerated", "streamlined", "simplified", "reduced",
    # Delivery / management
    "implemented", "deployed", "delivered", "integrated", "automated",
    "managed", "led", "coordinated", "supervised", "directed",
    # Research / analysis
    "analyzed", "researched", "investigated", "evaluated", "assessed",
    "designed", "prototyped", "tested", "validated", "documented",
    # Impact / collaboration
    "collaborated", "mentored", "trained", "supported", "facilitated",
    "contributed", "maintained", "resolved", "migrated", "configured",
    # Data / metrics
    "measured", "tracked", "monitored", "reported", "audited", "modeled",
}

# Weak / vague words to flag
WEAK_VERBS: set[str] = {
    "worked", "helped", "assisted", "did", "made", "was", "were",
    "used", "got", "went",
}


def analyze(resume: dict, max_score: int = 5) -> dict:
    text: str = resume.get("resume_text", "") or ""

    # Extract bullet lines
    bullet_lines = [
        l.strip() for l in text.splitlines()
        if l.strip() and l.strip()[0] in ("•", "-", "*", "·", "–", "▪")
    ]

    # Also look for lines starting with a capitalized verb (not a bullet)
    cap_verb_lines = [
        l.strip() for l in text.splitlines()
        if re.match(r"^[A-Z][a-z]+", l.strip())
    ]

    all_lines = bullet_lines + cap_verb_lines

    found_strong: set[str] = set()
    found_weak: set[str] = set()

    for line in all_lines:
        words = re.findall(r"[a-zA-Z]+", line)
        if not words:
            continue
        first = words[0].lower()
        if first in STRONG_ACTION_VERBS:
            found_strong.add(first)
        elif first in WEAK_VERBS:
            found_weak.add(first)

    # Also search full text for any strong verb occurrence
    text_lower = text.lower()
    verb_occurrences: dict[str, int] = {}
    for verb in STRONG_ACTION_VERBS:
        count = len(re.findall(r"\b" + verb + r"\b", text_lower))
        if count > 0:
            verb_occurrences[verb] = count
            found_strong.add(verb)

    # ── Score calculation ─────────────────────────────────────────────────────
    total_strong = len(found_strong)
    # 4 = full credit, linear scale below that
    score = round(min(total_strong / 4, 1.0) * max_score)
    score = max(0, min(score, max_score))

    strengths: list[str] = []
    weaknesses: list[str] = []
    recommendations: list[str] = []

    if total_strong >= 6:
        strengths.append(f"Excellent use of action verbs: {', '.join(sorted(found_strong)[:6])}")
    elif total_strong >= 3:
        strengths.append(f"Good action verbs present: {', '.join(sorted(found_strong)[:5])}")
    elif total_strong > 0:
        weaknesses.append(f"Few strong action verbs detected ({total_strong})")
        recommendations.append("Start more bullet points with strong verbs: Built, Deployed, Optimized")
    else:
        weaknesses.append("No strong action verbs detected in resume")
        recommendations.append(
            "Begin each bullet point with a strong action verb: "
            "Developed, Designed, Implemented, Optimized, Automated"
        )

    if found_weak:
        weaknesses.append(f"Vague verbs detected: {', '.join(found_weak)} — replace with stronger alternatives")
        recommendations.append(
            f"Replace weak verbs ({', '.join(found_weak)}) with impactful alternatives like "
            "'Developed', 'Engineered', or 'Delivered'"
        )

    return {
        "score":           score,
        "max_score":       max_score,
        "strengths":       strengths,
        "weaknesses":      weaknesses,
        "recommendations": recommendations,
        "strong_verbs":    sorted(found_strong),
        "weak_verbs":      sorted(found_weak),
        "verb_count":      total_strong,
    }
