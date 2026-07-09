import sys
sys.path.insert(0, ".")
from services.parser_service import extract_text
from services.extractor_service import _split_into_sections

resumes = [
    "Simple Professional CV Resume.pdf",
    "Gokulraj.pdf",
    "Gokulraj.docx",
    "Kailasanathan_Resume_Final.pdf",
    "Kailasanathan_Resume.docx",
]
base_dir = r"C:\Users\lenovo\Downloads"

with open("edu_print.txt", "w", encoding="utf-8") as f:
    for filename in resumes:
        filepath = base_dir + "\\" + filename
        import os
        if not os.path.exists(filepath):
            continue
        ext = filename.split(".")[-1]
        parsed = extract_text(filepath, ext)
        sections = _split_into_sections(parsed["text"].splitlines())
        f.write(f"\n========================================\nFILE: {filename}\n========================================\n")
        f.write("EDUCATION LINES:\n")
        for line in sections.get("education", []):
            f.write(line + "\n")
        f.write("CERTIFICATIONS LINES:\n")
        for line in sections.get("certifications", []):
            f.write(line + "\n")
print("Done")
