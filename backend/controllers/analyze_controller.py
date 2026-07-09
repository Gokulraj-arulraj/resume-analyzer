"""
controllers/analyze_controller.py
──────────────────────────────────────────────────────────────────────────────
Handles AI Resume Analysis report generation, caching, and recovery.
──────────────────────────────────────────────────────────────────────────────
"""
from __future__ import annotations

import logging
from datetime import datetime, timezone
from database import db, resumes_col
from services.gemini_service import analyze_resume_details

logger = logging.getLogger(__name__)

# Use a separate collection to safeguard existing database schemas
ai_analyses_col = db["ai_analyses"]


def get_or_generate_analysis(resume_id: str, force: bool = False) -> tuple[dict, int]:
    """
    Retrieve cached AI Resume Analysis or call Gemini API if not present.
    If force is True, bypass cache and perform a new evaluation.
    """
    resume, err = _fetch_resume(resume_id)
    if err:
        return err

    # Check cache if not forced
    if not force:
        try:
            cached = ai_analyses_col.find_one({"resume_id": resume_id})
            if cached:
                cached.pop("_id", None)
                logger.info("[ANALYZE_CTRL] Returned cached AI analysis for resume_id=%s", resume_id)
                return {"ai_analysis": cached}, 200
        except Exception as exc:
            logger.error("[ANALYZE_CTRL] MongoDB cache read error: %s", exc)

    # Call Gemini API
    try:
        analysis_result = analyze_resume_details(resume)
    except Exception as exc:
        logger.exception("[ANALYZE_CTRL] Gemini service failed for resume_id=%s", resume_id)
        return {"error": "AI analysis generation failed", "detail": str(exc)}, 500

    # Build DB target schema
    analysis_doc = {
        "resume_id": resume_id,
        "overall_score": analysis_result["overall_score"],
        "ats_score": analysis_result["ats_score"],
        "strengths": analysis_result["strengths"],
        "weaknesses": analysis_result["weaknesses"],
        "missing_skills": analysis_result["missing_skills"],
        "recommended_roles": analysis_result["recommended_roles"],
        "experience_level": analysis_result["experience_level"],
        "technical_level": analysis_result["technical_level"],
        "communication_level": analysis_result["communication_level"],
        "summary": analysis_result["summary"],
        "created_at": datetime.now(timezone.utc).isoformat()
    }

    # Save to MongoDB
    try:
        ai_analyses_col.update_one(
            {"resume_id": resume_id},
            {"$set": analysis_doc},
            upsert=True
        )
        logger.info("[ANALYZE_CTRL] Saved new analysis to db for resume_id=%s", resume_id)
    except Exception as exc:
        logger.error("[ANALYZE_CTRL] MongoDB cache save error: %s", exc)
        return {"ai_analysis": analysis_doc, "warning": "Cache write failed"}, 200

    return {"ai_analysis": analysis_doc}, 200


def _fetch_resume(resume_id: str) -> tuple[dict | None, tuple[dict, int] | None]:
    """Fetch resume document from DB by string UUID."""
    if not resume_id or not isinstance(resume_id, str):
        return None, ({"error": "Invalid resume_id"}, 400)

    try:
        resume = resumes_col.find_one({"resume_id": resume_id})
    except Exception as exc:
        logger.error("[ANALYZE_CTRL] MongoDB query error: %s", exc)
        return None, ({"error": "Database error", "detail": str(exc)}, 500)

    if not resume:
        return None, ({"error": f"Resume '{resume_id}' not found"}, 404)

    return resume, None
