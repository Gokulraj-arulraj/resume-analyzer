"""
database.py
──────────────────────────────────────────────────────────────────────────────
MongoDB connection manager.

• Loads MONGO_URI from .env via python-dotenv (never uses Config to avoid
  circular imports at startup).
• Retries 3 times with 3-second back-off before giving up.
• Never calls sys.exit() — raises RuntimeError so the process owner decides.
• Masks the password in log output.
• Exposes a module-level singleton: db + all collection handles.
──────────────────────────────────────────────────────────────────────────────
"""

from __future__ import annotations

import logging
import os
import re
import time

from dotenv import load_dotenv
from pymongo import MongoClient
from pymongo.errors import ConnectionFailure, ServerSelectionTimeoutError

# Load .env as early as possible (before anything reads os.getenv)
load_dotenv()

logger = logging.getLogger(__name__)

# ─── Helpers ──────────────────────────────────────────────────────────────────

def _mask_uri(uri: str) -> str:
    """Replace the password in a MongoDB URI with *** for safe logging."""
    return re.sub(r"(:)[^:@]+(@)", r"\1***\2", uri)


# ─── Connection ───────────────────────────────────────────────────────────────

_MAX_RETRIES = 3
_RETRY_DELAY_S = 3


def _connect() -> MongoClient:
    """
    Create a tested MongoClient.

    Retries up to _MAX_RETRIES times. Raises RuntimeError if all attempts fail.
    """
    uri = os.getenv("MONGO_URI")
    if not uri:
        raise RuntimeError(
            "[DB] MONGO_URI is not set. Add it to your .env file."
        )

    for attempt in range(1, _MAX_RETRIES + 1):
        try:
            client = MongoClient(
                uri,
                serverSelectionTimeoutMS=8000,  # 8 s — generous for Atlas cold-start
                connectTimeoutMS=10000,
                socketTimeoutMS=30000,
                maxPoolSize=50,
                retryWrites=True,
            )
            # Confirm connectivity with a ping
            client.admin.command("ping")
            logger.info(
                "[DB] Connected to MongoDB Atlas: %s (attempt %d/%d)",
                _mask_uri(uri),
                attempt,
                _MAX_RETRIES,
            )
            return client
        except (ConnectionFailure, ServerSelectionTimeoutError) as exc:
            logger.warning(
                "[DB] Connection attempt %d/%d failed: %s",
                attempt,
                _MAX_RETRIES,
                exc,
            )
            if attempt < _MAX_RETRIES:
                logger.info("[DB] Retrying in %d seconds …", _RETRY_DELAY_S)
                time.sleep(_RETRY_DELAY_S)

    raise RuntimeError(
        f"[DB] Could not connect to MongoDB after {_MAX_RETRIES} attempts. "
        "Check MONGO_URI, Atlas IP whitelist (0.0.0.0/0 for dev), and network."
    )


# ─── Singleton ────────────────────────────────────────────────────────────────

_client: MongoClient = _connect()

# get_database() uses the database name embedded in the URI (e.g. /resume_analyzer)
db = _client.get_database()

# ─── Collections ──────────────────────────────────────────────────────────────
resumes_col              = db["resumes"]
candidates_col           = db["candidates"]
role_matches_col         = db["role_matches"]
interview_questions_col  = db["interview_questions"]
ats_reports_col          = db["ats_reports"]
job_matches_col          = db["job_matches"]
job_roles_col            = db["job_roles"]

# ─── Ensure indexes exist ─────────────────────────────────────────────────────

def _ensure_indexes() -> None:
    """Create indexes required for Phase 2 and 3 queries if they do not exist."""
    try:
        resumes_col.create_index("resume_id", unique=True, background=True)
        resumes_col.create_index("uploaded_at",              background=True)
        resumes_col.create_index("status",                   background=True)
        
        # Compound index for fast matching cache lookup
        job_matches_col.create_index(
            [("resume_id", 1), ("job_description_hash", 1)],
            unique=True,
            background=True
        )
        
        # Job roles and role matches indexes
        try:
            job_roles_col.drop_index("role_id_1")
        except Exception:
            pass

        role_matches_col.create_index(
            [("resume_id", 1), ("role_id", 1)],
            unique=True,
            background=True
        )
        
        logger.info("[DB] Indexes verified on 'resumes', 'job_matches', and 'role_matches' collections.")
    except Exception as exc:  # noqa: BLE001
        logger.warning("[DB] Could not create indexes: %s", exc)


_ensure_indexes()


# ─── Public health-check helper ───────────────────────────────────────────────

def ping_db() -> bool:
    """Return True if MongoDB is reachable right now, False otherwise."""
    try:
        _client.admin.command("ping")
        return True
    except Exception:  # noqa: BLE001
        return False
