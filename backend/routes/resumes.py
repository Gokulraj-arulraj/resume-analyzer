"""
routes/resumes.py
──────────────────────────────────────────────────────────────────────────────
Blueprint: resumes_bp  →  mounted at /api in app.py

Endpoints:
    GET    /api/resumes            — list all resumes
    GET    /api/resume/<id>        — single resume detail
    DELETE /api/resume/<id>        — delete resume + file
    GET    /api/resume/<id>/file   — stream original uploaded file
──────────────────────────────────────────────────────────────────────────────
"""

import logging
import os
from flask import Blueprint, jsonify, send_file, abort
from controllers.resume_controller import (
    get_all_resumes,
    get_resume_by_id,
    delete_resume,
    get_resume_file_path,
)

logger = logging.getLogger(__name__)

resumes_bp = Blueprint("resumes", __name__)


# ── GET /api/resumes ───────────────────────────────────────────────────────────

@resumes_bp.route("/resumes", methods=["GET"])
def list_resumes():
    """
    GET /api/resumes

    Returns all uploaded resumes sorted by upload date (newest first).

    Response 200:
    {
        "count": int,
        "resumes": [...]
    }
    """
    try:
        resumes = get_all_resumes()
        return jsonify({"count": len(resumes), "resumes": resumes}), 200
    except Exception as exc:  # noqa: BLE001
        logger.error("[RESUMES ROUTE] list_resumes error: %s", exc)
        return jsonify({"error": "Failed to retrieve resumes", "detail": str(exc)}), 500


# ── GET /api/resume/<id> ───────────────────────────────────────────────────────

@resumes_bp.route("/resume/<string:resume_id>", methods=["GET"])
def get_resume(resume_id: str):
    """
    GET /api/resume/<resume_id>

    Returns the complete resume document.

    Response 200:  Full resume document.
    Response 404:  Resume not found.
    """
    try:
        resume = get_resume_by_id(resume_id)
        if not resume:
            return jsonify({"error": f"Resume '{resume_id}' not found"}), 404
        return jsonify(resume), 200
    except Exception as exc:  # noqa: BLE001
        logger.error("[RESUMES ROUTE] get_resume(%s) error: %s", resume_id, exc)
        return jsonify({"error": "Failed to retrieve resume", "detail": str(exc)}), 500


# ── DELETE /api/resume/<id> ────────────────────────────────────────────────────

@resumes_bp.route("/resume/<string:resume_id>", methods=["DELETE"])
def remove_resume(resume_id: str):
    """
    DELETE /api/resume/<resume_id>

    Removes the MongoDB document and the stored file from disk.

    Response 200:  { "message": "Resume deleted successfully" }
    Response 404:  Resume not found.
    Response 500:  Deletion failed.
    """
    try:
        result = delete_resume(resume_id)
        if not result.get("success"):
            error = result.get("error", "Unknown error")
            status = 404 if "not found" in error.lower() else 500
            return jsonify({"error": error}), status
        return jsonify({"message": "Resume deleted successfully", "resume_id": resume_id}), 200
    except Exception as exc:  # noqa: BLE001
        logger.error("[RESUMES ROUTE] delete_resume(%s) error: %s", resume_id, exc)
        return jsonify({"error": "Failed to delete resume", "detail": str(exc)}), 500


# ── GET /api/resume/<id>/file ──────────────────────────────────────────────────

@resumes_bp.route("/resume/<string:resume_id>/file", methods=["GET"])
def serve_resume_file(resume_id: str):
    """
    GET /api/resume/<resume_id>/file[?download=1]

    Streams the original uploaded resume file (PDF or DOCX).
    Add ?download=1 to trigger a browser download instead of inline view.

    Response 200:  File bytes with appropriate MIME type.
    Response 404:  Resume or file not found.
    """
    from flask import request as flask_request

    file_path = get_resume_file_path(resume_id)
    if not file_path:
        return jsonify({"error": f"File for resume '{resume_id}' not found"}), 404

    ext = os.path.splitext(file_path)[1].lower()
    mime_map = {
        ".pdf":  "application/pdf",
        ".docx": "application/vnd.openxmlformats-officedocument.wordprocessingml.document",
    }
    mime_type = mime_map.get(ext, "application/octet-stream")

    # ?download=1 → set as_attachment so browser downloads instead of viewing inline
    as_attachment = flask_request.args.get("download") == "1"
    original_name = os.path.basename(file_path)

    return send_file(
        file_path,
        mimetype=mime_type,
        as_attachment=as_attachment,
        download_name=original_name,
    )
