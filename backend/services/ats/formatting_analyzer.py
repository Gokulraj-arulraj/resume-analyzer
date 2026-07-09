"""
services/ats/formatting_analyzer.py
──────────────────────────────────────────────────────────────────────────────
Evaluates the formatting quality of a resume based on extracted text and
metadata. Does NOT require raw PDF/DOCX — works from parsed fields.

Checks:
  - Resume length (word count / page count)
  - Heading/section presence
  - Consistent bullet usage
  - Excessive whitespace or very long paragraphs
  - Appropriate line / section density
──────────────────────────────────────────────────────────────────────────────
"""
from __future__ import annotations

import re
import logging

logger = logging.getLogger(__name__)

# Ideal resume metrics
_IDEAL_WORD_COUNT_MIN = 300
_IDEAL_WORD_COUNT_MAX = 800
_IDEAL_PAGE_MIN       = 1
_IDEAL_PAGE_MAX       = 2
_MAX_BULLET_LEN       = 25   # words — bullets longer than this hurt readability


def analyze(resume: dict, max_score: int = 10) -> dict:
    text: str = resume.get("resume_text", "") or ""
    page_count: int = resume.get("page_count", 1) or 1
    words = text.split()
    word_count = len(words)

    score = max_score
    strengths: list[str] = []
    weaknesses: list[str] = []
    recommendations: list[str] = []

    # ── 1. Page count check ──────────────────────────────────────────────────
    if _IDEAL_PAGE_MIN <= page_count <= _IDEAL_PAGE_MAX:
        strengths.append(f"Resume length ({page_count} page{'s' if page_count > 1 else ''}) is ideal for ATS")
    elif page_count > 2:
        score -= 2
        weaknesses.append(f"Resume is {page_count} pages long — ATS systems prefer 1–2 pages")
        recommendations.append("Condense your resume to 1–2 pages for best ATS compatibility")
    else:
        score -= 1
        weaknesses.append("Could not determine page count — ensure your resume has clear page breaks")

    # ── 2. Word count ────────────────────────────────────────────────────────
    if word_count < _IDEAL_WORD_COUNT_MIN:
        score -= 3
        weaknesses.append(f"Resume text is very sparse ({word_count} words) — too little content for ATS")
        recommendations.append("Expand your descriptions with more detail, technologies, and achievements")
    elif word_count > _IDEAL_WORD_COUNT_MAX * 2:
        score -= 1
        weaknesses.append(f"Resume is very long ({word_count} words) — consider trimming older or irrelevant content")
    else:
        strengths.append(f"Resume word count ({word_count}) is within the ATS-friendly range")

    # ── 3. Bullet point usage ────────────────────────────────────────────────
    bullet_lines = [l.strip() for l in text.splitlines() if l.strip().startswith(("•", "-", "*", "·", "–", "▪"))]
    if len(bullet_lines) >= 5:
        strengths.append("Good use of bullet points for readability")
    elif len(bullet_lines) > 0:
        recommendations.append("Use more bullet points to make achievements scannable")
    else:
        score -= 1
        weaknesses.append("No bullet points detected — consider using them for experience/project items")
        recommendations.append("Use bullet points (•, -, *) throughout your Experience and Projects sections")

    # ── 4. Very long bullet lines (hard for ATS to parse) ───────────────────
    long_bullets = [b for b in bullet_lines if len(b.split()) > _MAX_BULLET_LEN]
    if long_bullets:
        score -= 1
        weaknesses.append(f"{len(long_bullets)} bullet point(s) are too long (>{_MAX_BULLET_LEN} words)")
        recommendations.append("Keep bullet points concise — 1–2 sentences, under 25 words each")

    # ── 5. Consistent capitalization (section headings) ──────────────────────
    all_caps_lines = [l.strip() for l in text.splitlines()
                      if l.strip() and l.strip().isupper() and len(l.strip()) > 3]
    mixed_case_headings = [l.strip() for l in text.splitlines()
                           if l.strip() and l.strip().istitle() and 2 < len(l.strip().split()) <= 5]
    if all_caps_lines or mixed_case_headings:
        strengths.append("Section headings use consistent capitalization")
    else:
        recommendations.append("Use clearly capitalized section headings (e.g. EDUCATION, Work Experience)")

    # ── 6. Excessive repeated whitespace ────────────────────────────────────
    blank_lines = sum(1 for l in text.splitlines() if not l.strip())
    total_lines = len(text.splitlines()) or 1
    blank_ratio = blank_lines / total_lines
    if blank_ratio > 0.5:
        score -= 1
        weaknesses.append("Resume has excessive blank lines — this may confuse ATS parsers")
        recommendations.append("Remove excessive blank lines; use structured sections instead")

    score = max(0, min(score, max_score))

    return {
        "score":           score,
        "max_score":       max_score,
        "strengths":       strengths,
        "weaknesses":      weaknesses,
        "recommendations": recommendations,
        "word_count":      word_count,
        "page_count":      page_count,
        "bullet_count":    len(bullet_lines),
    }
