"""
services/ats/keyword_analyzer.py
──────────────────────────────────────────────────────────────────────────────
Evaluates ATS-critical keyword coverage.

Maintains a configurable keyword database across technology domains.
Measures keyword presence and density in the resume text.
──────────────────────────────────────────────────────────────────────────────
"""
from __future__ import annotations

import re
import logging

logger = logging.getLogger(__name__)

# ─── ATS Keyword Database ─────────────────────────────────────────────────────
KEYWORD_DATABASE: dict[str, list[str]] = {
    "Programming": [
        "python", "java", "javascript", "typescript", "c++", "c#", "go",
        "rust", "kotlin", "swift", "php", "ruby", "scala", "dart", "r",
    ],
    "Frameworks": [
        "react", "angular", "vue", "django", "flask", "spring", "express",
        "fastapi", "next.js", "laravel", "rails", "bootstrap", "tailwind",
    ],
    "Database": [
        "sql", "mysql", "postgresql", "mongodb", "redis", "sqlite",
        "elasticsearch", "dynamodb", "cassandra", "oracle",
    ],
    "Cloud": [
        "aws", "azure", "gcp", "heroku", "vercel", "netlify", "cloudflare",
        "lambda", "ec2", "s3", "cloud functions", "app engine",
    ],
    "DevOps": [
        "docker", "kubernetes", "terraform", "ansible", "jenkins", "git",
        "github", "gitlab", "ci/cd", "devops", "helm", "nginx",
    ],
    "Testing": [
        "unit testing", "integration testing", "selenium", "pytest", "jest",
        "cypress", "testng", "junit", "tdd", "bdd", "postman",
    ],
    "Networking": [
        "tcp/ip", "http", "rest", "api", "microservices", "websocket",
        "grpc", "graphql", "oauth", "jwt", "ssl", "tls",
    ],
    "Data & AI": [
        "machine learning", "deep learning", "nlp", "tensorflow", "pytorch",
        "pandas", "numpy", "data analysis", "data science", "sql", "etl",
    ],
}


def analyze(resume: dict, max_score: int = 10) -> dict:
    text: str = (resume.get("resume_text", "") or "").lower()
    # Also pull raw skills as additional keyword source
    skills_text = " ".join(str(s).lower() for s in resume.get("raw_skills", []) or [])
    full_text = text + " " + skills_text

    total_in_db = sum(len(v) for v in KEYWORD_DATABASE.values())
    found: list[str] = []
    missing: list[str] = []
    category_hits: dict[str, list[str]] = {}

    for category, keywords in KEYWORD_DATABASE.items():
        hits: list[str] = []
        cat_missing: list[str] = []
        for kw in keywords:
            if re.search(r"\b" + re.escape(kw) + r"\b", full_text):
                hits.append(kw)
                found.append(kw)
            else:
                cat_missing.append(kw)
        category_hits[category] = hits
        # Only report top-3 missing per category for brevity
        missing.extend(cat_missing[:3])

    # ── Score calculation ─────────────────────────────────────────────────────
    # 1. Category coverage (how many tech domains are represented)
    cats_hit = sum(1 for hits in category_hits.values() if hits)
    total_cats = len(KEYWORD_DATABASE)
    cat_score = (cats_hit / total_cats) * (max_score * 0.50)

    # 2. Raw keyword count (capped at 30 keywords = full credit)
    count_score = min(len(found) / 30, 1.0) * (max_score * 0.50)

    score = round(cat_score + count_score)
    score = max(0, min(score, max_score))

    # ── Feedback ──────────────────────────────────────────────────────────────
    strengths: list[str] = []
    weaknesses: list[str] = []
    recommendations: list[str] = []

    for cat, hits in category_hits.items():
        if hits:
            strengths.append(f"{cat}: {', '.join(hits[:4])}")

    if len(found) >= 20:
        strengths.append(f"Excellent keyword coverage: {len(found)} ATS keywords detected")
    elif len(found) >= 10:
        strengths.append(f"Good keyword presence: {len(found)} keywords detected")
    elif len(found) >= 5:
        weaknesses.append(f"Limited keyword coverage: only {len(found)} ATS keywords found")
        recommendations.append("Add more industry-standard keywords to pass ATS filters")
    else:
        weaknesses.append("Very low keyword coverage — resume may be rejected by ATS filters")
        recommendations.append("Include specific technology names, tools, and frameworks from each domain")

    empty_cats = [cat for cat, hits in category_hits.items() if not hits]
    for cat in empty_cats:
        recommendations.append(f"Add {cat.lower()} keywords (e.g., {', '.join(KEYWORD_DATABASE[cat][:3])})")

    # Deduplicate missing keywords
    seen = set()
    unique_missing = []
    for kw in missing:
        if kw not in seen and kw not in found:
            seen.add(kw)
            unique_missing.append(kw)

    return {
        "score":            score,
        "max_score":        max_score,
        "strengths":        strengths,
        "weaknesses":       weaknesses,
        "recommendations":  recommendations,
        "top_keywords":     found[:20],
        "missing_keywords": unique_missing[:20],
        "categories_hit":   cats_hit,
        "keyword_count":    len(found),
    }
