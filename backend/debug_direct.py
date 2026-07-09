import os
from dotenv import load_dotenv
load_dotenv()

import google.generativeai as genai
import traceback

def main():
    key = os.getenv("GEMINI_API_KEY")
    if not key:
        print("GEMINI_API_KEY not found in env!")
        return
    print("Found API Key:", key[:8] + "...")
    genai.configure(api_key=key)
    
    test_models = [
        "gemini-1.5-flash",
        "models/gemini-1.5-flash",
        "gemini-pro",
        "models/gemini-pro",
        "gemini-1.5-pro",
        "models/gemini-1.5-pro"
    ]
    
    for mname in test_models:
        print(f"--- Testing model name: '{mname}' ---")
        try:
            model = genai.GenerativeModel(mname)
            response = model.generate_content("hello")
            print(f"Success for '{mname}': {response.text}")
            return
        except Exception as e:
            print(f"Failed for '{mname}':")
            traceback.print_exc(limit=2)
            print()

if __name__ == "__main__":
    main()
