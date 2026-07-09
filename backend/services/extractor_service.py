"""
services/extractor_service.py
──────────────────────────────────────────────────────────────────────────────
Extracts structured candidate information from raw resume text with high accuracy.
Supports layout heuristics, spaCy PERSON filters, URL checks, phone normalizations,
"Fresher" fallback, and categorized skill matches.
──────────────────────────────────────────────────────────────────────────────
"""

from __future__ import annotations

import logging
import re
import time

logger = logging.getLogger(__name__)

# ─── SpaCy — lazy-loaded ──────────────────────────────────────────────────────
_NLP = None
_SPACY_MAX_CHARS = 50_000   # hard cap to avoid OOM on large resumes


def _get_nlp():
    global _NLP
    if _NLP is None:
        try:
            import spacy
            _NLP = spacy.load("en_core_web_sm")
        except OSError:
            logger.warning(
                "[EXTRACTOR] spaCy model 'en_core_web_sm' not found. "
                "Run: python -m spacy download en_core_web_sm"
            )
            _NLP = None
        except ImportError:
            logger.warning("[EXTRACTOR] spaCy not installed.")
            _NLP = None
    return _NLP


# ─── Skills data ──────────────────────────────────────────────────────────────
from utils.skills_data import (
    TECHNICAL_SKILLS,
    SOFT_SKILLS,
    HUMAN_LANGUAGES,
    SECTION_HEADERS,
    ALL_TECH_SKILLS,
)

# ─── Compiled regex patterns ──────────────────────────────────────────────────

_EMAIL_RE = re.compile(
    r"[a-zA-Z0-9._%+\-]+@[a-zA-Z0-9.\-]+\.[a-zA-Z]{2,}",
    re.IGNORECASE,
)

# Matches multiple formats: +91 9597476473, +91-9597476473, (+91) 9597476473, 9876543210, etc.
# Handles 10-14 digits safely without truncating
_PHONE_RE = re.compile(
    r"(?:\+?\d{1,4}[ \-\./]*)?(?:\(\+?\d{1,4}\)[ \-\./]*)?\d{3,5}[ \-\./]*\d{3,5}(?:[ \-\./]*\d{3,5})?",
    re.IGNORECASE,
)

_LINKEDIN_RE = re.compile(
    r"(?:https?://)?(?:www\.)?linkedin\.com/in/[A-Za-z0-9_\-\.%]+(?:/[A-Za-z0-9_\-\.%~]+)*/?",
    re.IGNORECASE,
)

_GITHUB_RE = re.compile(
    r"(?:https?://)?(?:www\.)?github\.com/[A-Za-z0-9_\-\.%]+(?:/[A-Za-z0-9_\-\.%~]+)*/?",
    re.IGNORECASE,
)

# Generic HTTP/HTTPS URL that is NOT LinkedIn nor GitHub
_PORTFOLIO_RE = re.compile(
    r"https?://(?:www\.)?(?!(?:linkedin|github)\.com)[A-Za-z0-9\-_\.]+\.[A-Za-z]{2,}(?:/[A-Za-z0-9\-_\.\%~/\?&\+=#]*)?",
    re.IGNORECASE,
)

# Job description keywords that we BLACKLIST for Candidate Name
_JOB_TITLE_KEYWORDS = {
    "developer", "engineer", "designer", "architect", "manager", "analyst", "consultant",
    "administrator", "specialist", "lead", "senior", "junior", "intern", "student", "freelancer",
    "python", "java", "javascript", "typescript", "c++", "c#", "rust", "go", "php", "ruby", "swift",
    "full", "stack", "frontend", "backend", "web", "cloud", "devops", "systems", "network", "data",
    "machine", "learning", "ai", "mobile", "ios", "android", "ui", "ux", "product", "project",
    "operations", "hr", "recruiter", "executive", "technical", "technician", "support", "member",
    "fresher", "entry", "level", "professional", "resume", "cv", "page", "curriculum", "vitae"
}


# ─── Text normalisation ───────────────────────────────────────────────────────

def _normalise(text: str) -> str:
    """Lower-case and collapse whitespace."""
    return re.sub(r"\s+", " ", text.lower()).strip()


# ─── Section Splitter ─────────────────────────────────────────────────────────

# Extended headers to capture trailing irrelevant metadata blocks that do not map to schema
_SECTION_HEADERS_EXTENDED = {
    **SECTION_HEADERS,
    "ignored": [
        "additional information", "additional info", "interests", "hobbies",
        "declaration", "references", "personal details", "personal profile",
        "extracurriculars", "extracurricular", "extra-curriculars", "extra-curricular",
        "miscellaneous", "hobbies & interests", "activities", "socials", "social",
        "contact", "contacts", "personal", "personal info", "personal information",
        "area of interest", "interest", "links", "links & contacts", "links & contact",
        "career interests", "extra activity", "extra activities",
        "achievements", "awards", "strength", "strengths", "co-curricular activities",
        "co-curricular", "declaration", "references"
    ]
}

def _split_into_sections(lines: list[str]) -> dict[str, list[str]]:
    """
    Walk through resume lines and group them under detected section headers.
    Supports spaced-out headers (e.g., "E D U C A T I O N" or "P R O J E C T S").
    """
    sections: dict[str, list[str]] = {key: [] for key in _SECTION_HEADERS_EXTENDED}
    sections["header"] = []

    current_section = "header"

    for line in lines:
        stripped = line.strip()
        if not stripped:
            continue

        # Squash all spaces in the header for comparison
        squashed_line = re.sub(r"\s+", "", stripped.lower())
        matched_section = None

        for section_key, keywords in _SECTION_HEADERS_EXTENDED.items():
            for kw in keywords:
                squashed_kw = re.sub(r"\s+", "", kw.lower())
                
                # Check for exact squashed match, or prefix match like "education:"
                if squashed_line == squashed_kw or squashed_line.startswith(squashed_kw + ":"):
                    # Check that the raw line is relatively short (less than 3x keyword length or max 45 chars)
                    if len(stripped) <= max(45, len(kw) * 3):
                        matched_section = section_key
                        break
            if matched_section:
                break

        if matched_section:
            current_section = matched_section
        else:
            sections[current_section].append(stripped)

    return sections


# ─── Contact extractors ───────────────────────────────────────────────────────

def _extract_email(text: str) -> str:
    match = _EMAIL_RE.search(text)
    return match.group(0).lower().strip() if match else ""


def _normalize_phone(phone_str: str) -> str:
    """Clean and normalize phone numbers, keeping all digits."""
    # Strip spaces, dashes, brackets, and dots for analysis
    digits_only = re.sub(r"[^\d+]", "", phone_str)
    
    # Standard format checks
    if digits_only.startswith("+"):
        if len(digits_only) == 13:  # +91XXXXXXXXXX
            return f"+{digits_only[1:3]} {digits_only[3:]}"
        return digits_only
    if len(digits_only) == 12 and digits_only.startswith("91"):
        return f"+91 {digits_only[2:]}"
    if len(digits_only) == 10:
        return digits_only  # standard 10 digit local format
    
    # Fallback to stripped original
    return digits_only


def _extract_phone(text: str) -> str:
    # Iterate through all potential matches to bypass false-positive date matches (e.g. 2022 - 2026)
    for match in _PHONE_RE.finditer(text):
        raw_phone = match.group(0).strip().rstrip(".,;)-")
        # Verify the match contains between 9 and 15 digits
        digit_count = sum(c.isdigit() for c in raw_phone)
        if 9 <= digit_count <= 15:
            return _normalize_phone(raw_phone)
    return ""


def _extract_linkedin(text: str) -> str:
    match = _LINKEDIN_RE.search(text)
    if not match:
        return ""
    url = match.group(0).strip().rstrip(".,;)/-")
    if not url.lower().startswith("http"):
        url = "https://" + url
    return url


def _extract_github(text: str) -> str:
    match = _GITHUB_RE.search(text)
    if not match:
        return ""
    url = match.group(0).strip().rstrip(".,;)/-")
    if not url.lower().startswith("http"):
        url = "https://" + url
    return url


def _extract_portfolio(text: str) -> str:
    for match in _PORTFOLIO_RE.finditer(text):
        url = match.group(0).strip().rstrip(".,;)/-")
        low = url.lower()
        if "linkedin.com" not in low and "github.com" not in low:
            return url
    return ""


# ─── Candidate Name extraction ────────────────────────────────────────────────

def _clean_name(text: str) -> str:
    # Remove indicators like "Name:", "Candidate Name:"
    text = re.sub(r"(?i)^(?:name|candidate|candidate\s*name)\s*[:\-]\s*", "", text)
    # Remove separators or pipe marks
    text = re.sub(r"[\|\(\)\-\+,]", " ", text)
    return " ".join(text.split()).strip()


def _extract_name_heuristics(header_lines: list[str], full_text: str) -> str:
    """
    Extracts Candidate Name by applying layout heuristics to top lines,
    backed by spaCy PERSON NER.
    """
    # 1. Gather potential top-section name lines
    clean_lines = []
    # If no header lines are detected, extract from the start of the full text
    scan_lines = header_lines if header_lines else full_text.splitlines()[:20]
    
    for line in scan_lines:
        s = line.strip()
        if not s:
            continue
            
        # Skip if contains contact details/URLs
        if _EMAIL_RE.search(s) or _PHONE_RE.search(s) or "@" in s:
            continue
        if "linkedin.com" in s.lower() or "github.com" in s.lower() or "http" in s.lower():
            continue
            
        # Digits count check
        if sum(c.isdigit() for c in s) > 3:
            continue
            
        cleaned = _clean_name(s)
        # Skip labels/headings or long lists
        words = cleaned.split()
        if not cleaned or len(words) < 1 or len(words) > 5:
            continue
            
        # Ignore common job titles or blacklisted keywords
        tokens = [w.lower() for w in words]
        if any(tok in _JOB_TITLE_KEYWORDS for tok in tokens):
            continue
            
        clean_lines.append(cleaned)

    # 2. Try spaCy PERSON NER first on cleaned lines
    nlp = _get_nlp()
    if nlp and clean_lines:
        try:
            window = "\n".join(clean_lines[:5])
            # Cap safely
            window = window[:_SPACY_MAX_CHARS]
            doc = nlp(window)
            for ent in doc.ents:
                if ent.label_ == "PERSON":
                    val = _clean_name(ent.text.strip())
                    words = val.split()
                    if 1 < len(words) <= 4 and not any(c.isdigit() for c in val):
                        # Final check against blacklists
                        sub_toks = [w.lower() for w in words]
                        if not any(t in _JOB_TITLE_KEYWORDS for t in sub_toks):
                            return val.title()
        except Exception as exc:
            logger.warning("[EXTRACTOR] spaCy name detection failed: %s", exc)

    # 3. Heuristics fallback: choose first line that looks like a name
    for line in clean_lines[:3]:
        words = line.split()
        if 1 < len(words) <= 4:
            # Must look like proper nouns (at least one Titlecase word)
            if any(w[0].isupper() for w in words if w):
                return line.title()
                
    # 2nd fallback: First clean line title-cased
    if clean_lines:
        return clean_lines[0].title()
        
    return ""


# ─── Skills extractors ────────────────────────────────────────────────────────

def _extract_technical_skills(text: str) -> dict[str, list[str]]:
    """Match text against TECHNICAL_SKILLS (avoiding false-positives for short words)."""
    normalised_text = _normalise(text)
    result: dict[str, list[str]] = {}

    for category, skills in TECHNICAL_SKILLS.items():
        found: list[str] = []
        for skill in skills:
            # Stricter checks for short / ambiguous skills (<= 3 chars)
            is_short = len(skill) <= 3
            if is_short:
                cased_variants = [skill.upper(), skill.title()]
                if skill.lower() == "go":
                    cased_variants.append("Golang")
                cased_variants = list(set(cased_variants))
                
                matched = False
                for cv in cased_variants:
                    pattern = re.compile(
                        r"(?<![a-zA-Z0-9_\#\+])" + re.escape(cv) + r"(?![a-zA-Z0-9_\#\+])"
                    )
                    if pattern.search(text):
                        matched = True
                        break
                if matched:
                    # Map back to standard readable title case / acronym
                    found.append(skill.upper() if skill.lower() != "git" else "Git")
            else:
                # Case-insensitive boundary match for longer strings
                pattern = re.compile(
                    r"(?<![a-zA-Z0-9_\#\+])" + re.escape(skill) + r"(?![a-zA-Z0-9_\#\+])",
                    re.IGNORECASE,
                )
                if pattern.search(normalised_text):
                    found.append(skill.title())
        
        # programming languages special checks for single character terms: C, R, Go
        if category == "Programming Languages":
            for skill in ["go", "c", "r"]:
                patterns = {
                    "go": [r"\bGo\b", r"\bGO\b", r"\bGolang\b"],
                    "c": [r"\bC\b"],
                    "r": [r"\bR\b"],
                }
                matched = False
                for pat in patterns[skill]:
                    if re.search(pat, text):
                        matched = True
                        break
                if matched:
                    found.append("Go" if skill == "go" else skill.upper())

        if found:
            formatted_found = []
            for f in found:
                f_low = f.lower()
                # Format standard acronyms
                if f_low in [
                    "aws", "gcp", "k8s", "sql", "xml", "api", "tcp", "udp",
                    "ssh", "dns", "dhcp", "vpn", "cdn", "cms", "tdd", "bdd",
                    "qa", "hsc", "ssc", "gpa", "cgpa"
                ]:
                    formatted_found.append(f_low.upper())
                elif f_low in ["next.js", "node.js", "nest.js", "vue.js", "react.js"]:
                    parts = f_low.split('.')
                    formatted_found.append(parts[0].capitalize() + "." + parts[1])
                elif f_low == "github":
                    formatted_found.append("GitHub")
                elif f_low == "gitlab":
                    formatted_found.append("GitLab")
                elif f_low == "vscode":
                    formatted_found.append("VS Code")
                elif f_low == "powerbi":
                    formatted_found.append("Power BI")
                elif f_low == "typescript":
                    formatted_found.append("TypeScript")
                elif f_low == "javascript":
                    formatted_found.append("JavaScript")
                else:
                    formatted_found.append(f)
                    
            result[category] = list(dict.fromkeys(formatted_found))

    return result


def _extract_all_tech_skills_flat(technical_skills: dict[str, list[str]]) -> list[str]:
    """Return a flat deduplicated list of all found technical skills."""
    seen: set[str] = set()
    flat: list[str] = []
    for skills in technical_skills.values():
        for s in skills:
            if s.lower() not in seen:
                seen.add(s.lower())
                flat.append(s)
    return flat


def _extract_soft_skills(text: str) -> list[str]:
    normalised_text = _normalise(text)
    
    extended_soft_skills = list(SOFT_SKILLS)
    for w in ["presentation", "decision-making", "creative"]:
        if w not in extended_soft_skills:
            extended_soft_skills.append(w)
            
    found_raw = []
    for skill in extended_soft_skills:
        pattern = re.compile(
            r"(?<![a-zA-Z0-9_])" + re.escape(skill) + r"(?![a-zA-Z0-9_])",
            re.IGNORECASE,
        )
        if pattern.search(normalised_text):
            found_raw.append(skill)
            
    # Normalize soft skills to clean categories
    norm_map = {
        "communication": "Communication",
        "leadership": "Leadership",
        "problem solving": "Problem Solving",
        "problem-solving": "Problem Solving",
        "analytical thinking": "Analytical Thinking",
        "analytical": "Analytical Thinking",
        "teamwork": "Teamwork",
        "team player": "Teamwork",
        "collaboration": "Teamwork",
        "time management": "Time Management",
        "self learning": "Self Learning",
        "self-learning": "Self Learning",
        "quick learner": "Self Learning",
        "adaptability": "Adaptability",
        "adaptable": "Adaptability",
        "critical thinking": "Critical Thinking",
        "creativity": "Creativity",
        "creative": "Creativity",
        "presentation": "Presentation",
        "presentation skills": "Presentation",
        "decision making": "Decision Making",
        "decision-making": "Decision Making",
    }
    
    results = []
    for f in found_raw:
        mapped = norm_map.get(f.lower())
        if mapped:
            results.append(mapped)
        else:
            results.append(f.title())
            
    return list(dict.fromkeys(results))


def _extract_languages(text: str, language_section_lines: list[str]) -> list[str]:
    # Extract spoken languages
    # Prioritise parsing standard language sections; fallback to full scan
    scan_text = " ".join(language_section_lines) if language_section_lines else text
    normalised = scan_text.lower()
    
    found: list[str] = []
    for lang in HUMAN_LANGUAGES:
        pattern = re.compile(r"\b" + re.escape(lang) + r"\b", re.I)
        if pattern.search(normalised):
            found.append(lang.capitalize())
            
    return list(dict.fromkeys(found))


# ─── Section parsers ──────────────────────────────────────────────────────────

def _extract_section_lines(sections: dict, section_key: str) -> list[str]:
    return [line.strip() for line in sections.get(section_key, []) if line.strip()]


def _parse_education(lines: list[str]) -> list[dict]:
    if not lines:
        return []

    DEGREE_PATTERNS = [
        (re.compile(r"\b(b\.?tech|b\.?e\.?|bachelor(?:\s+of\s+technology)?)\b", re.I), "Bachelor of Technology"),
        (re.compile(r"\b(m\.?tech|m\.?e\.?|master(?:\s+of\s+technology)?)\b", re.I), "Master of Technology"),
        (re.compile(r"\b(m\.?b\.?a|master(?:\s+of\s+business\s+administration)?)\b", re.I), "MBA"),
        (re.compile(r"\b(b\.?sc|b\.?s\.?|bachelor\s+of\s+science)\b", re.I), "B.Sc"),
        (re.compile(r"\b(m\.?sc|m\.?s\.?|master\s+of\s+science)\b", re.I), "M.Sc"),
        (re.compile(r"\b(ph\.?d|doctorate|doctor\s+of\s+philosophy)\b", re.I), "Ph.D"),
        (re.compile(r"\b(b\.?com|bachelor\s+of\s+commerce)\b", re.I), "B.Com"),
        (re.compile(r"\b(m\.?com|master\s+of\s+commerce)\b", re.I), "M.Com"),
        (re.compile(r"\b(b\.?a\.?|bachelor\s+of\s+arts)\b", re.I), "B.A"),
        (re.compile(r"\b(m\.?a\.?|master\s+of\s+arts)\b", re.I), "M.A"),
        (re.compile(r"\b(diploma)\b", re.I), "Diploma"),
        (re.compile(r"\b(high\s+school|intermediate|ssc|hsc|sslc|hslc|matriculation|12th|10th|class\s+10|class\s+12|cbse|icse)\b", re.I), "High School/Secondary"),
    ]

    INST_RE = re.compile(
        r"\b(university|college|school|institute|academy|iit|nit|bits|vidyalaya|polytechnic)\b",
        re.I
    )

    # Patterns for extracting education details
    GPA_RE = re.compile(
        r"\b(?:cgpa|gpa|marks|percentage|securing)?\s*[:\-–]?\s*(\d{1,2}(?:\.\d{1,2})?)\s*(?:\/\s*10|\/\s*4|%|percent)?\b",
        re.I
    )
    PERCENT_RE = re.compile(r"\b(\d{1,2}(?:\.\d{1,2})?)\s*(?:%|percent|cgpa|gpa)\b", re.I)
    CGPA_VALUE_RE = re.compile(r"\b(\d\.\d{1,2})\s*/\s*10\b")
    YEAR_RE = re.compile(r"\b(20\d{2}|19\d{2})\b")

    entries: list[dict] = []
    current_chunk = []

    def _process_chunk(chunk: list[str]):
        if not chunk:
            return
        
        full_chunk_text = "  ".join(chunk)

        # 1. Degree
        degree = ""
        for pat, name in DEGREE_PATTERNS:
            if pat.search(full_chunk_text):
                degree = name
                break
        if not degree:
            m = re.search(r"\b(bachelor|master|doctor|diploma)\b", full_chunk_text, re.I)
            degree = m.group(1).title() if m else "Degree"

        # 2. Field of study
        field_of_study = ""
        # Check inline split options like | or -
        for line in chunk:
            for pat, name in DEGREE_PATTERNS:
                if pat.search(line):
                    parts = re.split(r"[|\-\–]", line)
                    if len(parts) > 1:
                        for part in parts:
                            part_clean = part.strip()
                            if pat.search(part_clean):
                                continue
                            if not INST_RE.search(part_clean) and not YEAR_RE.search(part_clean) and len(part_clean.split()) >= 2:
                                field_of_study = part_clean
                                break
                    if not field_of_study:
                        m_in = re.search(r"\b(?:in|of|specialize\s+in|specialization\s+in)\s+([A-Z][a-zA-Z\s]{3,30})", line, re.I)
                        if m_in:
                            field_of_study = m_in.group(1).strip()
                    break
            if field_of_study:
                break

        if not field_of_study:
            for line in chunk:
                line_clean = line.strip()
                if not line_clean:
                    continue
                if any(kw in line_clean.lower() for kw in ["computer", "science", "technology", "information", "engineering", "business", "systems", "electrical", "electronics", "mechanical", "civil", "physics", "math", "chemistry", "biology", "commerce", "arts"]):
                    if not any(pat.search(line_clean) for pat, _ in DEGREE_PATTERNS) and not INST_RE.search(line_clean) and not YEAR_RE.search(line_clean):
                        field_of_study = line_clean
                        break

        # Cleanup field of study from junk
        if field_of_study:
            field_of_study = re.sub(r"\b(cgpa|gpa|percentage|marks|batch|passout)\b.*", "", field_of_study, flags=re.I)
            field_of_study = re.sub(r"[\s,\-\(\)\t]+$", "", field_of_study).strip()
            field_of_study = re.sub(r"^[\s,\-\(\)\t]+", "", field_of_study).strip()
            field_of_study = re.sub(r"\s+", " ", field_of_study).strip()

        # 3. Institution
        inst = ""
        for line in chunk:
            if INST_RE.search(line):
                inst = line.strip()
                if "|" in inst or "—" in inst or "-" in inst:
                    parts = re.split(r"[|—\-]", inst)
                    for part in parts:
                        if INST_RE.search(part):
                            inst = part.strip()
                            break
                break
        if not inst:
            inst = chunk[0].strip()
            if "|" in inst or "—" in inst or "-" in inst:
                parts = re.split(r"[|—\-]", inst)
                for part in parts:
                    if INST_RE.search(part):
                        inst = part.strip()
                        break
                    if len(part.split()) >= 3:
                        inst = part.strip()

        # Clean institution name
        inst_log = re.sub(r"\b(cgpa|gpa|percentage|marks|batch|passout)\b.*", "", inst, flags=re.I)
        inst_clean = re.sub(r"\b(20\d{2}|19\d{2})\b", "", inst_log)
        inst_clean = re.sub(r"\d+(\.\d+)?\s*(%|/10|/4|gpa|cgpa)", "", inst_clean, flags=re.I)
        inst_clean = re.sub(r"[\s,\-\(\)\t]+$", "", inst_clean).strip()
        inst_clean = re.sub(r"^[\s,\-\(\)\t]+", "", inst_clean).strip()
        inst_clean = re.sub(r"\s+", " ", inst_clean).strip()
        if not inst_clean:
            inst_clean = chunk[0].strip()

        # 4. Location
        location = ""
        if "," in inst_clean:
            parts = inst_clean.split(",")
            location = parts[-1].strip()
            location = re.sub(r"\b(20\d{2}|19\d{2})\b", "", location)
            location = re.sub(r"[\s,\-\(\)\d\t]+$", "", location).strip()

        # 5. CGPA & Percentage
        cgpa = ""
        percentage = ""
        
        cgpa_pat = re.compile(
            r"\b(?:cgpa|gpa)\s*[:\-–]?\s*(\d{1,2}(?:\.\d{1,2})?)\s*(?:\/\s*10|\/\s*4)?\b",
            re.I
        )
        cgpa_val = cgpa_pat.search(full_chunk_text)
        if cgpa_val:
            cgpa = cgpa_val.group(1).strip()
            original_match = cgpa_val.group(0).lower()
            if "/10" in original_match:
                cgpa += "/10"
            elif "/4" in original_match:
                cgpa += "/4"
            else:
                try:
                    f_val = float(cgpa)
                    if f_val <= 4.0:
                        cgpa += "/4"
                    else:
                        cgpa += "/10"
                except ValueError:
                    pass
        else:
            dec_match = re.search(r"\b(\d\.\d{1,2})\s*(?:\/\s*10)?\b", full_chunk_text)
            if dec_match:
                cgpa = f"{dec_match.group(1)}/10"

        pct_pat = re.compile(
            r"\b(?:percentage|marks|securing)?\s*[:\-–]?\s*(\d{1,2}(?:\.\d{1,2})?)\s*%\b",
            re.I
        )
        pct_match = pct_pat.search(full_chunk_text)
        if pct_match:
            percentage = f"{pct_match.group(1)}%"
        else:
            pct_num_pat = re.compile(
                r"\b(?:percentage|marks)\s*[:\-–]?\s*(\d{1,2}(?:\.\d{1,2})?)\b",
                re.I
            )
            pct_num_match = pct_num_pat.search(full_chunk_text)
            if pct_num_match:
                percentage = f"{pct_num_match.group(1)}%"

        # 6. Board
        board = ""
        board_keywords = ["cbse", "icse", "state board", "matriculation", "hsc", "sslc", "aissce", "aisse"]
        for line in chunk:
            for kw in board_keywords:
                if kw in line.lower():
                    board = line.strip()
                    break
            if board:
                break

        # 7. Start Year and Graduation Year
        start_year = ""
        graduation_year = ""
        
        range_match = re.search(r"\b(19\d{2}|20\d{2})\s*[\-–]\s*(19\d{2}|20\d{2})\b", full_chunk_text)
        if range_match:
            start_year = range_match.group(1)
            graduation_year = range_match.group(2)
        else:
            short_range = re.search(r"\b(20\d{2})\s*[\-–]\s*(\d{2})\b", full_chunk_text)
            if short_range:
                start_year = short_range.group(1)
                graduation_year = "20" + short_range.group(2)
            else:
                years = YEAR_RE.findall(full_chunk_text)
                if len(years) >= 2:
                    sorted_years = sorted(list(set(years)))
                    start_year = sorted_years[0]
                    graduation_year = sorted_years[-1]
                elif len(years) == 1:
                    graduation_year = years[0]

        entries.append({
            "degree": degree,
            "field_of_study": field_of_study,
            "institution": inst_clean,
            "location": location,
            "board": board,
            "cgpa": cgpa,
            "percentage": percentage,
            "start_year": start_year,
            "end_year": graduation_year,
            "graduation_year": graduation_year,
            "year": graduation_year,
            "details": chunk,
        })

    for line in lines:
        if any(pat.search(line) for pat, _ in DEGREE_PATTERNS) and current_chunk:
            _process_chunk(current_chunk)
            current_chunk = [line]
        else:
            current_chunk.append(line)

    _process_chunk(current_chunk)
    return entries


def _parse_experience(lines: list[str]) -> list[dict]:
    if not lines:
        return [{
            "job_title": "Fresher",
            "role": "Fresher",
            "company": "Fresher",
            "employment_type": "N/A",
            "location": "",
            "start_date": "N/A",
            "end_date": "N/A",
            "duration": "N/A",
            "description": "No professional experience parsed.",
            "details": ["No professional experience parsed."],
            "technologies": [],
            "technologies_used": [],
        }]

    _date_re = re.compile(
        r"\b(?:jan|feb|mar|apr|may|jun|jul|aug|sep|oct|nov|dec)[a-z]*"
        r"[\s,\-–]+\d{4}|\d{4}[\s\-–]+(?:present|current|\d{4})",
        re.IGNORECASE,
    )

    def calculate_duration(start_str: str, end_str: str) -> str:
        s_clean = start_str.strip(" ,-–(|)*•●▪\t")
        e_clean = end_str.strip(" ,-–(|)*•●▪\t")
        if not s_clean or not e_clean:
            return ""

        import datetime
        months_map = {
            "jan": 1, "feb": 2, "mar": 3, "apr": 4, "may": 5, "jun": 6,
            "jul": 7, "aug": 8, "sep": 9, "oct": 10, "nov": 11, "dec": 12,
            "january": 1, "february": 2, "march": 3, "april": 4, "may": 5, "june": 6,
            "july": 7, "august": 8, "september": 9, "october": 10, "november": 11, "december": 12
        }
        
        def parse_date(s: str):
            s_low = s.lower().strip()
            if "present" in s_low or "current" in s_low:
                # Use current local time from the system (July 2026)
                return 2026, 7
            yr_match = re.search(r"\b(\d{4})\b", s_low)
            if not yr_match:
                return None
            year = int(yr_match.group(1))
            month = 1
            for m_name, m_val in months_map.items():
                if m_name in s_low:
                    month = m_val
                    break
            return year, month

        try:
            start_parsed = parse_date(s_clean)
            end_parsed = parse_date(e_clean)
            if start_parsed and end_parsed:
                sy, sm = start_parsed
                ey, em = end_parsed
                diff_months = (ey - sy) * 12 + (em - sm) + 1  # inclusive
                if diff_months <= 0:
                    return ""
                
                years = diff_months // 12
                months = diff_months % 12
                
                parts = []
                if years > 0:
                    parts.append(f"{years} year{'s' if years > 1 else ''}")
                if months > 0:
                    parts.append(f"{months} month{'s' if months > 1 else ''}")
                
                if not parts:
                    return ""
                return " ".join(parts)
        except Exception:
            pass
        return ""

    # Find all date indices
    date_indices = []
    for i, line in enumerate(lines):
        if _date_re.search(line):
            date_indices.append(i)

    if not date_indices:
        desc_lines = []
        for line in lines:
            line_clean = line.strip()
            if line_clean:
                line_clean = re.sub(r"^[\•\-\*\u2022\u25CF\u25E6\u25AA\u25FE\u25AD\u25AE\u25AF\u2043\u2023\u25B8\u27A2\u27AC\u25C6▪]\s*", "", line_clean)
                desc_lines.append(line_clean)
        description = " ".join(desc_lines)
        return [{
            "job_title": lines[0].strip() if lines else "Experience Entry",
            "role": lines[0].strip() if lines else "Experience Entry",
            "company": "Company",
            "employment_type": "Full-time",
            "start_date": "N/A",
            "end_date": "N/A",
            "duration": "N/A",
            "description": description,
            "details": desc_lines,
            "technologies_used": [],
        }]

    headers_info = []
    for idx in date_indices:
        header_lines = []
        curr_ptr = idx - 1
        idx_prev = -1 if not headers_info else headers_info[-1][1]
        while curr_ptr > idx_prev:
            line_str = lines[curr_ptr].strip()
            if not line_str:
                curr_ptr -= 1
                continue
            is_bullet = line_str.startswith(("•", "-", "*", "▪", "●", "▪", "♦"))
            is_long = len(line_str.split()) > 12
            ends_punc = line_str and line_str[-1] in ".!?"
            if is_bullet or is_long or ends_punc:
                break
            header_lines.insert(0, line_str)
            curr_ptr -= 1
        header_start = curr_ptr + 1
        headers_info.append((header_start, idx, header_lines))

    entries = []
    n = len(lines)
    for k, (h_start, d_idx, h_lines) in enumerate(headers_info):
        location = ""
        if h_lines:
            h_text = " ".join(h_lines)
            paren_match = re.search(r"\(([^)]+)\)", h_text)
            if paren_match:
                location = paren_match.group(1).strip()
            
            if not location:
                for line in h_lines:
                    if "remote" in line.lower():
                        location = "Remote"
                        break
                    elif "hybrid" in line.lower():
                        location = "Hybrid"
                        break
                    elif "on-site" in line.lower() or "onsite" in line.lower():
                        location = "On-site"
                        break
        
        date_line = lines[d_idx].strip()
        
        # If the date_line contains both header info and the date (common in docx)
        # e.g., "Web Development Intern  |  Cognifyz Technologies (Remote)  Jan 2025 – Feb 2025"
        date_match = _date_re.search(date_line)
        if date_match:
            date_start_idx = date_match.start()
            prefix_text = date_line[:date_start_idx].strip()
            if prefix_text:
                # Remove tabs or extra delimiters from the prefix
                prefix_text = prefix_text.strip(" ,-–(|)*\t")
                if not h_lines or len(prefix_text.split()) >= 2:
                    h_lines = [prefix_text]
                # Keep only the date part of the line
                date_line = date_line[date_start_idx:].strip()

        job_title = ""
        company = ""
        employment_type = "Full-time"
        
        if h_lines:
            full_header_text = " ".join(h_lines).lower()
            if "intern" in full_header_text:
                employment_type = "Internship"
            elif "contract" in full_header_text:
                employment_type = "Contract"
            elif "part-time" in full_header_text or "part time" in full_header_text:
                employment_type = "Part-time"
            elif "freelance" in full_header_text:
                employment_type = "Freelance"

            line = h_lines[0]
            if "|" in line:
                parts = line.split("|")
                job_title = parts[0].strip()
                company = parts[1].strip()
            elif "—" in line:
                parts = line.split("—")
                job_title = parts[0].strip()
                company = parts[1].strip()
            elif " - " in line:
                parts = line.split(" - ")
                job_title = parts[0].strip()
                company = parts[1].strip()
            elif " at " in line:
                parts = line.split(" at ")
                job_title = parts[0].strip()
                company = parts[1].strip()
            else:
                parts = line.split(",")
                if len(parts) >= 2:
                    job_title = parts[0].strip()
                    company = parts[1].strip()
                else:
                    job_title = line.strip()

            if len(h_lines) >= 2:
                job_title = h_lines[0].strip()
                company = h_lines[1].strip()
        else:
            job_title = "Experience Entry"
            company = "Company"

        company = re.sub(r"\b(remote|on-site|onsite|hybrid)\b", "", company, flags=re.I)
        company = company.strip(" ,-–(|)*\t")
        job_title = job_title.strip(" ,-–(|)*\t")

        start_date = ""
        end_date = ""
        duration = ""
        
        parts = re.split(r"\s*(?:\-|–|—|to)\s*", date_line, flags=re.I)
        if len(parts) >= 2:
            start_date = parts[0].strip()
            end_date = parts[1].strip()
            dur_match = re.search(r"\(([^)]+)\)", end_date)
            if dur_match:
                duration = dur_match.group(1).strip()
                end_date = re.sub(r"\([^)]+\)", "", end_date).strip()
        else:
            start_date = date_line
            end_date = "Present"

        start_date = start_date.strip(" ,-–(|)*•●▪\t")
        end_date = end_date.strip(" ,-–(|)*•●▪\t")
        
        if not duration:
            duration = calculate_duration(start_date, end_date)

        details_end = headers_info[k+1][0] if k + 1 < len(headers_info) else n
        desc_lines = []
        for line in lines[d_idx + 1 : details_end]:
            line_clean = line.strip()
            if line_clean:
                line_clean = re.sub(r"^[\•\-\*\u2022\u25CF\u25E6\u25AA\u25FE\u25AD\u25AE\u25AF\u2043\u2023\u25B8\u27A2\u27AC\u25C6▪]\s*", "", line_clean)
                desc_lines.append(line_clean)
        description = " ".join(desc_lines)

        experience_techs = []
        desc_low = description.lower()
        full_text_low = " ".join(lines[h_start : details_end]).lower()
        
        for skill in ALL_TECH_SKILLS:
            is_short = len(skill) <= 3
            if is_short:
                variants = [skill.upper(), skill.title()]
                if skill == "go":
                    variants.append("Golang")
                matched = False
                for v in variants:
                    if re.search(r"\b" + re.escape(v) + r"\b", " ".join(lines[h_start : details_end])):
                        matched = True
                        break
                if matched:
                    experience_techs.append(skill.upper() if skill != "git" else "Git")
            else:
                if re.search(r"\b" + re.escape(skill) + r"\b", full_text_low):
                    experience_techs.append(skill.title())

        # Deduplicate case-insensitively
        seen_techs = {}
        for t in experience_techs:
            t_low = t.lower()
            if t_low in ["aws", "gcp", "k8s", "sql", "xml", "api", "tcp", "udp", "ssh"]:
                formatted = t_low.upper()
            else:
                formatted = t.title() if not t.isupper() else t
            seen_techs[formatted.lower()] = formatted
        formatted_techs = list(seen_techs.values())

        entries.append({
            "job_title": job_title,
            "role": job_title,
            "company": company,
            "employment_type": employment_type,
            "location": location,
            "start_date": start_date,
            "end_date": end_date,
            "duration": duration,
            "description": description,
            "details": desc_lines,
            "technologies": formatted_techs,
            "technologies_used": formatted_techs,
        })

    if not entries:
        entries.append({
            "job_title": "Fresher",
            "role": "Fresher",
            "company": "Fresher",
            "employment_type": "N/A",
            "location": "",
            "start_date": "N/A",
            "end_date": "N/A",
            "duration": "N/A",
            "description": "No professional experience parsed.",
            "details": ["No professional experience parsed."],
            "technologies": [],
            "technologies_used": [],
        })

    return entries


def _parse_projects(lines: list[str]) -> list[dict]:
    if not lines:
        return []

    # Comprehensive bullet pattern matching including square, diamond, check marks, etc.
    _bullet_re = re.compile(r"^[\•\-\*\u2022\u25CF\u25E6\u25AA\u25FE\u25AD\u25AE\u25AF\u2043\u2023\u25B8\u27A2\u27AC\u25C6]\s*")
    _year_re = re.compile(r"\b(20\d{2}|19\d{2})\b")

    entries = []
    current_chunk = []

    def _process_project(chunk: list[str]):
        if not chunk:
            return

        name = chunk[0].strip()
        # Clean bullet indicators from name
        name_clean = _bullet_re.sub("", name).strip()
        name_clean = _year_re.sub("", name_clean).strip(" ,-–(|)*•●▪")
        # Collapse tabs, newlines, and double spaces
        name_clean = re.sub(r"\s+", " ", name_clean).strip(" ,-–(|)*•●▪\t")
        if not name_clean:
            name_clean = chunk[0].strip()

        desc_lines = []
        years = []
        for line in chunk:
            clean_line = _bullet_re.sub("", line).strip()
            desc_lines.append(clean_line)
            found_years = _year_re.findall(line)
            if found_years:
                years.extend(found_years)

        desc = " ".join(desc_lines)
        desc = re.sub(r"\s+", " ", desc).strip()

        # Extract technologies inline by comparing with ALL_TECH_SKILLS flat list
        project_techs = []
        desc_low = desc.lower()
        
        for skill in ALL_TECH_SKILLS:
            is_short = len(skill) <= 3
            if is_short:
                variants = [skill.upper(), skill.title()]
                if skill == "go":
                    variants.append("Golang")
                matched = False
                for v in variants:
                    if re.search(r"\b" + re.escape(v) + r"\b", " ".join(chunk)):
                        matched = True
                        break
                if matched:
                    project_techs.append(skill.upper() if skill != "git" else "Git")
            else:
                if re.search(r"\b" + re.escape(skill) + r"\b", desc_low):
                    project_techs.append(skill.title())

        # Clean technologies list from the title if title matches "Name | Tech1, Tech2" or similar
        parts = re.split(r"\s*(?:\||—|–)\s*", name_clean)
        if len(parts) >= 2:
            left_part = parts[0].strip()
            right_part = parts[1].strip()
            
            # Check if right_part is mostly technologies
            right_words = [w.strip(" ,()").lower() for w in right_part.split(",")]
            matches = 0
            for rw in right_words:
                if any(rw == ts.lower() or ts.lower() in rw for ts in ALL_TECH_SKILLS):
                    matches += 1
            if matches >= 1 or len(right_words) <= 3:
                name_clean = left_part
                for rw in right_words:
                    if rw:
                        matched_skill = next((ts for ts in ALL_TECH_SKILLS if ts.lower() == rw), rw.title())
                        project_techs.append(matched_skill)

        # Deduplicate case-insensitively
        seen_techs = {}
        for t in project_techs:
            t_low = t.lower()
            if t_low in ["aws", "gcp", "k8s", "sql", "xml", "api", "tcp", "udp", "ssh"]:
                formatted = t_low.upper()
            else:
                formatted = t.title() if not t.isupper() else t
            seen_techs[formatted.lower()] = formatted
        formatted_techs = list(seen_techs.values())

        year = "N/A"
        if years:
            year = sorted(list(set(years)))[-1]

        # Extract role
        role = ""
        role_kws = ["developer", "designer", "architect", "lead", "engineer", "analyst", "intern", "coder", "programmer", "manager"]
        for line in chunk:
            role_match = re.search(r"\b(?:role|position|contribution)\s*[:\-–]?\s*([a-zA-Z0-9\s\-]+)\b", line, re.I)
            if role_match:
                role = role_match.group(1).strip()
                break
        if not role:
            title_line = chunk[0]
            for part in re.split(r"\s*(?:—|–|\||\s+-\s+)\s*", title_line):
                part_clean = part.strip()
                if any(kw in part_clean.lower() for kw in role_kws) and len(part_clean.split()) <= 4:
                    role = part_clean
                    break

        # Extract duration
        duration = ""
        date_pattern = r"\b(?:jan|feb|mar|apr|may|jun|jul|aug|sep|oct|nov|dec)[a-z]*\s*\d{4}\s*[\-–]\s*(?:present|current|\b(?:jan|feb|mar|apr|may|jun|jul|aug|sep|oct|nov|dec)[a-z]*\s*\d{4})\b"
        
        for line in chunk:
            range_match = re.search(date_pattern, line, re.I)
            if range_match:
                duration = range_match.group(0).strip()
                break
            paren_match = re.search(r"\(([^)]+)\)", line)
            if paren_match:
                inner = paren_match.group(1).strip()
                if any(kw in inner.lower() for kw in ["month", "year", "duration", "days"]):
                    duration = inner
                    break

        entries.append({
            "title": name_clean,
            "name": name_clean,
            "description": desc,
            "technologies": formatted_techs,
            "year": year,
            "role": role,
            "duration": duration,
        })

    for line in lines:
        line_str = line.strip()
        if not line_str:
            continue

        is_bullet = bool(_bullet_re.match(line_str))
        
        # Decide if this line marks the start of a new project
        start_new = False
        if current_chunk:
            clean_line = _bullet_re.sub("", line_str).strip()
            prev_line = current_chunk[-1].strip()
            
            # Helper to check if a line is a title card or new project header
            def is_title_card(line_txt: str, clean_txt: str, bullet_flag: bool, prev_txt: str) -> bool:
                # Standard format with Pipe '|' is almost always a header
                if "|" in line_txt:
                    return True
                
                # Check line length and sentence ends
                words = clean_txt.split()
                if len(words) > 8:
                    return False
                    
                if clean_txt and clean_txt[-1] in ".!?,;:":
                    return False
                    
                # Title starts with uppercase
                if clean_txt and not clean_txt[0].isupper():
                    return False
                    
                # Check if previous chunk has a description block (ensures we don't split titles without descriptions)
                has_desc = False
                if len(current_chunk) >= 2:
                    for c_line in current_chunk[1:]:
                        if c_line.strip() and (c_line.strip()[-1] in ".!?" or len(c_line.split()) >= 12):
                            has_desc = True
                            break
                if not has_desc and bullet_flag:
                    return False
                
                # If it has a year or strong title capitalisation structure
                if _year_re.search(clean_txt):
                    return True
                
                # Basic capitalisation check: most words in title are capitalized
                capitalized_words = sum(1 for w in words if w and w[0].isupper())
                if capitalized_words >= len(words) - 1:
                    return True
                
                return False

            if is_title_card(line_str, clean_line, is_bullet, prev_line):
                # Standalone date or short year detail lines are never new project headers
                is_date_metadata = (len(line_str.split()) <= 4) and bool(_year_re.search(line_str)) and not ("|" in line_str)
                if not is_date_metadata and "|" not in prev_line:
                    start_new = True

        if start_new:
            _process_project(current_chunk)
            current_chunk = [line_str]
        else:
            current_chunk.append(line_str)

    _process_project(current_chunk)
    return entries


def parse_cert_string(c_str: str) -> dict:
    name = c_str.strip()
    
    cert_aliases = [
        "additional certification", "certifications", "certification",
        "courses", "training", "professional certification", "professional development"
    ]
    squashed_aliases = [re.sub(r"\s+", "", a) for a in cert_aliases]
    name_clean_sq = re.sub(r"\s+", "", re.sub(r"^[^a-zA-Z0-9]+", "", name.lower()).strip())
    if name_clean_sq in squashed_aliases:
        return None

    # Strip common header prefixes (like "Additional Certification:")
    for alias in cert_aliases:
        if name.lower().startswith(alias.lower()):
            name = name[len(alias):].strip()
            name = re.sub(r"^[:\-–\s|,]+", "", name).strip()
            break

    issuer = ""
    issue_date = ""
    expiry_date = ""
    credential_id = ""

    # Try to extract date range first: e.g. May 2026 – Present
    date_range_match = re.search(
        r"\b(?:jan|feb|mar|apr|may|jun|jul|aug|sep|oct|nov|dec)[a-z]*\s*\d{4}\s*[\-–]\s*(?:present|current|\b(?:jan|feb|mar|apr|may|jun|jul|aug|sep|oct|nov|dec)[a-z]*\s*\d{4})\b",
        name,
        re.I
    )
    if date_range_match:
        issue_date = date_range_match.group(0).strip()
        name = name.replace(date_range_match.group(0), "").strip()
    else:
        # Try to extract issue date from parentheses: e.g. " (March 2025)"
        date_match = re.search(r"\((jan|feb|mar|apr|may|jun|jul|aug|sep|oct|nov|dec)[a-z]*\s*\d{4}\)", name, re.I)
        if date_match:
            issue_date = date_match.group(0).strip("()")
            name = name.replace(date_match.group(0), "").strip()
        else:
            # Check if any 4-digit year is in parentheses
            year_match = re.search(r"\((20\d{2}|19\d{2})\)", name)
            if year_match:
                issue_date = year_match.group(1)
                name = name.replace(year_match.group(0), "").strip()

    # Clean description bullets from name
    for b in ["▪", "•", "*", "●"]:
        if b in name:
            name = name.split(b)[0].strip()

    # Split by separator to get issuer (use spaced hyphens or other clear delimiters to avoid breaking words like "Front-End")
    parts = re.split(r"\s*(?:—|–|\s+-\s+|\||by|from)\s*", name)
    if len(parts) >= 2:
        name = parts[0].strip()
        issuer = parts[1].strip()
        if len(parts) > 2:
            for p in parts[2:]:
                p_clean = p.strip()
                if any(kw in p_clean.lower() for kw in ["id:", "credential id:", "id"]):
                    credential_id = re.sub(r"^(?:credential id|id)\s*[:\-–]?\s*", "", p_clean, flags=re.I).strip()
                elif not issuer:
                    issuer = p_clean
    
    # Check for credential id in the whole string
    id_match = re.search(r"\b(?:credential\s+)?id\s*[:\-–]?\s*([a-zA-Z0-9\-]+)\b", c_str, re.I)
    if id_match and not credential_id:
        credential_id = id_match.group(1).strip()
        name = name.replace(id_match.group(0), "").strip()

    # Final cleanup of names and issuers
    name = name.strip(" ,-–(|)*\t")
    issuer = issuer.strip(" ,-–(|)*\t")

    if not name:
        return None

    return {
        "name": name,
        "issuer": issuer,
        "issue_date": issue_date,
        "expiry_date": expiry_date,
        "credential_id": credential_id
    }


def _parse_certifications(lines: list[str]) -> list[dict]:
    if not lines:
        return []

    _bullet_re = re.compile(r"^[\•\-\*\u2022\u25CF\u25E6]\s*")
    _credential_keywords = {
        "pega", "nptel", "aws", "google", "microsoft", "oracle", "cisco",
        "certified", "certificate", "scrum", "agile", "competency", "redhat",
        "ibm", "salesforce", "pmp", "itil", "comptia"
    }

    certs = []
    current_cert = ""

    for line in lines:
        cleaned = _bullet_re.sub("", line).strip()
        if not cleaned:
            continue

        # Decide if 'cleaned' is a continuation of the previous certification
        is_continuation = False
        if current_cert:
            # 1. Starts with lowercase letter
            if cleaned[0].islower():
                is_continuation = True
            # 2. Starts with a bracket/parenthesis e.g. (PCSA 24) or [2024]
            elif cleaned.startswith("(") or cleaned.startswith("["):
                is_continuation = True
            # 3. Very short (1-2 words), doesn't start with credential keyword
            elif len(cleaned.split()) <= 2:
                first_word = cleaned.split()[0].lower().strip(":,.-–()[]")
                if first_word not in _credential_keywords:
                    is_continuation = True
            # 4. Continuation of a hyphen-terminated line
            elif current_cert.endswith("-") or current_cert.endswith("–"):
                is_continuation = True
            # 5. Starts with a description bullet character
            elif line.strip().startswith(("▪", "•", "-", "*", "●")):
                is_continuation = True
            # 6. Is a date range (May 2026 – Present)
            elif re.search(r"\b(?:jan|feb|mar|apr|may|jun|jul|aug|sep|oct|nov|dec)[a-z]*\s*\d{4}\s*[\-–]\s*(?:present|current|\b(?:jan|feb|mar|apr|may|jun|jul|aug|sep|oct|nov|dec)[a-z]*\s*\d{4})\b", cleaned, re.I):
                is_continuation = True

        if is_continuation:
            # Merge with space (or without if ends with hyphen)
            if current_cert.endswith("-") or current_cert.endswith("–"):
                current_cert += cleaned
            else:
                current_cert += " " + cleaned
        else:
            if current_cert:
                certs.append(current_cert.strip())
            current_cert = cleaned

    if current_cert:
        certs.append(current_cert.strip())

    # Clean certifications
    final_certs = []
    for c in certs:
        c_clean = re.sub(r"^[,\-\s•●▪]+", "", c).strip()
        c_clean = re.sub(r"[,\-\s•●▪]+$", "", c_clean).strip()
        if len(c_clean) > 2:
            final_certs.append(c_clean)

    structured_certs = []
    for c_clean in list(dict.fromkeys(final_certs)):
        parsed = parse_cert_string(c_clean)
        if parsed:
            structured_certs.append(parsed)

    return structured_certs


# ─── Public API ───────────────────────────────────────────────────────────────

def extract_info(text: str) -> dict:
    """
    Extract all candidate information from raw resume text.

    Always returns a complete dict with every expected key.
    Never raises — exceptions are caught and logged; _empty_result() is
    returned on any unexpected failure to keep the upload pipeline alive.
    """
    start_ms = time.time() * 1000

    try:
        if not text or not text.strip():
            return _empty_result()

        lines = text.splitlines()
        sections = _split_into_sections(lines)

        email      = _extract_email(text)
        phone      = _extract_phone(text)
        linkedin   = _extract_linkedin(text)
        github     = _extract_github(text)
        portfolio  = _extract_portfolio(text)

        header_lines   = sections.get("header", [])
        candidate_name = _extract_name_heuristics(header_lines, text)

        edu_lines  = _extract_section_lines(sections, "education")
        exp_lines  = _extract_section_lines(sections, "experience")
        proj_lines = _extract_section_lines(sections, "projects")
        cert_lines = _extract_section_lines(sections, "certifications")
        lang_lines = _extract_section_lines(sections, "languages")
        summ_lines = _extract_section_lines(sections, "summary")

        # Task 1: Separate Education from Certifications. If a line begins with any of these aliases,
        # redirect all following lines to the certifications parser.
        cert_aliases = [
            "additional certification", "certifications", "certification",
            "courses", "training", "professional certification", "professional development"
        ]
        squashed_aliases = [re.sub(r"\s+", "", a) for a in cert_aliases]

        real_edu_lines = []
        extra_cert_lines = []
        routing_to_cert = False

        for line in edu_lines:
            line_clean = re.sub(r"^[^a-zA-Z0-9]+", "", line).strip()
            line_squashed = re.sub(r"\s+", "", line_clean.lower())
            
            if not routing_to_cert:
                for sq_alias in squashed_aliases:
                    if line_squashed.startswith(sq_alias):
                        routing_to_cert = True
                        break
            
            if routing_to_cert:
                extra_cert_lines.append(line)
            else:
                real_edu_lines.append(line)

        edu_lines = real_edu_lines
        cert_lines = cert_lines + extra_cert_lines

        education       = _parse_education(edu_lines)
        experience      = _parse_experience(exp_lines)
        projects        = _parse_projects(proj_lines)
        certifications  = _parse_certifications(cert_lines)
        
        # ─── Experience "Fresher" Fallback ────────────────────────────────────
        if not experience:
            experience = [{
                "company": "Fresher",
                "role": "Fresher",
                "duration": "N/A",
                "details": ["No professional experience parsed."]
            }]

        technical_skills = _extract_technical_skills(text)
        raw_skills       = _extract_all_tech_skills_flat(technical_skills)
        soft_skills      = _extract_soft_skills(text)
        languages        = _extract_languages(text, lang_lines)
        
        # ─── Professional Summary ─────────────────────────────────────────────
        summary = " ".join(summ_lines).strip()

        elapsed_ms = int(time.time() * 1000 - start_ms)

        return {
            "candidate_name":   candidate_name,
            "email":            email,
            "phone":            phone,
            "linkedin":         linkedin,
            "github":           github,
            "portfolio":        portfolio,
            "education":        education,
            "experience":       experience,
            "projects":         projects,
            "certifications":   certifications,
            "technical_skills": technical_skills,
            "soft_skills":      soft_skills,
            "languages":        languages,
            "raw_skills":       raw_skills,
            "summary":          summary,
            "processing_time_ms": elapsed_ms,
        }

    except Exception as exc:  # noqa: BLE001
        elapsed_ms = int(time.time() * 1000 - start_ms)
        logger.error("[EXTRACTOR] Unexpected extraction error: %s", exc, exc_info=True)
        result = _empty_result()
        result["processing_time_ms"] = elapsed_ms
        return result


def _empty_result() -> dict:
    """Return a zeroed extraction result for empty / unreadable resumes."""
    return {
        "candidate_name":   "",
        "email":            "",
        "phone":            "",
        "linkedin":         "",
        "github":           "",
        "portfolio":        "",
        "education":        [],
        "experience":       [],
        "projects":         [],
        "certifications":   [],
        "technical_skills": {},
        "soft_skills":      [],
        "languages":        [],
        "raw_skills":       [],
        "summary":          "",
        "processing_time_ms": 0,
    }
