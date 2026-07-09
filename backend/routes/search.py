"""routes/search.py - Search and filter endpoints"""
from flask import Blueprint, jsonify

search_bp = Blueprint("search", __name__)


@search_bp.route("/", methods=["GET"])
def search_candidates():
    """GET /search?q=&role=&min_ats=&max_ats= - Search and filter candidates."""
    return jsonify({"status": "ok", "message": "search route — Phase 10"}), 200
