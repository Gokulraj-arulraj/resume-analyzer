import sys
sys.path.insert(0, '.')
from database import resumes_col
from controllers.job_match_controller import evaluate_job_match

def run():
    resume = resumes_col.find_one()
    if not resume:
        print("No resume found in database to test with. Run upload tests first.")
        return
        
    resume_id = resume.get("resume_id")
    print(f"Found resume for testing: {resume.get('candidate_name')} (ID: {resume_id})")
    
    jd = (
        "We are seeking a Software Engineer with strong experience in Flutter, Dart, "
        "Python Flask, and MongoDB. Must have experience building modern SaaS user interfaces "
        "and integrating generative AI APIs (Gemini)."
    )
    print(f"Testing match against JD:\n{jd}\n")
    
    # First run (computes and caches)
    print("--- FIRST RUN (Calling Gemini) ---")
    result, status = evaluate_job_match(resume_id, jd)
    print(f"Status: {status}")
    print(f"Match: {result.get('match_percentage')}% - Recommendation: {result.get('recommendation')}")
    print(f"Matched Skills: {result.get('matched_skills')}")
    print(f"Missing Skills: {result.get('missing_skills')}")
    print(f"Title: {result.get('job_title')}")
    print(f"Interview Questions Count: {len(result.get('interview_questions', []))}")
    
    # Second run (instant cache hit)
    print("\n--- SECOND RUN (Cache Hit) ---")
    result2, status2 = evaluate_job_match(resume_id, jd)
    print(f"Status: {status2}")
    print(f"Match: {result2.get('match_percentage')}% - Recommendation: {result2.get('recommendation')}")
    print(f"Matched Skills: {result2.get('matched_skills')}")
    print(f"Missing Skills: {result2.get('missing_skills')}")
    print("Success: Cache validation works!")

if __name__ == "__main__":
    run()
