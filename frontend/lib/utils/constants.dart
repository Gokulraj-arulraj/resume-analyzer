/// constants.dart - App-wide constants including API base URL and route paths
class AppConstants {
  /// Base URL for the Flask backend API
  static const String apiBaseUrl = 'http://localhost:5000';

  /// Application name
  static const String appName = 'AI Resume Analyzer';

  /// Supported file extensions for resume upload
  static const List<String> allowedExtensions = ['pdf', 'docx'];

  /// Max file size in bytes (10 MB per Phase 2 spec)
  static const int maxFileSizeBytes = 10 * 1024 * 1024;

  // ─── API Paths ─────────────────────────────────────────────────────────────
  static const String apiUpload        = '/api/upload/';
  static const String apiResumes       = '/api/resumes';
  static const String apiResume        = '/api/resume'; // + /<id>
  static const String apiResumeFile    = '/api/resume'; // + /<id>/file

  // ─── Phase 3 ATS ──────────────────────────────────────────────────────────
  static const String apiAts           = '/api/ats'; // + /<id>

  // ─── Job Role IDs — must match backend role IDs ────────────────────────────
  static const String rolePythonFullstack  = 'python_fullstack';
  static const String roleSoftwareTester   = 'software_tester';
  static const String roleNetworkEngineer  = 'network_engineer';

  // ─── Route Paths for GoRouter ──────────────────────────────────────────────
  static const String routeDashboard   = '/';
  static const String routeUpload      = '/upload';
  static const String routeResumes     = '/resumes';
  static const String routeResumeDetail = '/resume/:id';
  static const String routeRole        = '/role/:roleId';
  static const String routeCandidate   = '/candidate/:resumeId';
  static const String routeSearch      = '/search';
  static const String routeJobMatch    = '/job-match';
}
