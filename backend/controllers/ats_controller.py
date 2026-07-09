"""
controllers/ats_controller.py
──────────────────────────────────────────────────────────────────────────────
Handles ATS report generation, retrieval, and recalculation.

Functions:
    generate_ats(resume_id) — run engine, persist, return report
    get_ats(resume_id)      — return cached report or 404
    recalculate_ats(resume_id) — force fresh run
──────────────────────────────────────────────────────────────────────────────
"""
from __future__ import annotations

import logging
from bson import ObjectId
from database import resumes_col
from services.ats.ats_engine import run as run_engine

logger = logging.getLogger(__name__)


# ─── Public API ───────────────────────────────────────────────────────────────

def generate_ats(resume_id: str) -> tuple[dict, int]:
    """
    Generate ATS report for a given resume_id.
    Persists the report to MongoDB and returns it.

    Returns (response_dict, http_status_code).
    """
    resume, err = _fetch_resume(resume_id)
    if err:
        return err

    # Run the ATS engine
    try:
        ats_report = run_engine(resume)
    except Exception as exc:
        logger.exception("[ATS_CTRL] Engine error for %s: %s", resume_id, exc)
        return {"error": "ATS engine failed", "detail": str(exc)}, 500

    # Persist report to MongoDB
    try:
        resumes_col.update_one(
            {"resume_id": resume_id},
            {"$set": {"ats_report": ats_report}},
        )
        logger.info("[ATS_CTRL] Report saved for resume_id=%s", resume_id)
    except Exception as exc:
        logger.error("[ATS_CTRL] MongoDB write error: %s", exc)
        # Return the report even if persistence failed
        return {"ats_report": ats_report, "warning": "Report generated but not persisted"}, 200

    return {"ats_report": ats_report}, 200


def get_ats(resume_id: str) -> tuple[dict, int]:
    """
    Retrieve a previously-generated ATS report from MongoDB.
    Returns 404 if no report has been generated yet.
    """
    resume, err = _fetch_resume(resume_id)
    if err:
        return err

    ats_report = resume.get("ats_report")
    if not ats_report:
        return {
            "error": "No ATS report found for this resume — run POST /api/ats/<id> to generate one",
            "resume_id": resume_id,
        }, 404

    return {"ats_report": ats_report}, 200


def recalculate_ats(resume_id: str) -> tuple[dict, int]:
    """
    Force a fresh ATS report calculation (ignores cached report).
    """
    logger.info("[ATS_CTRL] Recalculating ATS for resume_id=%s", resume_id)
    return generate_ats(resume_id)


# ─── Helpers ──────────────────────────────────────────────────────────────────

def _fetch_resume(resume_id: str) -> tuple[dict | None, tuple[dict, int] | None]:
    """
    Fetch resume document by resume_id (string UUID, not ObjectId).
    Returns (resume_doc, None) on success or (None, error_tuple) on failure.
    """
    if not resume_id or not isinstance(resume_id, str):
        return None, ({"error": "Invalid resume_id"}, 400)

    try:
        resume = resumes_col.find_one({"resume_id": resume_id})
    except Exception as exc:
        logger.error("[ATS_CTRL] MongoDB query error: %s", exc)
        return None, ({"error": "Database error", "detail": str(exc)}, 500)

    if not resume:
        return None, ({"error": f"Resume '{resume_id}' not found"}, 404)

    # Check resume text is available (engine needs it)
    if not resume.get("resume_text", "").strip():
        logger.warning("[ATS_CTRL] Resume %s has no extracted text", resume_id)

    return resume, None
