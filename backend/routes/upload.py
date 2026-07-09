"""
routes/upload.py
──────────────────────────────────────────────────────────────────────────────
Blueprint: upload_bp  →  mounted at /api/upload in app.py

POST /api/upload/
    Accepts multipart/form-data with key 'files[]' OR 'files'.
    Delegates all processing to resume_controller.upload_resumes().
    Returns 201 on (at least partial) success, 400/500 on failure.
──────────────────────────────────────────────────────────────────────────────
"""

import logging
from flask import Blueprint, request, jsonify
from controllers.resume_controller import upload_resumes

logger = logging.getLogger(__name__)

upload_bp = Blueprint("upload", __name__)


@upload_bp.route("/", methods=["POST"])
def upload_resume_files():
    """
    POST /api/upload/

    Accepts multiple files under either 'files[]' or 'files'.
    At least one valid file must be provided.

    Returns
    -------
    201  — at least one file uploaded successfully.
    400  — no files provided or all files failed validation.
    500  — internal server error.

    Response body:
    {
        "uploaded": [...],   # successfully processed
        "failed":   [...],   # failed (with error messages)
        "total":    int,
        "success_count": int,
        "fail_count": int
    }
    """
    # Accept both 'files[]' (Dio/Flutter) and 'files' (curl / other clients)
    files = request.files.getlist("files[]") or request.files.getlist("files")

    # Filter out any empty filename entries
    files = [f for f in files if f and f.filename]

    if not files:
        logger.warning("[UPLOAD ROUTE] No valid files received in request")
        return jsonify({
            "error": "No files provided. Send files using the key 'files[]' or 'files'."
        }), 400

    logger.info("[UPLOAD ROUTE] Received %d file(s)", len(files))

    try:
        result = upload_resumes(files)
    except Exception as exc:  # noqa: BLE001
        logger.error("[UPLOAD ROUTE] Unexpected error: %s", exc, exc_info=True)
        return jsonify({
            "error": "Internal server error during upload",
            "detail": str(exc)
        }), 500

    # If every file failed → 400; if at least one succeeded → 201
    if result["success_count"] == 0:
        return jsonify(result), 400

    return jsonify(result), 201
