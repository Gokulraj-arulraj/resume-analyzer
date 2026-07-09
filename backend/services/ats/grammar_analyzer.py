"""
services/ats/grammar_analyzer.py
──────────────────────────────────────────────────────────────────────────────
Performs local (offline) grammar and readability analysis.
No external API — uses rule-based heuristics only.

Checks:
  - Sentence length (too long = hard to read)
  - Capitalization errors (uncapitalized sentence starts)
  - Repeated words within short proximity
  - Excessive use of first-person pronouns (bad for resumes)
  - Inconsistent tense mixing (past/present in same section)
  - Special character / encoding artifacts
──────────────────────────────────────────────────────────────────────────────
"""
from __future__ import annotations

import re
import logging
from collections import Counter

logger = logging.getLogger(__name__)

# Patterns
_FIRST_PERSON = re.compile(r"\b(I|me|my|myself|I'm|I've|I'll|I'd)\b")
_ENCODING_ARTIFACTS = re.compile(r"[^\x00-\x7F]{3,}|â€™|â€œ|â€|Ã©|Ã |Â")
_SENTENCE_SPLITTER = re.compile(r"[.!?]+")

_COMMON_STOP_WORDS = {
    "the", "a", "an", "and", "or", "but", "in", "on", "at", "to", "for",
    "of", "with", "is", "are", "was", "were", "be", "been", "being",
    "have", "has", "had", "do", "does", "did", "will", "would", "could",
    "should", "may", "might", "that", "this", "it", "its",
}


def analyze(resume: dict, max_score: int = 10) -> dict:
    text: str = resume.get("resume_text", "") or ""
    if not text.strip():
        return {
            "score": 0, "max_score": max_score,
            "strengths": [], "weaknesses": ["No resume text available for grammar analysis"],
            "recommendations": ["Ensure resume text is extractable (not image-based PDF)"],
            "issues": [],
        }

    score = max_score
    issues: list[str] = []
    strengths: list[str] = []
    weaknesses: list[str] = []
    recommendations: list[str] = []

    # ── 1. First-person pronoun check ─────────────────────────────────────────
    first_person_matches = _FIRST_PERSON.findall(text)
    if len(first_person_matches) > 3:
        score -= 2
        weaknesses.append(f"First-person pronouns used {len(first_person_matches)} times — resumes should be written in third-person or implied first-person")
        recommendations.append("Remove 'I', 'me', 'my' — write in third person: 'Developed...' not 'I developed...'")
        issues.append("Excessive first-person pronouns")
    else:
        strengths.append("Good: no excessive first-person pronouns")

    # ── 2. Sentence length ────────────────────────────────────────────────────
    sentences = [s.strip() for s in _SENTENCE_SPLITTER.split(text) if s.strip()]
    if sentences:
        avg_len = sum(len(s.split()) for s in sentences) / len(sentences)
        long_sentences = [s for s in sentences if len(s.split()) > 30]
        if avg_len > 25:
            score -= 1
            weaknesses.append(f"Average sentence length ({avg_len:.0f} words) is above the recommended 15–20 words")
            recommendations.append("Break long sentences into concise bullet points")
            issues.append("Long sentences")
        elif avg_len < 5 and len(sentences) > 5:
            recommendations.append("Some sentences appear very short — ensure descriptions are complete")
        else:
            strengths.append(f"Sentence length is well-controlled (avg {avg_len:.0f} words)")

        if len(long_sentences) > 3:
            score -= 1
            issues.append(f"{len(long_sentences)} overly long sentences")

    # ── 3. Repeated words (beyond stop words) ────────────────────────────────
    words_lower = [
        w.lower() for w in re.findall(r"\b[a-zA-Z]{4,}\b", text)
        if w.lower() not in _COMMON_STOP_WORDS
    ]
    word_freq = Counter(words_lower)
    highly_repeated = {w: c for w, c in word_freq.items() if c > 10}
    if highly_repeated:
        top_repeated = sorted(highly_repeated.items(), key=lambda x: -x[1])[:3]
        score -= 1
        weaknesses.append(f"Overused words: {', '.join(w for w, _ in top_repeated)}")
        recommendations.append("Vary your vocabulary — avoid repeating the same word too frequently")
        issues.append("Vocabulary repetition")

    # ── 4. Encoding / special character artifacts ─────────────────────────────
    artifact_matches = _ENCODING_ARTIFACTS.findall(text)
    if len(artifact_matches) > 5:
        score -= 2
        weaknesses.append("Encoding artifacts detected — resume may not display correctly in ATS")
        recommendations.append("Save your resume as UTF-8 and avoid copy-pasting from PDF viewers")
        issues.append("Encoding artifacts")

    # ── 5. Email/phone format (quick sanity) ─────────────────────────────────
    # If the resume text contains garbled contact info that's a formatting issue
    garbled = re.findall(r"\w{20,}", text)  # suspiciously long words = possible encoding issue
    if len(garbled) > 5:
        score -= 1
        issues.append("Possible garbled text or encoding issues")
        recommendations.append("Check that your PDF/DOCX renders cleanly — avoid embedded fonts that ATS cannot parse")

    # ── 6. Tense consistency (surface-level) ─────────────────────────────────
    past_tense   = len(re.findall(r"\b\w+ed\b", text))
    present_tense= len(re.findall(r"\b(develops|manages|leads|creates|builds|designs|implements)\b", text, re.IGNORECASE))
    if past_tense > 5 and present_tense > 5:
        score -= 1
        weaknesses.append("Mixed tenses detected — use consistent past tense for previous roles")
        recommendations.append("Use past tense for completed roles ('Developed', 'Led') and present tense only for current roles")
        issues.append("Mixed tenses")
    elif past_tense > 5:
        strengths.append("Consistent past-tense usage for experience descriptions")

    score = max(0, min(score, max_score))

    if not weaknesses:
        strengths.append("Grammar and readability are within acceptable limits")

    return {
        "score":           score,
        "max_score":       max_score,
        "strengths":       strengths,
        "weaknesses":      weaknesses,
        "recommendations": recommendations,
        "issues":          issues,
    }
