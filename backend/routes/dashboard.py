"""routes/dashboard.py - Dashboard statistics endpoint"""
from flask import Blueprint, jsonify

dashboard_bp = Blueprint("dashboard", __name__)


@dashboard_bp.route("/", methods=["GET"])
def get_dashboard_stats():
    """GET /dashboard - Return aggregated statistics for the HR dashboard."""
    return jsonify({
        "status": "ok",
        "message": "dashboard route — Phase 6",
        "data": {
            "total_resumes": 0,
            "avg_ats_score": 0,
            "top_skill": "N/A",
            "processed_today": 0,
            "most_applied_role": "N/A",
            "role_counts": {},
            "ats_distribution": [],
            "top_skills": [],
            "recent_uploads": [],
        }
    }), 200
