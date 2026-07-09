"""
routes/ats.py — ATS route blueprint (Phase 3)
──────────────────────────────────────────────────────────────────────────────
Registered at: /api/ats

Endpoints:
    POST   /api/ats/<resume_id>              — generate ATS report
    GET    /api/ats/<resume_id>              — retrieve cached report
    POST   /api/ats/recalculate/<resume_id>  — force recalculation
──────────────────────────────────────────────────────────────────────────────
"""
from flask import Blueprint, jsonify
from controllers.ats_controller import generate_ats, get_ats, recalculate_ats

ats_bp = Blueprint("ats", __name__)


@ats_bp.post("/<resume_id>")
def route_generate_ats(resume_id: str):
    """Generate (or regenerate) ATS report for a resume."""
    result, status = generate_ats(resume_id)
    return jsonify(result), status


@ats_bp.get("/<resume_id>")
def route_get_ats(resume_id: str):
    """Retrieve cached ATS report for a resume."""
    result, status = get_ats(resume_id)
    return jsonify(result), status


@ats_bp.post("/recalculate/<resume_id>")
def route_recalculate_ats(resume_id: str):
    """Force fresh ATS recalculation (ignores cached report)."""
    result, status = recalculate_ats(resume_id)
    return jsonify(result), status
