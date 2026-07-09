"""services/role_service.py - Role definitions and skill matching (Phase 5)"""

# ─── Job Role Definitions ────────────────────────────────────────────────────
# To add a new role, simply append a new dict to this list.
JOB_ROLES = [
    {
        "id": "python_fullstack",
        "title": "Python Full Stack Developer",
        "required_skills": [
            "python", "flask", "django", "fastapi", "react",
            "rest api", "git", "docker", "mysql", "mongodb",
        ],
    },
    {
        "id": "software_tester",
        "title": "Software Tester",
        "required_skills": [
            "manual testing", "automation testing", "selenium", "junit",
            "testng", "sql", "api testing", "jmeter",
        ],
    },
    {
        "id": "network_engineer",
        "title": "Network Engineer",
        "required_skills": [
            "networking", "routing", "switching", "firewall", "tcp/ip",
            "linux", "dns", "ccna", "subnetting",
        ],
    },
]


def get_all_roles() -> list:
    """Return all available job roles."""
    return JOB_ROLES


def match_skills_to_roles(candidate_skills: list) -> dict:
    """
    Calculate skill match score for each role.
    Returns role_id → score mapping. Implemented fully in Phase 5.
    """
    raise NotImplementedError("Role matching — implemented in Phase 5")
