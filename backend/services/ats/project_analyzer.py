"""
services/ats/project_analyzer.py
──────────────────────────────────────────────────────────────────────────────
Analyzes the Projects section of the resume.

Evaluates:
  - Project count
  - Description length and richness
  - Technologies mentioned per project
  - Use of action verbs
  - Overall project complexity signals
──────────────────────────────────────────────────────────────────────────────
"""
from __future__ import annotations

import re
import logging

logger = logging.getLogger(__name__)

# Action verbs that indicate active, results-oriented project work
_ACTION_VERBS = {
    "built", "developed", "designed", "created", "implemented", "engineered",
    "automated", "optimized", "deployed", "integrated", "launched", "led",
    "built", "architected", "migrated", "refactored", "improved", "extended",
    "collaborated", "researched", "prototyped", "delivered", "maintained",
}

# Technology buzzwords — overlap with keyword_analyzer intentional
_TECH_SIGNALS = {
    "api", "rest", "graphql", "microservice", "docker", "kubernetes", "aws",
    "azure", "gcp", "database", "sql", "nosql", "ml", "ai", "model",
    "frontend", "backend", "fullstack", "mobile", "web", "server",
    "framework", "library", "sdk",
}


def _project_text(proj: dict) -> str:
    parts = [
        proj.get("name", ""),
        proj.get("description", ""),
        proj.get("summary", ""),
        " ".join(proj.get("technologies", []) or []),
        " ".join(proj.get("bullets", []) or []),
    ]
    return " ".join(str(p) for p in parts if p).lower()


def analyze(resume: dict, max_score: int = 15) -> dict:
    projects: list[dict] = resume.get("projects", []) or []
    resume_text: str = (resume.get("resume_text", "") or "").lower()

    # Fallback: if structured projects field is empty but resume text has projects
    # (extractor may put them in raw_projects instead)
    raw_projects: list[dict] = resume.get("raw_projects", []) or projects

    entry_count = len(raw_projects)
    score = 0
    strengths: list[str] = []
    weaknesses: list[str] = []
    recommendations: list[str] = []

    # ── 1. Project count ───────────────────────────────────────────────────────
    if entry_count == 0:
        weaknesses.append("No projects detected on the resume")
        recommendations.append("Add 2–4 personal, academic, or open-source projects")
        recommendations.append("Include project description, technologies used, and your role")
    elif entry_count == 1:
        score += round(max_score * 0.30)
        weaknesses.append("Only one project listed — ATS rewards multiple projects")
        recommendations.append("Add at least 2–3 projects to show breadth of experience")
    elif entry_count == 2:
        score += round(max_score * 0.55)
        strengths.append("Multiple projects listed")
    elif entry_count >= 3:
        score += round(max_score * 0.70)
        strengths.append(f"Strong project portfolio: {entry_count} projects listed")

    # ── 2. Description richness ────────────────────────────────────────────────
    all_text = " ".join(_project_text(p) for p in raw_projects) + " " + resume_text
    words = all_text.split()
    if len(words) > 100:
        score += round(max_score * 0.15)
        strengths.append("Project descriptions are detailed")
    elif len(words) > 40:
        score += round(max_score * 0.08)
        recommendations.append("Expand project descriptions — include tech stack, challenges, and outcomes")
    else:
        weaknesses.append("Project descriptions are sparse")
        recommendations.append("Add 2–4 bullet points per project describing what you built and why")

    # ── 3. Action verbs in projects ────────────────────────────────────────────
    found_verbs = [v for v in _ACTION_VERBS if re.search(r"\b" + v + r"\b", all_text)]
    if len(found_verbs) >= 3:
        score += round(max_score * 0.10)
        strengths.append(f"Strong action verbs in projects: {', '.join(found_verbs[:5])}")
    elif found_verbs:
        recommendations.append("Use more action verbs to start project bullets (built, deployed, optimized)")
    else:
        weaknesses.append("No action verbs detected in project descriptions")
        recommendations.append("Begin project bullets with strong verbs: Developed, Built, Deployed, Automated")

    # ── 4. Technology mentions ────────────────────────────────────────────────
    tech_hits = [t for t in _TECH_SIGNALS if t in all_text]
    if len(tech_hits) >= 3:
        score += round(max_score * 0.05)
        strengths.append(f"Projects reference multiple technologies ({len(tech_hits)} tech signals)")
    elif entry_count > 0:
        recommendations.append("List the specific technologies used in each project (e.g., React, PostgreSQL, Docker)")

    score = max(0, min(score, max_score))

    return {
        "score":           score,
        "max_score":       max_score,
        "strengths":       strengths,
        "weaknesses":      weaknesses,
        "recommendations": recommendations,
        "entry_count":     entry_count,
        "action_verbs":    found_verbs[:10],
    }
