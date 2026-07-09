"""routes/download.py - Report download endpoints"""
from flask import Blueprint, jsonify

download_bp = Blueprint("download", __name__)


@download_bp.route("/ats/<string:resume_id>/pdf", methods=["GET"])
def download_ats_pdf(resume_id):
    """GET /download/ats/<id>/pdf - Download ATS report as PDF."""
    return jsonify({"status": "ok", "message": "download ATS PDF — Phase 9", "resume_id": resume_id}), 200


@download_bp.route("/questions/<string:resume_id>/pdf", methods=["GET"])
def download_questions_pdf(resume_id):
    """GET /download/questions/<id>/pdf - Download interview questions as PDF."""
    return jsonify({"status": "ok", "message": "download questions PDF — Phase 9", "resume_id": resume_id}), 200


@download_bp.route("/questions/<string:resume_id>/docx", methods=["GET"])
def download_questions_docx(resume_id):
    """GET /download/questions/<id>/docx - Download interview questions as DOCX."""
    return jsonify({"status": "ok", "message": "download questions DOCX — Phase 9", "resume_id": resume_id}), 200
