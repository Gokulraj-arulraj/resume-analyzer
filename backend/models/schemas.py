"""
models/schemas.py
──────────────────────────────────────────────────────────────────────────────
MongoDB document schemas for the resume analyzer application.
All schema functions return plain Python dicts ready for insertion.
──────────────────────────────────────────────────────────────────────────────
"""
from datetime import datetime, timezone


def _now_iso() -> str:
    """Return current UTC time as ISO-8601 string."""
    return datetime.now(timezone.utc).isoformat()


# ─── Phase 2: Resume Schema ────────────────────────────────────────────────────

def resume_schema(
    resume_id: str = "",
    candidate_name: str = "",
    email: str = "",
    phone: str = "",
    linkedin: str = "",
    github: str = "",
    portfolio: str = "",
    education: list = None,
    experience: list = None,
    projects: list = None,
    certifications: list = None,
    technical_skills: dict = None,
    soft_skills: list = None,
    languages: list = None,
    raw_skills: list = None,
    resume_text: str = "",
    summary: str = "",
    resume_filename: str = "",
    resume_original_name: str = "",
    file_type: str = "",
    file_size: int = 0,
    page_count: int = 0,
    parser: str = "",
    uploaded_at: str = "",
    processing_time_ms: int = 0,
    status: str = "parsed",
    errors: list = None,
) -> dict:
    """
    Returns a canonical Phase 2 resume document for MongoDB insertion.

    Notes:
        • resume_filename  — UUID-based filename stored on disk (no path).
        • resume_original_name — original filename as uploaded by the user.
        • status           — 'parsed' after extraction, 'error' on failure.
    """
    now = _now_iso()
    return {
        "resume_id": resume_id,
        "candidate_name": candidate_name,
        "email": email,
        "phone": phone,
        "linkedin": linkedin,
        "github": github,
        "portfolio": portfolio,
        "education": education or [],
        "experience": experience or [],
        "projects": projects or [],
        "certifications": certifications or [],
        "technical_skills": technical_skills or {
            "Programming": [], "Frontend": [], "Backend": [],
            "Database": [], "Cloud": [], "DevOps": [],
            "Testing": [], "Networking": [], "Operating Systems": [], "Tools": [],
        },
        "soft_skills": soft_skills or [],
        "languages": languages or [],
        "raw_skills": raw_skills or [],
        "resume_text": resume_text,
        "summary": summary,
        "resume_filename": resume_filename,
        "resume_original_name": resume_original_name,
        "file_type": file_type,
        "file_size": file_size,
        "page_count": page_count,
        "parser": parser,
        "uploaded_at": uploaded_at or now,
        "created_at": now,
        "updated_at": now,
        "last_processed": now,
        "processing_time_ms": processing_time_ms,
        "status": status,
        "errors": errors or [],
    }


# ─── ATS Report Schema (future Phase 3) ───────────────────────────────────────

def ats_report_schema(
    resume_id: str = "",
    overall_score: float = 0.0,
    section_scores: dict = None,
    suggestions: list = None,
) -> dict:
    """Returns a canonical ATS report document."""
    now = _now_iso()
    return {
        "resume_id": resume_id,
        "overall_score": overall_score,
        "section_scores": section_scores or {
            "formatting": 0, "length": 0, "keywords": 0,
            "skills": 0, "experience": 0, "projects": 0,
            "education": 0, "action_verbs": 0, "grammar": 0,
            "contact_info": 0,
        },
        "suggestions": suggestions or [],
        "created_at": now,
    }


# ─── Role Match Schema (future Phase 3) ───────────────────────────────────────

def role_match_schema(
    resume_id: str = "",
    role_scores: dict = None,
    assigned_role: str = "",
    skill_match_score: float = 0.0,
    matched_skills: list = None,
    missing_skills: list = None,
    extra_skills: list = None,
) -> dict:
    """Returns a canonical role match document."""
    now = _now_iso()
    return {
        "resume_id": resume_id,
        "role_scores": role_scores or {},
        "assigned_role": assigned_role,
        "skill_match_score": skill_match_score,
        "matched_skills": matched_skills or [],
        "missing_skills": missing_skills or [],
        "extra_skills": extra_skills or [],
        "created_at": now,
    }


# ─── Interview Questions Schema (future Phase 4) ──────────────────────────────

def interview_questions_schema(
    resume_id: str = "",
    technical: list = None,
    behavioral: list = None,
    project_based: list = None,
    hr: list = None,
) -> dict:
    """Returns a canonical interview questions document."""
    now = _now_iso()
    return {
        "resume_id": resume_id,
        "technical": technical or [],
        "behavioral": behavioral or [],
        "project_based": project_based or [],
        "hr": hr or [],
        "created_at": now,
    }
