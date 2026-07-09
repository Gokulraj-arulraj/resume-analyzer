"""
utils/skills_data.py
──────────────────────────────────────────────────────────────────────────────
Predefined, categorised skills dictionary used by the extractor service.
Matches Phase 2 categories and definitions.
──────────────────────────────────────────────────────────────────────────────
"""

# ─── Technical Skills ─────────────────────────────────────────────────────────

TECHNICAL_SKILLS: dict[str, list[str]] = {
    "Programming Languages": [
        "python", "java", "c++", "c#", "javascript", "typescript",
        "golang", "rust", "ruby", "swift", "kotlin", "scala",
        "matlab", "perl", "php", "bash", "groovy", "objective-c", "dart",
        # Case-sensitive / special regex checked in extractor: "go", "c", "r"
    ],
    "Frontend": [
        "html", "css", "react", "angular", "vue", "next.js", "nextjs",
        "svelte", "jquery", "bootstrap", "tailwindcss", "tailwind",
        "material ui", "chakra ui", "ant design", "webpack", "vite", "redux",
        "sass", "scss", "less",
    ],
    "Backend": [
        "flask", "django", "fastapi", "express", "node.js", "nodejs",
        "spring boot", "spring", "laravel", "rails", "ruby on rails",
        "asp.net", "nestjs", "grpc", "graphql", "microservices", "serverless",
        "rabbitmq", "kafka", "redis", "nginx", "apache", "websockets",
    ],
    "Database": [
        "mysql", "postgresql", "postgres", "sqlite", "oracle", "sql server",
        "mongodb", "cassandra", "redis", "dynamodb", "firebase", "firestore",
        "elasticsearch", "supabase", "sql", "nosql",
    ],
    "Cloud": [
        "aws", "amazon web services", "cloud", "azure", "microsoft azure",
        "google cloud", "google cloud platform", "gcp", "heroku", "vercel",
        "netlify", "digitalocean", "cloudflare",
    ],
    "DevOps": [
        "docker", "kubernetes", "k8s", "terraform", "ansible", "jenkins",
        "gitlab ci", "github actions", "ci/cd", "prometheus", "grafana",
    ],
    "Testing": [
        "unit testing", "integration testing", "e2e testing", "tdd", "bdd",
        "pytest", "unittest", "jest", "mocha", "selenium", "cypress",
        "playwright", "postman", "jmeter", "junit", "testng", "qa",
    ],
    "Networking": [
        "tcp/ip", "tcp", "udp", "http", "https", "ssh", "dns", "dhcp",
        "firewall", "vpn", "load balancing", "cdn",
    ],
    "Operating Systems": [
        "linux", "ubuntu", "centos", "debian", "macos", "windows", "unix",
    ],
    "Tools": [
        "git", "github", "gitlab", "jira", "confluence", "trello", "notion",
        "slack", "vs code", "visual studio code", "intellij", "pycharm",
        "figma", "sketch", "adobe xd", "photoshop", "illustrator",
    ],
    "CMS": [
        "wordpress", "woocommerce", "elementor", "shopify", "drupal", "joomla",
    ],
    "Data Analysis": [
        "excel", "power bi", "pandas", "numpy", "tableau", "matplotlib",
        "seaborn", "scikit-learn", "tensorflow", "pytorch",
    ],
}

# ─── Soft Skills ──────────────────────────────────────────────────────────────

SOFT_SKILLS: list[str] = [
    "communication", "leadership", "problem solving", "problem-solving",
    "analytical thinking", "analytical", "teamwork", "team player",
    "collaboration", "time management", "self learning", "self-learning",
    "quick learner", "adaptability", "adaptable", "critical thinking",
    "creativity", "interpersonal skills", "negotiation", "conflict resolution",
    "presentation skills", "decision making", "stress management", "empathy",
]

# ─── Human Languages ──────────────────────────────────────────────────────────

HUMAN_LANGUAGES: list[str] = [
    "english", "hindi", "urdu", "arabic", "french", "german", "spanish",
    "portuguese", "chinese", "mandarin", "japanese", "korean", "russian",
    "italian", "dutch", "turkish", "persian", "farsi", "bengali", "punjabi",
    "tamil", "telugu", "marathi", "gujarati", "kannada", "malayalam",
]

# ─── Helper: flat list of all technical skills ────────────────────────────────

ALL_TECH_SKILLS: list[str] = [
    skill for skills in TECHNICAL_SKILLS.values() for skill in skills
] + ["go", "c", "r"]

# ─── Section Headers (used by extractor for section detection) ────────────────

SECTION_HEADERS: dict[str, list[str]] = {
    "education": [
        "education", "academic background", "academic history",
        "educational qualification", "qualification", "academic qualifications",
        "schooling", "education qualification", "academic details",
        "academics", "qualifications",
    ],
    "experience": [
        "experience", "work experience", "professional experience",
        "employment history", "work history", "career history",
        "professional background", "internship", "internships",
        "employment", "internship experience", "industrial training",
    ],
    "projects": [
        "projects", "project experience", "personal projects",
        "academic projects", "key projects", "notable projects",
        "technical projects", "use case", "case study",
        "mini project", "major project", "implementations", "project",
    ],
    "certifications": [
        "certifications", "certificates", "certification", "certificate",
        "licenses", "achievements", "courses", "professional development",
    ],
    "skills": [
        "skills", "technical skills", "core competencies",
        "key skills", "technologies", "tech stack", "tools",
        "programming languages", "software proficiency", "skills & tools",
        "core skills", "competencies", "expertise",
    ],
    "languages": [
        "languages", "language proficiency", "spoken languages",
        "languages known",
    ],
    "summary": [
        "summary", "profile", "objective", "professional summary",
        "career objective", "about", "about me", "overview", "career profile",
        "personal profile",
    ],
}
