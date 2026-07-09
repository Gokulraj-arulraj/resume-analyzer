import requests
import sys
from database import resumes_col

def main():
    resume = resumes_col.find_one()
    if not resume:
        print("No resume found in MongoDB resumes collection. Please upload a resume first.")
        sys.exit(1)
    
    resume_id = resume["resume_id"]
    print(f"Testing AI Resume Analysis for resume_id = '{resume_id}'")
    
    url = f"http://localhost:5000/analyze/{resume_id}"
    print(f"Calling POST {url} (caches analysis)")
    try:
        r = requests.post(url)
        print(f"Status Code: {r.status_code}")
        print("Response JSON:")
        import json
        print(json.dumps(r.json(), indent=2))
        
        # Test recalculation
        recalc_url = f"http://localhost:5000/analyze/recalculate/{resume_id}"
        print(f"\nCalling POST {recalc_url} (forces recalculation)")
        r2 = requests.post(recalc_url)
        print(f"Recalc Status Code: {r2.status_code}")
        print("Recalc Response Preview:")
        print(json.dumps(r2.json(), indent=2)[:500] + "...")
        
    except Exception as e:
        print(f"Network error or request failed: {e}")

if __name__ == "__main__":
    main()
