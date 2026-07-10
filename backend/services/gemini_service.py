"""services/gemini_service.py - Google Gemini API integration (Phase 4)"""
import os
import json
import logging
import google.generativeai as genai

logger = logging.getLogger(__name__)


def generate_interview_questions(resume_text: str, skills: list) -> dict:
    """Call Gemini to generate interview questions. Implemented in Phase 4."""
    raise NotImplementedError("Gemini service — implemented in Phase 4")


def generate_summary(resume_text: str) -> str:
    """Call Gemini to generate a resume summary. Implemented in Phase 4."""
    raise NotImplementedError("Gemini service — implemented in Phase 4")


def analyze_resume_details(resume_data: dict) -> dict:
    """
    Send the parsed resume JSON data to Gemini to get a structured analysis.
    Never send the raw PDF/DOCX or full text.
    """
    key = os.getenv("GEMINI_API_KEY")
    if not key:
        raise ValueError("GEMINI_API_KEY is not set in the environment variables.")
    
    # Configure safety
    genai.configure(api_key=key)

    # Clean the input dictionary to only structured parsed data
    clean_data = {
        "candidate_name": resume_data.get("candidate_name", ""),
        "summary": resume_data.get("summary", ""),
        "education": resume_data.get("education", []),
        "experience": resume_data.get("experience", []),
        "projects": resume_data.get("projects", []),
        "technical_skills": resume_data.get("technical_skills", {}),
        "soft_skills": resume_data.get("soft_skills", []),
        "languages": resume_data.get("languages", [])
    }
    
    prompt = (
        "You are an expert recruitment assistant. Analyze the parsed resume JSON:\n"
        f"```json\n{json.dumps(clean_data, indent=2)}\n```\n\n"
        "Provide a comprehensive structured analysis. You MUST return ONLY a JSON object conforming exactly to this schema:\n"
        "{\n"
        "  \"overall_score\": integer (1 to 100),\n"
        "  \"ats_score\": integer (1 to 100),\n"
        "  \"strengths\": list of strings,\n"
        "  \"weaknesses\": list of strings,\n"
        "  \"missing_skills\": list of strings (gaps/missing skills matching their candidate level/goals),\n"
        "  \"recommended_roles\": list of strings,\n"
        "  \"experience_level\": string (e.g., 'Entry', 'Mid-Level', 'Senior', 'Lead'),\n"
        "  \"technical_level\": string (e.g., 'Beginner', 'Intermediate', 'Expert', 'Advanced'),\n"
        "  \"communication_level\": string (e.g., 'Basic', 'Good', 'Professional', 'Excellent'),\n"
        "  \"summary\": string (concise 2-3 sentence AI summary of candidate strengths)\n"
        "}"
    )

    try:
        model = genai.GenerativeModel("gemini-2.5-flash")
        response = model.generate_content(
            prompt,
            generation_config={"response_mime_type": "application/json"}
        )
        text = response.text.strip()
        result = json.loads(text)
        
        # Enforce all required keys and correct data types
        validated = {
            "overall_score": int(result.get("overall_score") if result.get("overall_score") is not None else 70),
            "ats_score": int(result.get("ats_score") if result.get("ats_score") is not None else 70),
            "strengths": list(result.get("strengths") if result.get("strengths") is not None else []),
            "weaknesses": list(result.get("weaknesses") if result.get("weaknesses") is not None else []),
            "missing_skills": list(result.get("missing_skills") if result.get("missing_skills") is not None else []),
            "recommended_roles": list(result.get("recommended_roles") if result.get("recommended_roles") is not None else []),
            "experience_level": str(result.get("experience_level") if result.get("experience_level") is not None else "Unknown"),
            "technical_level": str(result.get("technical_level") if result.get("technical_level") is not None else "Unknown"),
            "communication_level": str(result.get("communication_level") if result.get("communication_level") is not None else "Unknown"),
            "summary": str(result.get("summary") if result.get("summary") is not None else "")
        }
        return validated
    except Exception as e:
        logger.error(f"[GEMINI_SERVICE] Gemini API call or response parsing failed: {e}")
        raise


def match_job_description(resume_data: dict, job_description: str) -> dict:
    """
    Send the parsed resume JSON data + job description to Gemini to get a compatibility analysis,
    including matching metrics and exactly 10 interview questions.
    """
    key = os.getenv("GEMINI_API_KEY")
    if not key:
        raise ValueError("GEMINI_API_KEY is not set in the environment variables.")
    
    # Configure safety
    genai.configure(api_key=key)

    # Clean the input dictionary to only structured parsed data
    clean_data = {
        "candidate_name": resume_data.get("candidate_name", ""),
        "summary": resume_data.get("summary", ""),
        "education": resume_data.get("education", []),
        "experience": resume_data.get("experience", []),
        "projects": resume_data.get("projects", []),
        "technical_skills": resume_data.get("technical_skills", {}),
        "soft_skills": resume_data.get("soft_skills", []),
        "languages": resume_data.get("languages", [])
    }
    
    prompt = (
        "You are an expert technical recruiter and interviewer. Compare the candidate's parsed resume JSON:\n"
        f"```json\n{json.dumps(clean_data, indent=2)}\n```\n\n"
        "against the following Job Description (JD):\n"
        f"\"\"\"\n{job_description}\n\"\"\"\n\n"
        "Perform a thorough comparison. You MUST return ONLY a JSON object conforming exactly to this schema:\n"
        "{\n"
        "  \"match_percentage\": integer (1 to 100 representing how well the candidate fits the requirements),\n"
        "  \"job_title\": string (the job title extracted from the Job Description),\n"
        "  \"required_skills\": list of strings (key required skills extracted from the JD),\n"
        "  \"preferred_skills\": list of strings (preferred/nice-to-have skills extracted from the JD),\n"
        "  \"matched_skills\": list of strings (skills candidate has that match the JD),\n"
        "  \"missing_skills\": list of strings (required/preferred skills from the JD that the candidate lacks),\n"
        "  \"recommendation\": string (specifically one of these: 'Highly Recommended', 'Recommended', 'Needs Review'),\n"
        "  \"analysis_summary\": string (2-3 sentences explaining the match alignment),\n"
        "  \"suggested_topics\": list of strings (3-5 interview topics to focus on based on their background and the JD),\n"
        "  \"interview_questions\": list of exactly 10 strings (structured, candidate-specific interview questions based on their resume, the JD, and their missing skills to probe their actual proficiency)\n"
        "}"
    )

    try:
        model = genai.GenerativeModel("gemini-2.5-flash")
        response = model.generate_content(
            prompt,
            generation_config={"response_mime_type": "application/json"}
        )
        text = response.text.strip()
        result = json.loads(text)
        
        # Enforce schemas
        validated = {
            "match_percentage": int(result.get("match_percentage") if result.get("match_percentage") is not None else 50),
            "job_title": str(result.get("job_title") if result.get("job_title") is not None else "Specified Role"),
            "required_skills": list(result.get("required_skills") if result.get("required_skills") is not None else []),
            "preferred_skills": list(result.get("preferred_skills") if result.get("preferred_skills") is not None else []),
            "matched_skills": list(result.get("matched_skills") if result.get("matched_skills") is not None else []),
            "missing_skills": list(result.get("missing_skills") if result.get("missing_skills") is not None else []),
            "recommendation": str(result.get("recommendation") if result.get("recommendation") is not None else "Needs Review"),
            "analysis_summary": str(result.get("analysis_summary") if result.get("analysis_summary") is not None else ""),
            "suggested_topics": list(result.get("suggested_topics") if result.get("suggested_topics") is not None else []),
            "interview_questions": list(result.get("interview_questions") if result.get("interview_questions") is not None else [])
        }
        # Guarantee exactly 10 questions
        questions = validated["interview_questions"]
        if len(questions) < 10:
            while len(questions) < 10:
                questions.append(f"Can you explain your experience as a {validated['job_title']}?")
        elif len(questions) > 10:
            validated["interview_questions"] = questions[:10]
            
        return validated
    except Exception as e:
        logger.error(f"[GEMINI_SERVICE] Job matching failed: {e}")
        raise
