"""controllers/role_controller.py - Dynamic Role Creation, Listing, Deletion, and Skill Matching"""

from __future__ import annotations

import logging
import uuid
from datetime import datetime, timezone
from database import db, resumes_col, role_matches_col, job_roles_col
from services.role_service import match_resume_to_role

logger = logging.getLogger(__name__)

ai_analyses_col = db["ai_analyses"]
ats_reports_col = db["ats_reports"]

def estimate_experience_level(resume_doc: dict) -> str:
    """Estimate candidate experience level based on AI analysis, ATS data, or parsed experiences."""
    # 1. Check AI cache
    try:
        ai_doc = ai_analyses_col.find_one({"resume_id": resume_doc.get("resume_id")})
        if ai_doc and ai_doc.get("experience_level"):
            return ai_doc.get("experience_level")
    except Exception as exc:
        logger.warning("[ROLE_CTRL] Failed to read AI analysis cache: %s", exc)

    # 2. Check ATS cache
    try:
        ats_doc = ats_reports_col.find_one({"resume_id": resume_doc.get("resume_id")})
        if ats_doc and ats_doc.get("structure_analysis", {}).get("years_of_experience") is not None:
            years = ats_doc["structure_analysis"]["years_of_experience"]
            if years >= 7:
                return "Senior"
            elif years >= 3:
                return "Mid-level"
            else:
                return "Junior"
    except Exception as exc:
        logger.warning("[ROLE_CTRL] Failed to read ATS analysis cache: %s", exc)

    # 3. Parsed experience list length fallback
    exp_len = len(resume_doc.get("experience", []))
    if exp_len >= 5:
        return "Senior"
    elif exp_len >= 2:
        return "Mid-level"
    return "Junior"

def evaluate_and_save_role_matches_for_resume(resume_id: str) -> None:
    """Run semantic matching for a single resume against all available job roles."""
    resume = resumes_col.find_one({"resume_id": resume_id})
    if not resume:
        logger.warning("[ROLE_CTRL] Cannot match: resume %s not found", resume_id)
        return

    roles = list(job_roles_col.find())
    logger.info("[ROLE_CTRL] Matching resume %s against %d roles", resume_id, len(roles))

    for role in roles:
        try:
            role_id = role["_id"]
            match_res = match_resume_to_role(resume, role)
            role_matches_col.update_one(
                {"resume_id": resume_id, "role_id": role_id},
                {
                    "$set": {
                        "resume_id": resume_id,
                        "role_id": role_id,
                        "semantic_match_score": match_res["semantic_match_score"],
                        "matched_skills": match_res["matched_skills"],
                        "missing_skills": match_res["missing_skills"],
                        "status": match_res["status"],
                        "created_at": datetime.now(timezone.utc).isoformat()
                    }
                },
                upsert=True
            )
        except Exception as exc:
            logger.exception("[ROLE_CTRL] Error matching resume %s to role %s: %s", resume_id, role.get("_id"), exc)

def evaluate_and_save_role_matches_for_role(role_id: str) -> None:
    """Run semantic matching for all existing resumes against a new job role."""
    role = job_roles_col.find_one({"_id": role_id})
    if not role:
        logger.warning("[ROLE_CTRL] Cannot match: role %s not found", role_id)
        return

    resumes = list(resumes_col.find())
    logger.info("[ROLE_CTRL] Matching %d resumes against new role %s", len(resumes), role_id)

    for resume in resumes:
        try:
            resume_id = resume.get("resume_id")
            if not resume_id:
                continue
            match_res = match_resume_to_role(resume, role)
            role_matches_col.update_one(
                {"resume_id": resume_id, "role_id": role_id},
                {
                    "$set": {
                        "resume_id": resume_id,
                        "role_id": role_id,
                        "semantic_match_score": match_res["semantic_match_score"],
                        "matched_skills": match_res["matched_skills"],
                        "missing_skills": match_res["missing_skills"],
                        "status": match_res["status"],
                        "created_at": datetime.now(timezone.utc).isoformat()
                    }
                },
                upsert=True
            )
        except Exception as exc:
            logger.exception("[ROLE_CTRL] Error matching resume to role %s: %s", role_id, exc)

def create_job_role(data: dict) -> tuple[dict, int]:
    """Create a new Job Role and trigger immediate matching with all resumes."""
    job_title = data.get("job_title", "").strip()
    if not job_title:
        return {"error": "Job Role title is required"}, 400

    # Prevent duplicate job roles (case-insensitive, ignoring extra spaces)
    standardized_title = " ".join(job_title.split()).lower()
    existing_roles = list(job_roles_col.find({}, {"job_title": 1}))
    for role in existing_roles:
        existing_title = " ".join(role.get("job_title", "").split()).lower()
        if existing_title == standardized_title:
            return {"success": False, "message": "Job role already exists."}, 409

    # Process and normalize skills inputs (lowercase before storing in MongoDB)
    req_skills = [s.strip().lower() for s in data.get("required_skills", []) if s and s.strip()]
    pref_skills = [s.strip().lower() for s in data.get("preferred_skills", []) if s and s.strip()]

    # At least one Required Skill must be provided
    if not req_skills:
        return {"error": "At least one Required Skill must be provided"}, 400

    role_id = str(uuid.uuid4())
    now = datetime.now(timezone.utc).isoformat()

    role_doc = {
        "_id": role_id,
        "job_title": job_title,
        "required_skills": req_skills,
        "preferred_skills": pref_skills,
        "created_at": now,
        "updated_at": now
    }

    try:
        job_roles_col.insert_one(role_doc)
        logger.info("[ROLE_CTRL] Created job role: %s (id=%s)", job_title, role_id)
        
        # Trigger background matches computation synchronously
        evaluate_and_save_role_matches_for_role(role_id)
        
        # Return object with role_id for API response
        role_res = role_doc.copy()
        role_res["role_id"] = role_id
        return {"success": True, "role": role_res}, 201
    except Exception as exc:
        logger.error("[ROLE_CTRL] Failed to create job role: %s", exc)
        return {"error": "Failed to create job role in database", "detail": str(exc)}, 500

def update_job_role(role_id: str, data: dict) -> tuple[dict, int]:
    """Update an existing Job Role and trigger immediate match recalculation."""
    job_title = data.get("job_title", "").strip()
    if not job_title:
        return {"error": "Job Role title is required"}, 400

    # Prevent duplicate job roles (case-insensitive, ignoring extra spaces)
    standardized_title = " ".join(job_title.split()).lower()
    existing_roles = list(job_roles_col.find({}, {"job_title": 1}))
    for role in existing_roles:
        if role["_id"] == role_id:
            continue
        existing_title = " ".join(role.get("job_title", "").split()).lower()
        if existing_title == standardized_title:
            return {"success": False, "message": "Job role already exists."}, 409

    # Process and normalize skills inputs (lowercase before storing in MongoDB)
    req_skills = [s.strip().lower() for s in data.get("required_skills", []) if s and s.strip()]
    pref_skills = [s.strip().lower() for s in data.get("preferred_skills", []) if s and s.strip()]

    # At least one Required Skill must be provided
    if not req_skills:
        return {"error": "At least one Required Skill must be provided"}, 400

    original = job_roles_col.find_one({"_id": role_id})
    if not original:
        return {"error": "Job Role not found"}, 404

    now = datetime.now(timezone.utc).isoformat()

    role_doc = {
        "_id": role_id,
        "job_title": job_title,
        "required_skills": req_skills,
        "preferred_skills": pref_skills,
        "created_at": original.get("created_at") or now,
        "updated_at": now
    }

    try:
        job_roles_col.replace_one({"_id": role_id}, role_doc)
        logger.info("[ROLE_CTRL] Updated job role: %s (id=%s)", job_title, role_id)
        
        # Trigger background matches computation synchronously
        evaluate_and_save_role_matches_for_role(role_id)
        
        # Return object for API response
        role_res = role_doc.copy()
        role_res["role_id"] = role_id
        return {"success": True, "role": role_res}, 200
    except Exception as exc:
        logger.error("[ROLE_CTRL] Failed to update job role %s: %s", role_id, exc)
        return {"error": "Failed to update job role in database", "detail": str(exc)}, 500

def get_all_job_roles() -> tuple[dict, int]:
    """Retrieve all roles with calculated candidate statistics and ranked matching lists."""
    try:
        roles = list(job_roles_col.find().sort("created_at", -1))
        resumes_map = {r["resume_id"]: r for r in resumes_col.find()}
        
        # Gather all AI analyses in one query for fast lookup
        ai_data = {}
        for ai in ai_analyses_col.find({}, {"resume_id": 1, "ats_score": 1, "overall_score": 1}):
            ai_data[ai["resume_id"]] = {
                "ats_score": ai.get("ats_score", 0),
                "overall_score": ai.get("overall_score", 0)
            }

        from services.role_service import get_skill_display_name

        results = []
        for role in roles:
            role_id = role["_id"]
            
            # Fetch all candidate match records
            matches = list(role_matches_col.find({"role_id": role_id}))
            
            candidates_list = []
            total_score = 0
            for m in matches:
                res_id = m["resume_id"]
                res = resumes_map.get(res_id)
                if not res:
                    continue # Skip if resume is deleted
                
                score = m["semantic_match_score"]
                total_score += score
                
                # Fetch AI analysis score if exists
                scores = ai_data.get(res_id, {"ats_score": 0, "overall_score": 0})
                
                # Extract top 3 matching skills (formatted nicely for UI display)
                top_matching_skills = [get_skill_display_name(s) for s in m.get("matched_skills", [])[:3]]
                matched_skills = [get_skill_display_name(s) for s in m.get("matched_skills", [])]
                missing_skills = [get_skill_display_name(s) for s in m.get("missing_skills", [])]

                candidates_list.append({
                    "resume_id": res_id,
                    "candidate_name": res.get("candidate_name") or res.get("resume_original_name"),
                    "match_percentage": score,
                    "status": m.get("status", "Needs Review"),
                    "ats_score": scores["ats_score"],
                    "ai_score": scores["overall_score"],
                    "matched_skills": matched_skills,
                    "missing_skills": missing_skills,
                    "experience_level": estimate_experience_level(res),
                    "top_matching_skills": top_matching_skills
                })

            # Sort by match_percentage descending
            candidates_list.sort(key=lambda c: c["match_percentage"], reverse=True)

            cand_count = len(candidates_list)
            avg_match = round(total_score / cand_count) if cand_count > 0 else 0
            top_match = candidates_list[0]["match_percentage"] if cand_count > 0 else 0

            # Format required and preferred skills for display casing
            req_skills_display = [get_skill_display_name(s) for s in role.get("required_skills", [])]
            pref_skills_display = [get_skill_display_name(s) for s in role.get("preferred_skills", [])]

            title_val = role.get("job_title", role.get("title", "Unknown Job Role"))

            role_info = {
                "role_id": role_id,
                "title": title_val,
                "job_title": title_val,
                "required_skills": req_skills_display,
                "preferred_skills": pref_skills_display,
                "created_at": role.get("created_at"),
                "updated_at": role.get("updated_at"),
                "candidate_count": cand_count,
                "avg_match_score": avg_match,
                "top_candidate_score": top_match,
                "candidates": candidates_list
            }
            results.append(role_info)

        return {"roles": results}, 200
    except Exception as exc:
        logger.error("[ROLE_CTRL] Failed to load job roles list: %s", exc)
        return {"error": "Failed to load job roles with statistics", "detail": str(exc)}, 500

def delete_job_role(role_id: str) -> tuple[dict, int]:
    """Delete Job Role and associated role_match entries. Does not delete resumes."""
    try:
        # 1. Delete role by _id
        role_res = job_roles_col.delete_one({"_id": role_id})
        if role_res.deleted_count == 0:
            return {"error": "Job Role not found"}, 404
            
        # 2. Delete role matches
        match_res = role_matches_col.delete_many({"role_id": role_id})
        logger.info("[ROLE_CTRL] Deleted role %s and %d match references", role_id, match_res.deleted_count)
        
        return {"success": True, "deleted_matches_count": match_res.deleted_count}, 200
    except Exception as exc:
        logger.error("[ROLE_CTRL] Failed to delete job role %s: %s", role_id, exc)
        return {"error": "Failed to delete job role", "detail": str(exc)}, 500
