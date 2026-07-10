import requests
import pymongo
from os import environ
from dotenv import load_dotenv

load_dotenv()

BASE_URL = "http://127.0.0.1:5000"

# Check Database
mongo_uri = environ.get("MONGO_URI", "mongodb://localhost:27017/resume_analyzer")
db_client = pymongo.MongoClient(mongo_uri)
db = db_client.get_default_database()

print("Resumes count in MongoDB:", db["resumes"].count_documents({}))
print("Job roles count before test:", db["job_roles"].count_documents({}))

# Clean up any leftover test roles to ensure test idempotency
db["job_roles"].delete_many({"job_title": {"$in": ["Senior Flutter Developer", "Principal React Developer", "Lead Python Developer"]}})

# Test Payload 1
role_1 = {
    "job_title": "Senior Flutter Developer",
    "required_skills": ["Flutter", "Dart", "REST API"],
    "preferred_skills": ["Firebase", "CI/CD"]
}

# Test Payload 2
role_2 = {
    "job_title": "Principal React Developer",
    "required_skills": ["React", "Typescript", "Redux"],
    "preferred_skills": ["NextJS", "Tailwind"]
}

# 1. Create multiple job roles (POST /api/roles/)
print("\n--- Test 1: Creating Multiple Job Roles ---")
res1 = requests.post(f"{BASE_URL}/api/roles/", json=role_1)
print("Create Role 1 Status Code:", res1.status_code)
data1 = res1.json()
print("Response 1:", data1)
assert res1.status_code == 201
assert "role" in data1
role1_id = data1["role"]["role_id"]

res2 = requests.post(f"{BASE_URL}/api/roles/", json=role_2)
print("Create Role 2 Status Code:", res2.status_code)
data2 = res2.json()
print("Response 2:", data2)
assert res2.status_code == 201
assert "role" in data2
role2_id = data2["role"]["role_id"]

# Test Duplicate validation (should return 409)
print("\n--- Test 1.1: Duplicate Job Role Validation ---")
dup_role = {
    "job_title": "  senior flutter  DEVELOPER  ",
    "required_skills": ["Dart"]
}
res_dup = requests.post(f"{BASE_URL}/api/roles/", json=dup_role)
print("Duplicate create status code:", res_dup.status_code)
print("Duplicate response:", res_dup.json())
assert res_dup.status_code == 409
assert res_dup.json().get("message") == "Job role already exists."

# Test Empty Skills Validation (should return 400)
print("\n--- Test 1.2: Empty Required Skills Validation ---")
empty_skills_role = {
    "job_title": "Backend Rust Developer",
    "required_skills": []
}
res_empty = requests.post(f"{BASE_URL}/api/roles/", json=empty_skills_role)
print("Empty skills create status code:", res_empty.status_code)
print("Empty skills response:", res_empty.json())
assert res_empty.status_code == 400
assert "Required Skill" in res_empty.json().get("error", "")

# 2. Update job role (PUT /api/roles/<id>)
print("\n--- Test 2: Updating Job Role ---")
updated_role_data = {
    "job_title": "Lead Python Developer",
    "required_skills": ["Python", "Django", "Postgres"],
    "preferred_skills": ["Docker", "Kubernetes"]
}
res_update = requests.put(f"{BASE_URL}/api/roles/{role1_id}", json=updated_role_data)
print("Update Role Status Code:", res_update.status_code)
print("Update Response:", res_update.json())
assert res_update.status_code == 200
assert res_update.json()["role"]["job_title"] == "Lead Python Developer"

# Test Duplicate validation on Edit (should return 409)
print("\n--- Test 2.1: Duplicate Validation on Edit ---")
dup_edit_data = {
    "job_title": "Principal React Developer",  # This already exists as role_2
    "required_skills": ["Python"]
}
res_dup_edit = requests.put(f"{BASE_URL}/api/roles/{role1_id}", json=dup_edit_data)
print("Duplicate edit status code:", res_dup_edit.status_code)
print("Duplicate edit response:", res_dup_edit.json())
assert res_dup_edit.status_code == 409
assert res_dup_edit.json().get("message") == "Job role already exists."

# 3. Clean up (DELETE /api/roles/<role_id>)
print("\n--- Test 3: Deleting Job Roles ---")
res_del1 = requests.delete(f"{BASE_URL}/api/roles/{role1_id}")
print("Delete Role 1 Status Code:", res_del1.status_code)
assert res_del1.status_code == 200

res_del2 = requests.delete(f"{BASE_URL}/api/roles/{role2_id}")
print("Delete Role 2 Status Code:", res_del2.status_code)
assert res_del2.status_code == 200

print("\n--- ALL JOB ROLES E2E TESTS PASSED ---")
