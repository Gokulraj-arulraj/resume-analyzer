import os
import requests
from dotenv import load_dotenv
load_dotenv()

def check_model(model_name):
    key = os.getenv("GEMINI_API_KEY")
    url = f"https://generativelanguage.googleapis.com/v1beta/models/{model_name}:generateContent?key={key}"
    payload = {
        "contents": [{"parts": [{"text": "hello"}]}]
    }
    try:
        r = requests.post(url, json=payload)
        print(f"Model: {model_name} -> HTTP {r.status_code}")
        print("Response:", r.text)
        print("---")
    except Exception as e:
        print(f"Model: {model_name} failed:", e)

def main():
    models = [
        "gemini-1.5-flash",
        "gemini-1.5-pro",
        "gemini-pro",
        "gemini-1.0-pro",
        "text-bison-001"
    ]
    for m in models:
        check_model(m)

if __name__ == "__main__":
    main()
