"""routes/roles.py - Blueprint for job roles CRUD endpoints"""

from __future__ import annotations

import logging
from flask import Blueprint, jsonify, request
from controllers.role_controller import create_job_role, get_all_job_roles, delete_job_role, update_job_role
from services.role_service import get_suggested_skills

logger = logging.getLogger(__name__)

roles_bp = Blueprint("roles", __name__)

@roles_bp.route("/", methods=["GET"])
def list_roles():
    """GET /api/roles/ - Retrieve all job roles with candidates rank matching stats."""
    res, status = get_all_job_roles()
    return jsonify(res), status

@roles_bp.route("/", methods=["POST"])
def add_role():
    """POST /api/roles/ - Create new job role and match all candidates."""
    data = request.get_json() or {}
    logger.info("[ROLES_ROUTE] Creating new role: %s", data.get("job_title"))
    res, status = create_job_role(data)
    return jsonify(res), status

@roles_bp.route("/suggest-skills", methods=["GET"])
def suggest_skills():
    """GET /api/roles/suggest-skills?query=... - Get skill completions."""
    query = request.args.get("query", "").strip()
    suggestions = get_suggested_skills(query)
    return jsonify({"suggestions": suggestions}), 200

@roles_bp.route("/<string:role_id>", methods=["PUT"])
def edit_role(role_id: str):
    """PUT /api/roles/<role_id> - Update job role and recompute matches."""
    data = request.get_json() or {}
    logger.info("[ROLES_ROUTE] Updating role %s: %s", role_id, data.get("job_title"))
    res, status = update_job_role(role_id, data)
    return jsonify(res), status

@roles_bp.route("/<string:role_id>", methods=["DELETE"])
def remove_role(role_id: str):
    """DELETE /api/roles/<role_id> - Delete job role and matches."""
    logger.info("[ROLES_ROUTE] Deleting role: %s", role_id)
    res, status = delete_job_role(role_id)
    return jsonify(res), status
