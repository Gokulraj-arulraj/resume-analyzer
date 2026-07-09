# AI Resume Analyzer & Recruitment Assistant

An intelligent, enterprise-grade AI-powered recruitment dashboard that automates resume uploading, document text parsing, rule-based Applicant Tracking System (ATS) matching, and structured Gemini-based AI candidate intelligence profiling.

---

## 1. Project Overview

The **AI Resume Analyzer & Recruitment Assistant** is a unified internal tool built to optimize recruitment screening and talent sourcing. Standard recruitment processes are bottlenecked by manual resume scanning and inconsistent candidate evaluations. This project solves these inefficiencies through a dual-scoring design:
1. **Rule-Based ATS Scoring Engine**: Runs deterministic algorithms on sections, skills, contact completeness, education parsing, and format optimization.
2. **AI-Powered Evaluation Engine**: Utilizes Google Gemini 2.5 Flash to generate professional summaries, extract missing skill sets, evaluate experience levels, rank communication, outline strengths and weaknesses, and recommend target hiring roles.

### Key Highlights
* **Web App Client**: Built on Flutter Web platform, showcasing custom dark themes (Glassmorphic cards, custom circular score indicators, responsive multi-pane structure).
* **Robust Backend REST API**: Powered by Flask (Python), handling document indexing and AI pipelines.
* **Analytical Caching Tables**: Implemented using MongoDB to save resume profiles, ATS matches, and Gemini analysis records.
* **Production Document Processing**: Employs PyMuPDF (`fitz`) and `python-docx` for indexing resumes directly into database models.

---

## 2. Current Features Completed

### Resume Upload
* **Multi-Format Ingestion**: Supports `.pdf` and `.docx` formats.
* **File Size & Validation Safeguards**: Enforces file-size limits (max 10MB) and checks MIME content types.
* **Persistent Local Storage**: Saves raw uploaded resume documents to `backend/uploads/` cataloged by unique MongoDB ObjectIDs.

### Resume Parsing
Extracts structured data blocks from flat text into clean MongoDB items:
* **Identification Details**: Candidate Name, Contact Email, Phone Numbers, LinkedIn, GitHub, and Portfolio URLs.
* **Professional Summary**: Short self-description or extracted summary.
* **Work & Academic History**: Structured education history (degrees, institutions) and work experiences (descriptions, roles, companies).
* **Skills Inventory**: Segmented lists of technical skills, soft skills, and spoken languages.
* **Metadata**: Page counts, original file naming conventions, upload timestamps, and raw extracted text.

### Resume Management
* **HR Candidate List view**: Displays interactive tables containing parsing statuses, match ratings, and candidate metadata.
* **Full CRUD Operations**: Support for deleting resume files and associated MongoDB documents.
* **On-Demand Resume Preview**: High-fidelity full-page side-by-side split screen viewer featuring original documents.

### ATS Analysis
* **Metric Engine**: Deterministically calculates an ATS score based on:
  - **Section Completeness**: Detects presence of crucial sections (Experience, Education, Skills, Projects, Summary).
  - **Contact Information**: Checks email, phone, and professional links.
  - **Skills Match**: Compares resume text with standard industry keywords.
* **HR Metrics Tab**: Displays section breakdown scores, specific strengths, weaknesses, and concrete recommendations.
* **Caching**: Stores generated ATS reports in `ats_reports` collection to make reload instant.

### AI Resume Analysis
* **Model Engine**: Powered by `gemini-2.5-flash` with structured system instructions.
* **Centered Single Score Dashboard**: Displays only one primary score card namely **Recruiter Match Score** centered at the top of the AI Tab.
* **Experience & Quality Metrics**: Evaluates Experience Level, Technical Level, and Communication Level.
* **Strengths & Weaknesses**: Explicit bullet summaries highlighting candidate suitability.
* **Missing Skills & Recommended Roles**: Displays red and purple tags highlighting gaps and suitable career trajectories.

---

## 3. Project Architecture

The directory structure is organized into a decoupled frontend (Flutter) and backend (Flask/MongoDB) workspace:

```text
resume-analyzer/
├── backend/            # Python Flask REST Server
│   ├── config.py       # Configuration and Environment variable settings
│   ├── app.py          # Flask App Factory and blueprint routing definitions
│   ├── database.py     # MongoDB client setup, connections, and health pings
│   ├── routes/         # Endpoint Blueprints
│   │   ├── upload.py   # Upload and file-ingestion routers
│   │   ├── resumes.py  # Resumes CRUD, text parsing and file serving
│   │   ├── ats.py      # ATS scoring engine endpoints
│   │   └── analyze.py  # Gemini AI analysis evaluation endpoints
│   ├── controllers/    # Route Controller Logic
│   │   ├── upload_controller.py
│   │   ├── resumes_controller.py
│   │   ├── ats_controller.py
│   │   └── analyze_controller.py
│   ├── services/       # Core Business Logic services
│   │   ├── parser_service.py   # PyMuPDF and python-docx parsing scripts
│   │   └── gemini_service.py   # Google Generative AI integration
│   └── models/         # Schema Helpers and validation models
│       └── schemas.py
└── frontend/           # Flutter Web Client
    ├── pubspec.yaml    # Flutter dependency listing
    └── lib/
        ├── main.dart   # App entry point & Router configuration
        ├── constants.dart # Endpoint paths and central assets configuration
        ├── theme/
        │   └── app_theme.dart  # Global SaaS glassmorphic dark theme tokens
        ├── models/
        │   ├── resume_model.dart       # Dart models matching backend MongoDB schema
        │   └── ai_analysis_model.dart  # Dart models mapping Gemini AI responses
        ├── services/
        │   └── api_service.dart        # Dio-driven backend REST API client
        └── screens/
            ├── dashboard_screen.dart   # Main statistics UI page
            ├── resumes_screen.dart     # Candidate database list table
            ├── upload_screen.dart      # Drag-and-drop resume uploading view
            └── resume_detail_screen.dart # Consolidated multi-view panel
```

### Folder Purpose Breakdown
- **backend/routes/**: Handles low-level request parameters and binds paths to controllers.
- **backend/controllers/**: Implements database integration (CRUD, upserts, fetching records) and handles business service coordination.
- **backend/services/**: Core processing layers (the PDF/Word parsing engine and Gemini SDK module).
- **frontend/lib/services/**: Dio HTTP client middleware handling background network calls.
- **frontend/lib/screens/**: Pages rendering layout matrices. `resume_detail_screen.dart` is the primary candidate workspace.

---

## 4. API Endpoints

### 1. File Upload
* **Endpoint**: `POST /api/upload`
* **Content-Type**: `multipart/form-data`
* **Request Payload**: Form field `file` containing raw file bytes.
* **Success Response (201 Created)**:
```json
{
  "message": "Resume uploaded and parsed successfully",
  "resume_id": "60c72b2f9b1d8e2568cf2f01",
  "status": "success"
}
```

### 2. Get Resumes List
* **Endpoint**: `GET /api/resumes`
* **Success Response (200 OK)**:
```json
[
  {
    "id": "60c72b2f9b1d8e2568cf2f01",
    "candidate_name": "Gokulraj",
    "email": "gokul@example.com",
    "phone": "+91 9876543210",
    "skills": ["Flutter", "Dart", "Python"],
    "experience_years": 4.5
  }
]
```

### 3. Get Resume Details
* **Endpoint**: `GET /api/resumes/<id>`
* **Success Response (200 OK)**: Detailed JSON representation of candidate records (education list, project list, raw text, etc.).

### 4. Delete Resume
* **Endpoint**: `DELETE /api/resumes/<id>`
* **Success Response (200 OK)**:
```json
{
  "message": "Resume deleted successfully"
}
```

### 5. Run/Get ATS Report
* **Endpoint**: `POST /api/ats/<id>`
* **Success Response (200 OK)**:
```json
{
  "resume_id": "60c72b2f9b1d8e2568cf2f01",
  "overallScore": 75,
  "sectionScores": {
    "education": 80,
    "experience": 90,
    "skills": 70
  },
  "strengths": ["Clear structure", "Contact details provided"],
  "weaknesses": ["Missing certifications"],
  "suggestions": ["Include professional certifications"],
  "missingSections": ["Certifications"]
}
```

### 6. Run/Get AI Analysis
* **Endpoint**: `POST /analyze/<id>`
* **Success Response (200 OK)**:
```json
{
  "resume_id": "60c72b2f9b1d8e2568cf2f01",
  "overallScore": 85,
  "atsScore": 88,
  "experienceLevel": "Mid-Level",
  "technicalLevel": "Strong",
  "communicationLevel": "Excellent",
  "summary": "AI generated candidate highlights summary...",
  "strengths": ["Strong Flutter foundation"],
  "weaknesses": ["Needs more backend web experience"],
  "missingSkills": ["Node.js", "GraphQL"],
  "recommendedRoles": ["Mobile Developer", "Flutter Developer"]
}
```

---

## 5. AI Flow

When a resume is analyzed, the system coordinates parser engines, database storage, and Gemini API inference pipelines.

```mermaid
graph TD
    A[HR Recruiter Uploads Resume File] -->|POST /api/upload| B(Validation and Raw Upload Saving)
    B --> C(Parser Service: Extracts Raw Text Elements)
    C -->|MongoDB Schema Mapping| D[Stored in MongoDB 'resumes' Collection]
    D --> E(HR Clicks AI Tab / Reanalyze Button)
    E -->|POST /analyze/recalculate/ID| F(Flask Controller fetches Resume JSON)
    F --> G(Clean Resume Data extracted: Skills, Exp, Edu)
    G -->|Gemini Agent Prompt + Strict System Instructions| H[Google Gemini 2.5 Flash API]
    H -->|Enforced schema JSON response| I(Response validation & DB collection caching)
    I -->|Cache updated in 'ai_analyses' collection| J[Frontend dashboard parses & animates scores]
```

---

## 6. Current UI Screens

### Dashboard
Provides stats panels monitoring total parsed résumés, averages of ATS scores, upload activity logs, and a summary breakdown of candidates' core fields.

### Upload
Supports drag-and-drop file imports along with progress indicators. Gives real-time validation errors if unsupported document formats are supplied.

### Resume List
Displays filterable lists of parsed resumes of all profiles. Features metadata tags (e.g. email, phone, experience) and search filters.

### Resume Details Tabs
* **Details**: Renders parsed work histories, academic timelines, contact details, project milestones, and tech skills.
* **ATS Analysis**: Lists the calculated score card (0-100) alongside bullet reports tracking completeness levels.
* **AI Analysis**: Centered **Recruiter Match Score** circle, badges (Experience Level, Technical Level, Communication Level), a text box with the AI Summary, and bullet containers for Strengths, Weaknesses, missing skill tags, and recommended roles.

---

## 7. Technologies Used

* **Flutter & Dart SDK**: Main framework tools supporting modern Web components.
* **Python Flask**: Light microframework processing server requests and REST APIs.
* **MongoDB (Atlas/Local)**: Backend persistence store.
* **Google Gemini API**: Utilizes the `gemini-2.5-flash` model for structured JSON generation.
* **PyMuPDF (`fitz`)**: Reads PDF documents.
* **python-docx**: Reads docx documents.
* **Google Fonts (Inter & Orbitron)**: Renders premium typography across the dashboards.

---

## 8. Current Project Status

*   ✅ **Resume Ingestion & Storage**: Safe multi-format processing.
*   ✅ **Structured Data Extraction Module**: Direct regex and contextual parsing helpers.
*   ✅ **Deterministic ATS Scoring Engine**: Caching, section verification, and suggestion feedback.
*   ✅ **Gemini AI Suitability Module**: Gemini-2.5-flash JSON execution, and DB caching.
*   ✅ **Unified Multi-Tab Detail Workspace**: Dynamic left/right layout splitting candidate dossiers from raw uploads.
*   ✅ **Score Visualization and Label Alignment**: Renamed confusing metrics, showing a single centralized Recruiter Match Score inside the AI Analysis Tab.
*   🚧 **JD Matching Module**: Candidate alignment tools (Planned next phase).
*   🚧 **Candidate Sieve & Rank**: Order talent database by role suitability (Planned next phase).

---

## 9. Future Roadmap

### Priority 1: Job Description Matching & Candidate Ranking
* Build a JD paste block that maps resumes against job description keywords.
* Order candidates using custom embeddings similarity scores.

### Priority 2: Recruiter Dashboard Analytics
* Introduce charts tracking overall candidate flows and recruiting metrics.
* Embed export options for excel reports.

### Priority 3: Interview Assistant
* AI generation of custom candidate assessment checklists based on the extracted weaknesses.

---

## 10. How to Run

### Environment Variables
Setup a `.env` file under `backend/`:
```env
MONGO_URI=mongodb://localhost:27017/resume_analyzer
GEMINI_API_KEY=your_key_here
```

### Backend Execution
```bash
cd backend
pip install -r requirements.txt
python app.py
```

### Frontend Execution
```bash
cd frontend
flutter pub get
flutter run -d chrome
```

---

## 11. Known Issues

* **PDF Parsing Layout Constraints**: Multi-column resume designs can sometimes scan text out of order.
* **Gemini Key Rate Limits**: The free tier of Gemini API has request quotas that can throttle active recalculations.
* **Local Temp Directory Storage**: Raw files are currently saved locally; must be connected to an AWS S3 block or MongoDB GridFS for cloud scaling.

---

## 12. Future Developer Notes

* **Communicating with Flask**: The frontend communicates via `Dio` client configured in `frontend/lib/services/api_service.dart`.
* **Caching Architecture**:
  - Web engine checks `/api/ats/<id>` and `/analyze/<id>` which query MongoDB cache first.
  - Clicking "Reanalyze Resume" calls `/recalculate` endpoints which force Gemini-2.5-flash API requests and update cache.
* **UI/UX Aesthetics Guidelines**:
  - Keep styling values within `AppColors` borders inside `app_theme.dart`.
  - Always run `flutter analyze` locally after upgrading code files to check for lints.

---

## 13. Changelog

* **2026-07-07**: Backend parser framework finalized; MongoDB initial connection.
* **2026-07-08**: ATS Rule Engine built; local uploads successfully saving file streams.
* **2026-07-09**:
  - Built the AI tab displaying Gemini-generated reports.
  - Removed duplicate widgets from the Resume Preview.
  - Centered Recruiter Match Score display at the top of the AI tab dashboard.

---

## 14. AI Handoff Notes

### Guidelines for subsequent AI Sessions
* **Resume Details Workspace**: The entire Details layout lives in `frontend/lib/screens/resume_detail_screen.dart` (a single 3-tab screen). Do not split this file unless requested.
* **Score Metrics**:
  - Under ATS tab: deterministic report using `ats_report` (Score label: `ATS Score`).
  - Under AI tab: Gemini-generated suitability reports using `_aiReport` (Score label: `Recruiter Match Score`, built from `report.atsScore` value). Do not add "AI Hiring Score" back.
* **API clients**: Maintain matching structures between python schemas in `backend/models/schemas.py` and front models in `frontend/lib/models/`.
