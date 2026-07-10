"""
routes/job_match.py
──────────────────────────────────────────────────────────────────────────────
Route definitions for Job Description Matching operations.
──────────────────────────────────────────────────────────────────────────────
"""
from __future__ import annotations

from flask import Blueprint, jsonify, request
from controllers.job_match_controller import evaluate_job_match

job_match_bp = Blueprint("job_match", __name__)


@job_match_bp.route("/<string:resume_id>", methods=["POST"])
def match_resume(resume_id: str):
    """
    POST /api/job-match/<resume_id>
    Evaluates compatibility of a single resume against a job description.
    """
    data = request.get_json() or {}
    job_description = data.get("job_description", "")
    if not job_description or not job_description.strip():
        return jsonify({"error": "Job description cannot be empty"}), 400

    result, status = evaluate_job_match(resume_id, job_description)
    return jsonify(result), status
