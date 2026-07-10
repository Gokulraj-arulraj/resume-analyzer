"""services/role_service.py - Dynamic job roles and semantic skill matching"""

import re
import logging
from bson import ObjectId
from database import job_roles_col, role_matches_col, resumes_col
from services.ats.skills_analyzer import TECHNICAL_SKILL_CATEGORIES, SOFT_SKILLS

logger = logging.getLogger(__name__)

SKILLS_DISPLAY_MAP = {
    "python": "Python",
    "flask": "Flask",
    "mongodb": "MongoDB",
    "react": "React",
    "react native": "React Native",
    "django": "Django",
    "fastapi": "FastAPI",
    "nodejs": "Node.js",
    "node.js": "Node.js",
    "express": "Express",
    "next.js": "Next.js",
    "nextjs": "Next.js",
    "nuxt": "Nuxt",
    "svelte": "Svelte",
    "laravel": "Laravel",
    "rails": "Ruby on Rails",
    "asp.net": "ASP.NET",
    "jquery": "jQuery",
    "graphql": "GraphQL",
    "mysql": "MySQL",
    "postgresql": "PostgreSQL",
    "postgres": "PostgreSQL",
    "sqlite": "SQLite",
    "redis": "Redis",
    "cassandra": "Cassandra",
    "elasticsearch": "Elasticsearch",
    "oracle": "Oracle",
    "sql server": "SQL Server",
    "mssql": "SQL Server",
    "dynamodb": "DynamoDB",
    "firebase": "Firebase",
    "supabase": "Supabase",
    "mariadb": "MariaDB",
    "neo4j": "Neo4j",
    "influxdb": "InfluxDB",
    "aws": "AWS",
    "azure": "Azure",
    "gcp": "GCP",
    "google cloud": "Google Cloud",
    "docker": "Docker",
    "kubernetes": "Kubernetes",
    "k8s": "Kubernetes",
    "terraform": "Terraform",
    "ansible": "Ansible",
    "jenkins": "Jenkins",
    "github actions": "GitHub Actions",
    "gitlab ci": "GitLab CI",
    "circleci": "CircleCI",
    "helm": "Helm",
    "prometheus": "Prometheus",
    "grafana": "Grafana",
    "nginx": "Nginx",
    "apache": "Apache",
    "tensorflow": "TensorFlow",
    "pytorch": "PyTorch",
    "scikit-learn": "Scikit-Learn",
    "pandas": "Pandas",
    "numpy": "NumPy",
    "keras": "Keras",
    "spark": "Spark",
    "hadoop": "Hadoop",
    "airflow": "Airflow",
    "kafka": "Kafka",
    "dbt": "dbt",
    "tableau": "Tableau",
    "power bi": "Power BI",
    "machine learning": "Machine Learning",
    "deep learning": "Deep Learning",
    "nlp": "NLP",
    "computer vision": "Computer Vision",
    "junit": "JUnit",
    "pytest": "PyTest",
    "selenium": "Selenium",
    "cypress": "Cypress",
    "jest": "Jest",
    "mocha": "Mocha",
    "chai": "Chai",
    "postman": "Postman",
    "testng": "TestNG",
    "playwright": "Playwright",
    "cucumber": "Cucumber",
    "robot framework": "Robot Framework",
    "flutter": "Flutter",
    "android": "Android",
    "ios": "iOS",
    "swift": "Swift",
    "kotlin": "Kotlin",
    "xamarin": "Xamarin",
    "ionic": "Ionic",
    "oauth": "OAuth",
    "jwt": "JWT",
    "ssl": "SSL",
    "tls": "TLS",
    "penetration testing": "Penetration Testing",
    "owasp": "OWASP",
    "cybersecurity": "Cybersecurity",
    "encryption": "Encryption",
    "firewalls": "Firewalls",
    "siem": "SIEM",
    "git": "Git",
    "github": "GitHub",
    "gitlab": "GitLab",
    "c++": "C++",
    "cpp": "C++",
    "c#": "C#",
    "csharp": "C#",
    "dotnet": ".NET",
    ".net": ".NET",
    "html": "HTML",
    "css": "CSS",
    "rest api": "REST API",
    "restful api": "RESTful API",
    "ci/cd": "CI/CD",
}

def get_skill_display_name(skill: str) -> str:
    """Map normalized lowercase skill to preferred display casing."""
    normalized = skill.lower().strip()
    if normalized in SKILLS_DISPLAY_MAP:
        return SKILLS_DISPLAY_MAP[normalized]
    return skill.title()

def get_suggested_skills(query_str: str) -> list[str]:
    """Get a list of case-insensitive auto-completion skill suggestions."""
    query_lower = query_str.lower().strip()
    if not query_lower:
        return []

    unique_skills = set()

    # 1. Add from internal dictionary
    for category, skills in TECHNICAL_SKILL_CATEGORIES.items():
        for skill in skills:
            unique_skills.add(skill)
    for skill in SOFT_SKILLS:
        unique_skills.add(skill)

    # 2. Add from previously uploaded resumes
    try:
        for res in resumes_col.find({}, {"raw_skills": 1, "technical_skills": 1, "soft_skills": 1}):
            for skill in res.get("raw_skills", []):
                if skill:
                    unique_skills.add(str(skill).strip())
            for cat, skills_list in res.get("technical_skills", {}).items():
                if isinstance(skills_list, list):
                    for skill in skills_list:
                        if skill:
                            unique_skills.add(str(skill).strip())
            for skill in res.get("soft_skills", []):
                if skill:
                    unique_skills.add(str(skill).strip())
    except Exception as exc:
        logger.warning("[ROLE_SERVICE] Failed to query resume skills: %s", exc)

    # 3. Add from existing Job Roles
    try:
        for role in job_roles_col.find({}, {"required_skills": 1, "preferred_skills": 1}):
            for skill in role.get("required_skills", []):
                if skill:
                    unique_skills.add(str(skill).strip())
            for skill in role.get("preferred_skills", []):
                if skill:
                    unique_skills.add(str(skill).strip())
    except Exception as exc:
        logger.warning("[ROLE_SERVICE] Failed to query job role skills: %s", exc)

    # Normalize skill names to their canonical display form to avoid duplicates
    display_suggestions = {}
    for skill in unique_skills:
        skill_lower = skill.lower().strip()
        if not skill_lower:
            continue
        display_name = get_skill_display_name(skill_lower)
        display_suggestions[skill_lower] = display_name

    # Filter suggestions by substring
    matched_results = []
    for skill_lower, display_name in display_suggestions.items():
        if skill_lower.startswith(query_lower):
            matched_results.append((0, display_name))
        elif query_lower in skill_lower:
            matched_results.append((1, display_name))

    matched_results.sort(key=lambda item: (item[0], item[1].lower()))
    return [display_name for rank, display_name in matched_results[:15]]

def get_all_roles() -> list:
    """Return all available job roles from MongoDB."""
    try:
        roles = list(job_roles_col.find())
        for r in roles:
            r["_id"] = str(r["_id"])
        return roles
    except Exception as exc:
        logger.error("[ROLE_SERVICE] Failed to retrieve roles: %s", exc)
        return []

def normalize_skill(s: str) -> str:
    """Normalize skill string to aid robust semantic token matching."""
    s = s.lower().strip()
    s = s.replace("c++", "cpp").replace("c#", "csharp").replace(".net", "dotnet")
    return re.sub(r"[^a-z0-9]", "", s)

def is_skill_present(skill: str, candidate_skills_lower: set[str], text_lower: str) -> bool:
    """True if a skill is in candidate's skills set or exists as a word in resume text."""
    skill_lower = skill.lower().strip()
    if not skill_lower:
        return False
        
    # Direct match in parsed skills
    if skill_lower in candidate_skills_lower:
        return True
        
    # Check normalized form
    if normalize_skill(skill_lower) in candidate_skills_lower:
        return True

    # Word/Token boundary match in full resume body text
    safe_skill = re.escape(skill_lower)
    # Target spaces, punctuation, or string start/end boundaries to prevent incorrect partial matches
    pattern = r'(?<=^|[^a-zA-Z0-9+#.])' + safe_skill + r'(?=$|[^a-zA-Z0-9+#.])'
    return bool(re.search(pattern, text_lower))

def match_resume_to_role(resume: dict, role: dict) -> dict:
    """
    Calculate semantic match score against a job role.
    
    Returns:
        {
            "semantic_match_score": int,
            "matched_skills": list[str],
            "missing_skills": list[str],
            "status": str
        }
    """
    # 1. Gather all candidate skills from resume
    cand_skills = set()
    for skill in resume.get("raw_skills", []):
        if skill:
            cand_skills.add(str(skill).lower().strip())
            cand_skills.add(normalize_skill(str(skill)))
            
    for category, skills in resume.get("technical_skills", {}).items():
        if isinstance(skills, list):
            for skill in skills:
                if skill:
                    cand_skills.add(str(skill).lower().strip())
                    cand_skills.add(normalize_skill(str(skill)))
                    
    for skill in resume.get("soft_skills", []):
        if skill:
            cand_skills.add(str(skill).lower().strip())
            cand_skills.add(normalize_skill(str(skill)))

    resume_text_lower = (resume.get("resume_text", "") or "").lower()

    # 2. Extract role skills
    required_skills = role.get("required_skills", [])
    preferred_skills = role.get("preferred_skills", [])

    matched_req = []
    missing_req = []
    for skill in required_skills:
        if is_skill_present(skill, cand_skills, resume_text_lower):
            matched_req.append(skill)
        else:
            missing_req.append(skill)

    matched_pref = []
    missing_pref = []
    for skill in preferred_skills:
        if is_skill_present(skill, cand_skills, resume_text_lower):
            matched_pref.append(skill)
        else:
            missing_pref.append(skill)

    # 3. Calculate score (70% weight for required, 30% for preferred)
    n_req_total = len(required_skills)
    n_pref_total = len(preferred_skills)

    req_score = 100.0
    if n_req_total > 0:
        req_score = (len(matched_req) / n_req_total) * 100.0

    pref_score = 100.0
    if n_pref_total > 0:
        pref_score = (len(matched_pref) / n_pref_total) * 100.0

    if n_req_total == 0 and n_pref_total == 0:
        score = 0
    elif n_pref_total == 0:
        score = round(req_score)
    elif n_req_total == 0:
        score = round(pref_score)
    else:
        score = round((req_score * 0.7) + (pref_score * 0.3))

    score = max(0, min(score, 100))

    # Calculate status recommendation
    if score >= 85:
        status = "Highly Recommended"
    elif score >= 70:
        status = "Recommended"
    else:
        status = "Needs Review"

    return {
        "semantic_match_score": score,
        "matched_skills": matched_req + matched_pref,
        "missing_skills": missing_req + missing_pref,
        "status": status
    }
