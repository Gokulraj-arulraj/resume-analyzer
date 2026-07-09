import requests
import pymongo
from os import environ
from dotenv import load_dotenv

load_dotenv()

mongo_uri = environ.get("MONGO_URI", "mongodb://localhost:27017/resume_analyzer")
client = pymongo.MongoClient(mongo_uri)
db = client.get_default_database()

# Find a resume in the db
resume = db["resumes"].find_one({"status": "parsed"})
if not resume:
    print("No parsed resume found in the collection. Please upload a resume first.")
    exit(1)

resume_id = resume["resume_id"]
candidate_name = resume.get("candidate_name", "Unknown")
print(f"Testing AI Resume Analysis E2E for Candidate: {candidate_name} (ID: {resume_id})")

# Test 1: Generate or Get Cache
api_url = f"http://127.0.0.1:5000/analyze/{resume_id}"
print(f"Calling endpoint (caching enabled): POST {api_url}")
response = requests.post(api_url)
print(f"Response status code: {response.status_code}")
data = response.json()
print("Response payload:")
print(data)

assert response.status_code == 200, f"Expected 200, got {response.status_code}"
assert "ai_analysis" in data, "Response body should contain 'ai_analysis'"
ai_analysis = data["ai_analysis"]
for field in ["overall_score", "ats_score", "strengths", "weaknesses", "missing_skills", "recommended_roles", "experience_level", "technical_level", "communication_level", "summary"]:
    assert field in ai_analysis, f"Expected '{field}' in ai_analysis payload"

print("\n--- Test 1 Passed! ---")

# Test 2: Recalculate (Force fresh run)
recalc_url = f"http://127.0.0.1:5000/analyze/recalculate/{resume_id}"
print(f"\nCalling endpoint (force recalculate): POST {recalc_url}")
recalc_response = requests.post(recalc_url)
print(f"Response status code: {recalc_response.status_code}")
recalc_data = recalc_response.json()
print("Response payload:")
print(recalc_data)

assert recalc_response.status_code == 200, f"Expected 200, got {recalc_response.status_code}"
assert "ai_analysis" in recalc_data, "Response body should contain 'ai_analysis'"

print("\n--- Test 2 Passed! End-To-End API validation successful! ---")
