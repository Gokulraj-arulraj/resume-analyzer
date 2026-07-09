"""routes/roles.py - Role matching and listing endpoints"""
from flask import Blueprint, jsonify

roles_bp = Blueprint("roles", __name__)


@roles_bp.route("/", methods=["GET"])
def list_roles():
    """GET /roles - List all available job roles."""
    return jsonify({"status": "ok", "message": "roles route — Phase 5"}), 200


@roles_bp.route("/<string:role_name>", methods=["GET"])
def get_role_candidates(role_name):
    """GET /roles/<role_name> - Get all candidates assigned to a role, sorted by skill match."""
    return jsonify({"status": "ok", "role": role_name}), 200


@roles_bp.route("/match/<string:resume_id>", methods=["POST"])
def match_role(resume_id):
    """POST /roles/match/<id> - Run role matching for a resume."""
    return jsonify({"status": "ok", "resume_id": resume_id}), 200
