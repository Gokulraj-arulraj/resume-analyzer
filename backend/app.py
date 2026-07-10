"""
app.py - Flask application entry point
──────────────────────────────────────────────────────────────────────────────
Registers all route blueprints and configures CORS, error handlers, and
the upload folder.

URL prefixes:
    /api/upload          — Phase 2 upload endpoint
    /api                 — Phase 2 resumes CRUD + file serving
    /api/ats             — Phase 3 ATS Scoring Engine
    /analyze             — future phase
    /questions           — future phase
    /roles               — future phase
    /candidate           — future phase
    /search              — future phase
    /download            — future phase
    /dashboard           — future phase
──────────────────────────────────────────────────────────────────────────────
"""
import os
import logging
from flask import Flask, jsonify
from flask_cors import CORS
from config import Config

# ─── Import Blueprints ────────────────────────────────────────────────────────
from routes.upload import upload_bp
from routes.resumes import resumes_bp
from routes.analyze import analyze_bp
from routes.ats import ats_bp
from routes.questions import questions_bp
from routes.roles import roles_bp
from routes.candidate import candidate_bp
from routes.search import search_bp
from routes.download import download_bp
from routes.dashboard import dashboard_bp
from routes.job_match import job_match_bp

logging.basicConfig(
    level=logging.INFO,
    format="[%(asctime)s] %(levelname)s %(name)s — %(message)s",
    datefmt="%H:%M:%S",
)
logger = logging.getLogger(__name__)


def create_app() -> Flask:
    """Application factory — creates and configures the Flask app."""
    app = Flask(__name__)
    app.config.from_object(Config)

    # ── CORS (allow Flutter Web on all origins during dev) ──────────────────
    CORS(app, resources={r"/*": {"origins": "*"}})

    # ── Ensure upload / generated directories exist ─────────────────────────
    os.makedirs(os.path.abspath(Config.UPLOAD_FOLDER), exist_ok=True)
    os.makedirs(os.path.abspath(Config.GENERATED_FOLDER), exist_ok=True)

    # ── Register Blueprints ─────────────────────────────────────────────────
    # Phase 2:
    app.register_blueprint(upload_bp,    url_prefix="/api/upload")
    app.register_blueprint(resumes_bp,   url_prefix="/api")

    # Phase 3: ATS Scoring Engine
    app.register_blueprint(ats_bp,       url_prefix="/api/ats")
    
    # Job Match Engine
    app.register_blueprint(job_match_bp, url_prefix="/api/job-match")

    # Future phases (stubs remain active for routing):
    app.register_blueprint(analyze_bp,   url_prefix="/analyze")
    app.register_blueprint(questions_bp, url_prefix="/questions")
    app.register_blueprint(roles_bp,     url_prefix="/api/roles")
    app.register_blueprint(candidate_bp, url_prefix="/candidate")
    app.register_blueprint(search_bp,    url_prefix="/search")
    app.register_blueprint(download_bp,  url_prefix="/download")
    app.register_blueprint(dashboard_bp, url_prefix="/dashboard")

    # ── Global error handlers ───────────────────────────────────────────────
    @app.errorhandler(404)
    def not_found(e):
        return jsonify({"error": "Endpoint not found", "status": 404}), 404

    @app.errorhandler(413)
    def file_too_large(e):
        return jsonify({"error": "File too large (max 10 MB)", "status": 413}), 413

    @app.errorhandler(500)
    def internal_error(e):
        return jsonify({"error": "Internal server error", "status": 500}), 500

    # ── Health check ────────────────────────────────────────────────────────
    @app.route("/health")
    def health():
        from database import ping_db
        db_ok = ping_db()
        return jsonify({
            "status": "ok",
            "message": "Resume Analyzer API is running",
            "phase": 2,
            "db_status": "connected" if db_ok else "disconnected",
        }), 200 if db_ok else 503


    logger.info("[APP] Flask app created. Phase 2 + Phase 3 (ATS) routes active.")
    return app


if __name__ == "__main__":
    app = create_app()
    logger.info("[APP] Starting Flask on port %d ...", Config.FLASK_PORT)
    app.run(
        host="0.0.0.0",
        port=Config.FLASK_PORT,
        debug=Config.DEBUG,
    )
