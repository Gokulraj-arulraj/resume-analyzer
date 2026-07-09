import os
import requests
from dotenv import load_dotenv
load_dotenv()

def main():
    key = os.getenv("GEMINI_API_KEY")
    if not key:
        print("GEMINI_API_KEY not found in env!")
        return
    url = f"https://generativelanguage.googleapis.com/v1beta/models/gemini-1.5-flash:generateContent?key={key}"
    print(f"Direct URL request to: {url[:80]}...")
    payload = {
        "contents": [{
            "parts":[{"text": "Hello"}]
        }]
    }
    try:
        r = requests.post(url, json=payload, headers={"Content-Type": "application/json"})
        print("Status Code:", r.status_code)
        print("Response headers:", r.headers)
        print("Response Content:")
        print(r.text)
    except Exception as e:
        print("Request failed:", e)

if __name__ == "__main__":
    main()
