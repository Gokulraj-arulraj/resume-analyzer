"""
controllers/resume_controller.py
──────────────────────────────────────────────────────────────────────────────
Orchestrates the resume upload pipeline.

Pipeline per file:
    1. Validate (extension + size)
    2. Save to /uploads with UUID filename
    3. Extract text (parser_service)
    4. Extract candidate info (extractor_service)
    5. Build MongoDB document (schemas.resume_schema)
    6. Insert into resumes collection (database.resumes_col)
    7. Return result

CRUD helpers:
    • get_all_resumes()
    • get_resume_by_id(resume_id)
    • delete_resume(resume_id)

No Flask request context is used here — all inputs are plain Python objects.
──────────────────────────────────────────────────────────────────────────────
"""

from __future__ import annotations

import logging
import os
import uuid
from datetime import datetime, timezone
from typing import IO

from bson import ObjectId
from werkzeug.datastructures import FileStorage

from config import Config
from database import resumes_col
from models.schemas import resume_schema
from services.parser_service import extract_text
from services.extractor_service import extract_info

logger = logging.getLogger(__name__)

# ─── Allowed extensions & size limit ─────────────────────────────────────────
_ALLOWED_EXT = {"pdf", "docx"}
_MAX_SIZE_BYTES = 10 * 1024 * 1024  # 10 MB


# ─── Helpers ──────────────────────────────────────────────────────────────────

def _get_extension(filename: str) -> str:
    """Return lowercase file extension without dot, or '' if none."""
    if "." not in filename:
        return ""
    return filename.rsplit(".", 1)[1].lower()


def _validate_file(file: FileStorage) -> str | None:
    """
    Validate uploaded file.

    Returns:
        None if valid.
        Error message string if invalid.
    """
    if not file or not file.filename:
        return "No file provided"

    ext = _get_extension(file.filename)
    if ext not in _ALLOWED_EXT:
        return f"Unsupported file type '.{ext}'. Only PDF and DOCX are accepted."

    # Read all bytes to check size, then reset stream
    file.stream.seek(0, 2)  # seek to end
    size = file.stream.tell()
    file.stream.seek(0)     # reset

    if size > _MAX_SIZE_BYTES:
        size_mb = size / (1024 * 1024)
        return f"File too large ({size_mb:.1f} MB). Maximum allowed size is 10 MB."

    return None


def _save_file(file: FileStorage, ext: str) -> tuple[str, str, int]:
    """
    Save file to uploads directory with a UUID-based filename.

    Returns:
        (unique_filename, absolute_path, file_size_bytes)
    """
    unique_filename = f"{uuid.uuid4().hex}.{ext}"
    upload_dir = os.path.abspath(Config.UPLOAD_FOLDER)
    os.makedirs(upload_dir, exist_ok=True)
    save_path = os.path.join(upload_dir, unique_filename)

    file.stream.seek(0)
    file.save(save_path)

    file_size = os.path.getsize(save_path)
    logger.info("[CONTROLLER] Saved file: %s (%d bytes)", save_path, file_size)
    return unique_filename, save_path, file_size


def _serialise(doc: dict) -> dict:
    """Convert MongoDB ObjectId and datetime objects to JSON-safe types."""
    from datetime import datetime
    for key, val in list(doc.items()):
        if isinstance(val, ObjectId):
            doc[key] = str(val)
        elif isinstance(val, datetime):
            doc[key] = val.isoformat()
    return doc


# ─── Upload Pipeline ──────────────────────────────────────────────────────────

def upload_resume(file: FileStorage) -> dict:
    """
    Run the complete upload pipeline for a single file.

    Args:
        file: Werkzeug FileStorage object from the Flask request.

    Returns:
        dict with keys:
            • "success"  (bool)
            • "resume_id" (str)       — only on success
            • "candidate_name" (str)  — only on success
            • "filename" (str)        — only on success
            • "error"    (str)        — only on failure
    """
    original_name = file.filename or "unknown"

    # Step 1: Validate
    validation_error = _validate_file(file)
    if validation_error:
        return {"success": False, "error": validation_error, "filename": original_name}

    ext = _get_extension(original_name)

    # Step 2: Save file
    try:
        unique_filename, save_path, file_size = _save_file(file, ext)
    except Exception as exc:  # noqa: BLE001
        logger.error("[CONTROLLER] File save failed: %s", exc)
        return {"success": False, "error": f"File save failed: {exc}", "filename": original_name}

    # Step 3: Extract text
    parse_result = extract_text(save_path, ext)
    resume_text = parse_result.get("text", "")
    parse_error = parse_result.get("error", "")
    page_count  = parse_result.get("page_count", 0)
    parser_name = parse_result.get("parser", "")

    errors: list[str] = []
    if parse_error:
        errors.append(parse_error)
        logger.warning("[CONTROLLER] Parse warning for %s: %s", unique_filename, parse_error)

    # Step 4: Extract candidate information
    extracted = extract_info(resume_text) if resume_text else {}
    processing_time = extracted.get("processing_time_ms", 0)

    # Step 5: Build document
    resume_id = str(uuid.uuid4())
    now_iso = datetime.now(timezone.utc).isoformat()

    doc = resume_schema(
        resume_id=resume_id,
        candidate_name=extracted.get("candidate_name", ""),
        email=extracted.get("email", ""),
        phone=extracted.get("phone", ""),
        linkedin=extracted.get("linkedin", ""),
        github=extracted.get("github", ""),
        portfolio=extracted.get("portfolio", ""),
        education=extracted.get("education", []),
        experience=extracted.get("experience", []),
        projects=extracted.get("projects", []),
        certifications=extracted.get("certifications", []),
        technical_skills=extracted.get("technical_skills", {}),
        soft_skills=extracted.get("soft_skills", []),
        languages=extracted.get("languages", []),
        raw_skills=extracted.get("raw_skills", []),
        resume_text=resume_text,
        summary=extracted.get("summary", ""),
        resume_filename=unique_filename,
        resume_original_name=original_name,
        file_type=ext,
        file_size=file_size,
        page_count=page_count,
        parser=parser_name,
        uploaded_at=now_iso,
        processing_time_ms=processing_time,
        status="error" if (parse_error and not resume_text) else "parsed",
        errors=errors,
    )

    # Step 6: Insert into MongoDB
    try:
        result = resumes_col.insert_one(doc)
        inserted_id = str(result.inserted_id)
        logger.info("[CONTROLLER] Inserted resume %s (_id=%s)", resume_id, inserted_id)
        
        # Trigger automatic semantic matching against roles
        try:
            from controllers.role_controller import evaluate_and_save_role_matches_for_resume
            evaluate_and_save_role_matches_for_resume(resume_id)
        except Exception as r_exc:
            logger.error("[CONTROLLER] Automatic role match computation failed for resume_id=%s: %s", resume_id, r_exc)
            
    except Exception as exc:  # noqa: BLE001
        # Remove saved file if DB insert fails to keep state consistent
        try:
            os.remove(save_path)
        except OSError:
            pass
        logger.error("[CONTROLLER] MongoDB insert failed: %s", exc)
        return {"success": False, "error": f"Database error: {exc}", "filename": original_name}

    return {
        "success": True,
        "resume_id": resume_id,
        "mongo_id": inserted_id,
        "candidate_name": extracted.get("candidate_name", ""),
        "filename": original_name,
        "status": doc["status"],
    }


def upload_resumes(files: list[FileStorage]) -> dict:
    """
    Process a batch of resume uploads.

    Returns:
        {
            "uploaded": [list of success results],
            "failed":   [list of failure results],
            "total":    int,
            "success_count": int,
            "fail_count": int,
        }
    """
    uploaded: list[dict] = []
    failed: list[dict] = []

    for file in files:
        result = upload_resume(file)
        if result.get("success"):
            uploaded.append(result)
        else:
            failed.append(result)

    return {
        "uploaded": uploaded,
        "failed": failed,
        "total": len(files),
        "success_count": len(uploaded),
        "fail_count": len(failed),
    }


# ─── CRUD ─────────────────────────────────────────────────────────────────────

def get_all_resumes() -> list[dict]:
    """
    Retrieve all resume documents from MongoDB, sorted newest first.
    Excludes `resume_text` from list responses (expensive field — load
    it only in get_resume_by_id for the detail view).
    """
    try:
        # Projection: include all fields except resume_text and _id
        projection = {"resume_text": 0}
        cursor = resumes_col.find({}, projection).sort("uploaded_at", -1)
        return [_serialise(doc) for doc in cursor]
    except Exception as exc:  # noqa: BLE001
        logger.error("[CONTROLLER] get_all_resumes failed: %s", exc)
        raise



def get_resume_by_id(resume_id: str) -> dict | None:
    """
    Retrieve a single resume by its resume_id (UUID string, not ObjectId).
    Returns None if not found.
    """
    try:
        doc = resumes_col.find_one({"resume_id": resume_id})
        if doc:
            return _serialise(doc)
        return None
    except Exception as exc:  # noqa: BLE001
        logger.error("[CONTROLLER] get_resume_by_id(%s) failed: %s", resume_id, exc)
        raise


def delete_resume(resume_id: str) -> dict:
    """
    Delete resume from MongoDB and remove the file from disk.

    Returns:
        {"success": True}  or  {"success": False, "error": str}
    """
    try:
        doc = resumes_col.find_one({"resume_id": resume_id})
        if not doc:
            return {"success": False, "error": "Resume not found"}

        # Remove file from disk
        resume_filename = doc.get("resume_filename", "")
        if resume_filename:
            upload_dir = os.path.abspath(Config.UPLOAD_FOLDER)
            file_path = os.path.join(upload_dir, resume_filename)
            if os.path.isfile(file_path):
                try:
                    os.remove(file_path)
                    logger.info("[CONTROLLER] Deleted file: %s", file_path)
                except OSError as exc:
                    logger.warning("[CONTROLLER] Could not delete file %s: %s", file_path, exc)

        # Remove from MongoDB
        resumes_col.delete_one({"resume_id": resume_id})
        logger.info("[CONTROLLER] Deleted resume %s", resume_id)
        return {"success": True}

    except Exception as exc:  # noqa: BLE001
        logger.error("[CONTROLLER] delete_resume(%s) failed: %s", resume_id, exc)
        return {"success": False, "error": str(exc)}


def get_resume_file_path(resume_id: str) -> str | None:
    """
    Return the absolute path to the stored resume file, or None if not found.
    """
    try:
        doc = resumes_col.find_one({"resume_id": resume_id}, {"resume_filename": 1})
        if not doc or not doc.get("resume_filename"):
            return None
        upload_dir = os.path.abspath(Config.UPLOAD_FOLDER)
        path = os.path.join(upload_dir, doc["resume_filename"])
        return path if os.path.isfile(path) else None
    except Exception as exc:  # noqa: BLE001
        logger.error("[CONTROLLER] get_resume_file_path(%s) failed: %s", resume_id, exc)
        return None
