"""
services/parser_service.py
──────────────────────────────────────────────────────────────────────────────
Responsible for extracting raw text from uploaded resume files.

Supported formats:
    • PDF  — uses PyMuPDF (fitz)
    • DOCX — uses python-docx

Public API:
    extract_text(file_path: str, ext: str) -> dict
        Returns:
            {
                "text":       str,   # full extracted text
                "page_count": int,   # page count (0 for DOCX)
                "parser":     str,   # name of parser used
                "error":      str,   # "" on success, message on failure
            }

Error handling:
    • Corrupted / invalid files: caught, returns error key (does not raise)
    • MemoryError on very large files: caught and returned as error
    • Empty files: detected, returns warning in error key
──────────────────────────────────────────────────────────────────────────────
"""

from __future__ import annotations

import logging
import os

logger = logging.getLogger(__name__)


# ─── PDF Parser ───────────────────────────────────────────────────────────────

def _extract_pdf(file_path: str) -> dict:
    """Extract text from a PDF file using PyMuPDF (fitz)."""
    try:
        import fitz  # PyMuPDF
    except ImportError:
        logger.error("[PARSER] PyMuPDF is not installed. Run: pip install PyMuPDF")
        return {"text": "", "page_count": 0, "parser": "PyMuPDF",
                "error": "PyMuPDF not installed"}

    try:
        doc = fitz.open(file_path)
        pages: list[str] = []

        for page in doc:
            try:
                page_text = page.get_text("text") or ""
                pages.append(page_text.strip())
            except Exception as page_exc:  # noqa: BLE001
                logger.warning("[PARSER] Skipping PDF page due to error: %s", page_exc)

        doc.close()

        full_text = "\n".join(p for p in pages if p).strip()
        page_count = len(pages)

        if not full_text:
            logger.warning("[PARSER] PDF extracted empty text: %s", file_path)
            return {
                "text": "",
                "page_count": page_count,
                "parser": "PyMuPDF",
                "error": "PDF appears empty or is image-based (no selectable text)",
            }

        return {"text": full_text, "page_count": page_count, "parser": "PyMuPDF", "error": ""}

    except MemoryError:
        logger.error("[PARSER] MemoryError: PDF too large to process: %s", file_path)
        return {"text": "", "page_count": 0, "parser": "PyMuPDF",
                "error": "PDF too large to process in memory"}

    except Exception as exc:  # noqa: BLE001
        logger.error("[PARSER] PDF parse error for %s: %s", file_path, exc)
        return {"text": "", "page_count": 0, "parser": "PyMuPDF",
                "error": f"Corrupted or invalid PDF: {exc}"}


# ─── DOCX Parser ──────────────────────────────────────────────────────────────

def _extract_docx(file_path: str) -> dict:
    """Extract text from a DOCX file using python-docx."""
    try:
        from docx import Document
    except ImportError:
        logger.error("[PARSER] python-docx not installed. Run: pip install python-docx")
        return {"text": "", "page_count": 0, "parser": "python-docx",
                "error": "python-docx not installed"}

    try:
        doc = Document(file_path)
        paragraphs: list[str] = []

        # Main body paragraphs
        for para in doc.paragraphs:
            stripped = para.text.strip()
            if stripped:
                paragraphs.append(stripped)

        # Tables (many resumes use table layouts)
        seen: set[str] = set(paragraphs)
        for table in doc.tables:
            for row in table.rows:
                for cell in row.cells:
                    stripped = cell.text.strip()
                    if stripped and stripped not in seen:
                        paragraphs.append(stripped)
                        seen.add(stripped)

        full_text = "\n".join(paragraphs).strip()

        if not full_text:
            logger.warning("[PARSER] DOCX extracted empty text: %s", file_path)
            return {"text": "", "page_count": 0, "parser": "python-docx",
                    "error": "DOCX appears to be empty"}

        return {"text": full_text, "page_count": 0, "parser": "python-docx", "error": ""}

    except MemoryError:
        logger.error("[PARSER] MemoryError: DOCX too large to process: %s", file_path)
        return {"text": "", "page_count": 0, "parser": "python-docx",
                "error": "DOCX too large to process in memory"}

    except Exception as exc:  # noqa: BLE001
        logger.error("[PARSER] DOCX parse error for %s: %s", file_path, exc)
        return {"text": "", "page_count": 0, "parser": "python-docx",
                "error": f"Corrupted or invalid DOCX: {exc}"}


# ─── Public Interface ─────────────────────────────────────────────────────────

def extract_text(file_path: str, ext: str) -> dict:
    """
    Dispatch to the correct parser based on file extension.

    Args:
        file_path: Absolute path to the resume file.
        ext:       File extension without dot, lowercase ('pdf' or 'docx').

    Returns:
        dict with keys: text, page_count, parser, error.
        Never raises — always returns a valid dict.
    """
    if not file_path or not os.path.isfile(file_path):
        logger.error("[PARSER] File not found: %s", file_path)
        return {"text": "", "page_count": 0, "parser": "none",
                "error": f"File not found: {file_path}"}

    ext = ext.lower().strip(".")

    if ext == "pdf":
        return _extract_pdf(file_path)
    elif ext == "docx":
        return _extract_docx(file_path)
    else:
        return {"text": "", "page_count": 0, "parser": "none",
                "error": f"Unsupported file type: .{ext}"}
