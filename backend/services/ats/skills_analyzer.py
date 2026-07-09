"""
services/ats/skills_analyzer.py
──────────────────────────────────────────────────────────────────────────────
Evaluates the breadth and depth of technical and soft skills on the resume.

Uses a built-in canonical skill database organized into categories.
Matches extracted skills against each category to measure coverage.
──────────────────────────────────────────────────────────────────────────────
"""
from __future__ import annotations

import logging

logger = logging.getLogger(__name__)

# ─── Canonical skill database ─────────────────────────────────────────────────
TECHNICAL_SKILL_CATEGORIES: dict[str, list[str]] = {
    "Programming Languages": [
        "python", "java", "javascript", "typescript", "c", "c++", "c#",
        "go", "golang", "rust", "kotlin", "swift", "php", "ruby", "scala",
        "r", "dart", "matlab", "perl", "bash", "shell", "powershell",
    ],
    "Web Frameworks": [
        "react", "angular", "vue", "django", "flask", "fastapi", "spring",
        "node.js", "nodejs", "express", "next.js", "nextjs", "nuxt",
        "svelte", "laravel", "rails", "asp.net", "jquery", "graphql",
    ],
    "Databases": [
        "mysql", "postgresql", "postgres", "mongodb", "sqlite", "redis",
        "cassandra", "elasticsearch", "oracle", "sql server", "mssql",
        "dynamodb", "firebase", "supabase", "mariadb", "neo4j", "influxdb",
    ],
    "Cloud & DevOps": [
        "aws", "azure", "gcp", "google cloud", "docker", "kubernetes", "k8s",
        "terraform", "ansible", "jenkins", "github actions", "gitlab ci",
        "circleci", "helm", "prometheus", "grafana", "nginx", "apache",
    ],
    "Data & ML": [
        "tensorflow", "pytorch", "scikit-learn", "pandas", "numpy", "keras",
        "spark", "hadoop", "airflow", "kafka", "dbt", "tableau", "power bi",
        "machine learning", "deep learning", "nlp", "computer vision",
    ],
    "Testing": [
        "junit", "pytest", "selenium", "cypress", "jest", "mocha", "chai",
        "postman", "testng", "playwright", "cucumber", "robot framework",
    ],
    "Mobile": [
        "flutter", "react native", "android", "ios", "swift", "kotlin",
        "xamarin", "ionic",
    ],
    "Security": [
        "oauth", "jwt", "ssl", "tls", "penetration testing", "owasp",
        "cybersecurity", "encryption", "firewalls", "siem",
    ],
}

SOFT_SKILLS: list[str] = [
    "communication", "teamwork", "leadership", "problem-solving",
    "critical thinking", "adaptability", "time management", "collaboration",
    "creativity", "project management", "mentoring", "agile", "scrum",
]


def analyze(resume: dict, max_score: int = 20) -> dict:
    # Gather all skills from the resume (raw_skills list + resume text fallback)
    raw_skills: list[str] = [str(s).lower().strip() for s in resume.get("raw_skills", [])]
    resume_text_lower: str = (resume.get("resume_text", "") or "").lower()

    # Helper: is a skill mentioned anywhere in the resume?
    def _mentioned(skill: str) -> bool:
        return skill in raw_skills or skill in resume_text_lower

    # ── Technical skill category coverage ────────────────────────────────────
    category_hits: dict[str, list[str]] = {}
    for category, skills in TECHNICAL_SKILL_CATEGORIES.items():
        found = [s for s in skills if _mentioned(s)]
        category_hits[category] = found

    categories_covered = sum(1 for hits in category_hits.values() if hits)
    total_categories = len(TECHNICAL_SKILL_CATEGORIES)
    total_skills_found = sum(len(h) for h in category_hits.values())

    # ── Soft skills ───────────────────────────────────────────────────────────
    soft_skills_found = [s for s in SOFT_SKILLS if _mentioned(s)]

    # ── Score calculation ─────────────────────────────────────────────────────
    # 70% weight: category coverage breadth
    # 30% weight: total unique skill count
    coverage_score = (categories_covered / total_categories) * (max_score * 0.70)
    depth_score    = min(total_skills_found / 15, 1.0) * (max_score * 0.30)
    score = round(coverage_score + depth_score)
    score = max(0, min(score, max_score))

    # ── Build feedback ────────────────────────────────────────────────────────
    strengths: list[str] = []
    weaknesses: list[str] = []
    recommendations: list[str] = []
    missing_categories: list[str] = []

    for category, hits in category_hits.items():
        if hits:
            strengths.append(f"{category}: {', '.join(hits[:4])}")
        else:
            missing_categories.append(category)
            recommendations.append(f"Add {category.lower()} skills to broaden technical coverage")

    if soft_skills_found:
        strengths.append(f"Soft skills present: {', '.join(soft_skills_found[:4])}")
    else:
        recommendations.append("Mention soft skills (e.g. teamwork, leadership, communication)")

    if total_skills_found < 5:
        weaknesses.append("Very few technical skills detected — ATS systems reward varied skill sets")
    elif total_skills_found < 10:
        weaknesses.append("Skill diversity is limited — include skills from more technology domains")
    else:
        strengths.append(f"Strong skill profile: {total_skills_found} technologies across {categories_covered} categories")

    return {
        "score":              score,
        "max_score":          max_score,
        "strengths":          strengths,
        "weaknesses":         weaknesses,
        "recommendations":    recommendations,
        "matched_skills":     raw_skills[:30],
        "soft_skills_found":  soft_skills_found,
        "categories_covered": categories_covered,
        "missing_categories": missing_categories,
        "total_skills_found": total_skills_found,
    }
