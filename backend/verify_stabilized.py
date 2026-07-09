import sys
import os
import json
import re

sys.path.insert(0, ".")
from services.parser_service import extract_text
from services.extractor_service import extract_info

resumes = [
    "Simple Professional CV Resume.pdf",
    "Gokulraj.pdf",
    "Gokulraj.docx",
    "Kailasanathan_Resume_Final.pdf",
    "Kailasanathan_Resume.docx",
]
base_dir = r"C:\Users\lenovo\Downloads"

out_lines = []

def log(msg):
    print(msg)
    out_lines.append(msg)

for filename in resumes:
    filepath = os.path.join(base_dir, filename)
    if not os.path.exists(filepath):
        log(f"Skipping missing file: {filename}")
        continue
    
    log(f"============================================================")
    log(f"FILE: {filename}")
    log(f"============================================================")
    
    ext = filename.split(".")[-1]
    parsed_text = extract_text(filepath, ext)["text"]
    
    # Extract info
    extracted = extract_info(parsed_text)
    
    log(f"Candidate Name: '{extracted.get('candidate_name')}'")
    log(f"Phone:          '{extracted.get('phone')}'")
    
    log("\nEDUCATION:")
    for i, edu in enumerate(extracted.get("education", [])):
        log(f"  Entry {i}:")
        log(f"    Degree:         '{edu.get('degree')}'")
        log(f"    Field of Study: '{edu.get('field_of_study')}'")
        log(f"    Institution:    '{edu.get('institution')}'")
        log(f"    Location:       '{edu.get('location')}'")
        log(f"    Board:          '{edu.get('board')}'")
        log(f"    CGPA:           '{edu.get('cgpa')}'")
        log(f"    Percentage:     '{edu.get('percentage')}'")
        log(f"    Start Year:     '{edu.get('start_year')}'")
        log(f"    End Year:       '{edu.get('end_year')}'")
        
    log("\nEXPERIENCE:")
    for i, exp in enumerate(extracted.get("experience", [])):
        log(f"  Entry {i}:")
        log(f"    Job Title:       '{exp.get('job_title')}'")
        log(f"    Company:         '{exp.get('company')}'")
        log(f"    Employment Type: '{exp.get('employment_type')}'")
        log(f"    Location:        '{exp.get('location')}'")
        log(f"    Start Date:      '{exp.get('start_date')}'")
        log(f"    End Date:        '{exp.get('end_date')}'")
        log(f"    Duration:        '{exp.get('duration')}'")
        log(f"    Techs:           {exp.get('technologies')}")
        
    log("\nPROJECTS:")
    for i, proj in enumerate(extracted.get("projects", [])):
        log(f"  Entry {i}:")
        log(f"    Title:           '{proj.get('title')}'")
        log(f"    Year:            '{proj.get('year')}'")
        log(f"    Techs:           {proj.get('technologies')}")
        
    log("\nCERTIFICATIONS:")
    for i, cert in enumerate(extracted.get("certifications", [])):
        log(f"  Entry {i}:")
        log(f"    Name:            '{cert.get('name')}'")
        log(f"    Issuer:          '{cert.get('issuer')}'")
        log(f"    Issue Date:      '{cert.get('issue_date')}'")
        log(f"    Expiry Date:     '{cert.get('expiry_date')}'")
        log(f"    Credential ID:   '{cert.get('credential_id')}'")
    log("\n\n")

with open("status_verification.txt", "w", encoding="utf-8") as f:
    f.write("\n".join(out_lines))

print("Results written to status_verification.txt")
