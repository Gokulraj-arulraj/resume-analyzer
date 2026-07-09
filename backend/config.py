"""
config.py
──────────────────────────────────────────────────────────────────────────────
Central application configuration loaded from environment variables.

All sensitive values (MONGO_URI, API keys) must be set in .env.
No localhost fallbacks — missing required vars raise ValueError immediately
so mis-configurations are caught at startup, not silently swallowed.
──────────────────────────────────────────────────────────────────────────────
"""

import os
from dotenv import load_dotenv

load_dotenv()


def _required(key: str) -> str:
    """Return env var value or raise ValueError with a helpful message."""
    value = os.getenv(key)
    if not value:
        raise ValueError(
            f"[CONFIG] Required environment variable '{key}' is not set. "
            f"Add it to your backend/.env file."
        )
    return value


class Config:
    """Central configuration class for the Flask application."""

    # ── Flask ──────────────────────────────────────────────────────────────
    SECRET_KEY  = os.getenv("SECRET_KEY", "resume-analyzer-dev-secret")
    FLASK_ENV   = os.getenv("FLASK_ENV", "development")
    FLASK_PORT  = int(os.getenv("FLASK_PORT", 5000))
    DEBUG       = FLASK_ENV == "development"

    # ── MongoDB (Atlas) — required, no localhost fallback ──────────────────
    MONGO_URI   = _required("MONGO_URI")

    # ── Gemini AI (Phase 3 — optional for now) ────────────────────────────
    GEMINI_API_KEY = os.getenv("GEMINI_API_KEY", "")

    # ── File Upload ────────────────────────────────────────────────────────
    UPLOAD_FOLDER     = os.getenv("UPLOAD_FOLDER", "uploads")
    GENERATED_FOLDER  = os.getenv("GENERATED_FOLDER", "generated")
    ALLOWED_EXTENSIONS: set[str] = {"pdf", "docx"}
    MAX_CONTENT_LENGTH = int(os.getenv("MAX_CONTENT_LENGTH", 10 * 1024 * 1024))  # 10 MB

    # ── Convenience constants ──────────────────────────────────────────────
    MAX_FILE_SIZE_BYTES = MAX_CONTENT_LENGTH  # alias used in controller

    @staticmethod
    def allowed_file(filename: str) -> bool:
        """Return True if the filename has an allowed extension."""
        return (
            "." in filename
            and filename.rsplit(".", 1)[1].lower() in Config.ALLOWED_EXTENSIONS
        )


# ─── Phase 3: ATS Scoring Engine constants ────────────────────────────────────
# Stored here (not in a config/ sub-package) to avoid a naming conflict between
# this file (config.py) and a config/ directory.

# Weight map — keys match section_scores dict from score_calculator.py
# Total must equal 100.
ATS_WEIGHTS: dict[str, int] = {
    "contact":      5,
    "structure":    10,
    "formatting":   5,
    "skills":       20,
    "experience":   15,
    "projects":     15,
    "education":    10,
    "keywords":     10,
    "action_verbs": 5,
    "grammar":      5,
}

assert sum(ATS_WEIGHTS.values()) == 100, (
    f"ATS_WEIGHTS total is {sum(ATS_WEIGHTS.values())}, expected 100"
)

# Thresholds
ATS_SCORE_EXCELLENT = 85   # ≥ 85  → Excellent
ATS_SCORE_GOOD      = 70   # ≥ 70  → Good
ATS_SCORE_AVERAGE   = 50   # ≥ 50  → Average
# < 50 → Poor

# Engine version string
ATS_ENGINE_VERSION  = "3.0.0"
