"""
controllers/job_match_controller.py
──────────────────────────────────────────────────────────────────────────────
Handles Job Description Matching evaluations, SHA-256 caching, and ranking.
──────────────────────────────────────────────────────────────────────────────
"""
from __future__ import annotations

import logging
import hashlib
from datetime import datetime, timezone
from database import resumes_col, job_matches_col
from services.gemini_service import match_job_description

logger = logging.getLogger(__name__)


def evaluate_job_match(resume_id: str, job_description: str) -> tuple[dict, int]:
    """
    Evaluates a candidate's compatibility with a Job Description.
    Uses SHA-256 hash of the job description for caching in job_matches.
    """
    if not job_description or not job_description.strip():
        return {"error": "Job description cannot be empty"}, 400

    # Fetch resume
    resume, err = _fetch_resume(resume_id)
    if err:
        return err

    # Calculate hash of job description
    jd_clean = job_description.strip()
    jd_hash = hashlib.sha256(jd_clean.encode("utf-8")).hexdigest()

    # Check cache
    try:
        cached = job_matches_col.find_one({
            "resume_id": resume_id,
            "job_description_hash": jd_hash
        })
        if cached:
            cached.pop("_id", None)
            logger.info("[JOB_MATCH_CTRL] Returning cached match result for resume_id=%s", resume_id)
            return cached, 200
    except Exception as exc:
        logger.error("[JOB_MATCH_CTRL] MongoDB cache read error: %s", exc)

    # Perform evaluation via Gemini
    try:
        match_result = match_job_description(resume, jd_clean)
    except Exception as exc:
        logger.exception("[JOB_MATCH_CTRL] Gemini job matching failed for resume_id=%s", resume_id)
        return {"error": "Job matching evaluation failed", "detail": str(exc)}, 500

    # Assemble document
    match_doc = {
        "resume_id": resume_id,
        "job_description_hash": jd_hash,
        "job_description": jd_clean,
        "job_title": match_result["job_title"],
        "required_skills": match_result["required_skills"],
        "preferred_skills": match_result["preferred_skills"],
        "matched_skills": match_result["matched_skills"],
        "missing_skills": match_result["missing_skills"],
        "match_percentage": match_result["match_percentage"],
        "recommendation": match_result["recommendation"],
        "analysis_summary": match_result["analysis_summary"],
        "general_at": datetime.now(timezone.utc).isoformat(), # matches schema or generated_at
        "generated_at": datetime.now(timezone.utc).isoformat(),
        "suggested_topics": match_result["suggested_topics"],
        "interview_questions": match_result["interview_questions"]
    }

    # Save cache
    try:
        job_matches_col.update_one(
            {"resume_id": resume_id, "job_description_hash": jd_hash},
            {"$set": match_doc},
            upsert=True
        )
        logger.info("[JOB_MATCH_CTRL] Cached new match result for resume_id=%s", resume_id)
    except Exception as exc:
        logger.error("[JOB_MATCH_CTRL] MongoDB cache write failed: %s", exc)

    # Pop _id if it exists
    match_doc.pop("_id", None)
    return match_doc, 200


def _fetch_resume(resume_id: str) -> tuple[dict | None, tuple[dict, int] | None]:
    """Fetch resume document from DB."""
    if not resume_id or not isinstance(resume_id, str):
        return None, ({"error": "Invalid resume_id"}, 400)

    try:
        resume = resumes_col.find_one({"resume_id": resume_id})
    except Exception as exc:
        logger.error("[JOB_MATCH_CTRL] MongoDB query error: %s", exc)
        return None, ({"error": "Database error", "detail": str(exc)}, 500)

    if not resume:
        return None, ({"error": f"Resume '{resume_id}' not found"}, 404)

    return resume, None
