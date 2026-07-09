"""routes/candidate.py - Candidate CRUD endpoints"""
from flask import Blueprint, jsonify

candidate_bp = Blueprint("candidate", __name__)


@candidate_bp.route("/", methods=["GET"])
def list_candidates():
    """GET /candidate - List all candidates."""
    return jsonify({"status": "ok", "message": "candidate route — Phase 2"}), 200


@candidate_bp.route("/<string:resume_id>", methods=["GET"])
def get_candidate(resume_id):
    """GET /candidate/<id> - Retrieve full candidate profile."""
    return jsonify({"status": "ok", "resume_id": resume_id}), 200


@candidate_bp.route("/<string:resume_id>", methods=["DELETE"])
def delete_candidate(resume_id):
    """DELETE /candidate/<id> - Remove a candidate from the system."""
    return jsonify({"status": "ok", "deleted": resume_id}), 200
