"""routes/questions.py - Interview question generation endpoints"""
from flask import Blueprint, jsonify

questions_bp = Blueprint("questions", __name__)


@questions_bp.route("/<string:resume_id>", methods=["GET"])
def get_questions(resume_id):
    """GET /questions/<id> - Retrieve generated interview questions."""
    return jsonify({"status": "ok", "message": "questions route — Phase 4", "resume_id": resume_id}), 200


@questions_bp.route("/generate/<string:resume_id>", methods=["POST"])
def generate_questions(resume_id):
    """POST /questions/generate/<id> - Generate interview questions via Gemini."""
    return jsonify({"status": "ok", "resume_id": resume_id}), 200
