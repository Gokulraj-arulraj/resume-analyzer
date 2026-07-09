"""routes/analyze.py - Resume analysis trigger endpoint"""
from flask import Blueprint, jsonify
from controllers.analyze_controller import get_or_generate_analysis

analyze_bp = Blueprint("analyze", __name__)


@analyze_bp.route("/<string:resume_id>", methods=["POST"])
def analyze_resume(resume_id: str):
    """POST /analyze/<id> - Get cached analysis or generate a new evaluation."""
    result, status = get_or_generate_analysis(resume_id, force=False)
    return jsonify(result), status


@analyze_bp.route("/recalculate/<string:resume_id>", methods=["POST"])
def recalculate_resume(resume_id: str):
    """POST /analyze/recalculate/<id> - Force recalculation of AI analysis."""
    result, status = get_or_generate_analysis(resume_id, force=True)
    return jsonify(result), status
