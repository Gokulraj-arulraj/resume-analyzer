"""
utils/file_utils.py - File handling utilities for uploads and generation
"""
import os
import uuid
from werkzeug.utils import secure_filename
from config import Config


def save_uploaded_file(file) -> dict:
    """
    Save an uploaded file to the uploads directory.
    Returns a dict with the saved filename, path, and extension.
    """
    original_name = secure_filename(file.filename)
    ext = original_name.rsplit(".", 1)[1].lower()
    unique_name = f"{uuid.uuid4().hex}.{ext}"
    save_path = os.path.join(Config.UPLOAD_FOLDER, unique_name)
    file.save(save_path)
    return {
        "original_name": original_name,
        "saved_name": unique_name,
        "path": save_path,
        "extension": ext,
    }


def get_generated_path(filename: str) -> str:
    """Returns the absolute path for a generated file (PDF/DOCX)."""
    return os.path.join(Config.GENERATED_FOLDER, filename)


def delete_file(path: str) -> bool:
    """Safely delete a file, returns True if deleted, False if not found."""
    try:
        if os.path.exists(path):
            os.remove(path)
            return True
    except OSError:
        pass
    return False
