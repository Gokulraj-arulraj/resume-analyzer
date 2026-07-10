/// api_service.dart - Centralized HTTP client using Dio
/// All API calls to the Flask backend go through this singleton.
import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import '../utils/constants.dart';

class ApiService {
  static final ApiService _instance = ApiService._internal();
  factory ApiService() => _instance;

  late final Dio _dio;

  ApiService._internal() {
    _dio = Dio(BaseOptions(
      baseUrl: AppConstants.apiBaseUrl,
      connectTimeout: const Duration(seconds: 30),
      receiveTimeout: const Duration(seconds: 120),
      headers: {
        'Accept': 'application/json',
      },
    ));

    // ── Request/error interceptor ─────────────────────────────────────────
    _dio.interceptors.add(InterceptorsWrapper(
      onRequest: (options, handler) {
        // ignore: avoid_print
        print('[API] ${options.method} ${options.path}');
        return handler.next(options);
      },
      onError: (DioException e, handler) {
        // ignore: avoid_print
        print('[API] Error: ${e.response?.statusCode} - ${e.message}');
        return handler.next(e);
      },
    ));
  }

  // ── Health Check ──────────────────────────────────────────────────────────
  Future<Map<String, dynamic>> healthCheck() async {
    final res = await _dio.get('/health');
    return res.data as Map<String, dynamic>;
  }

  // ── Dashboard ─────────────────────────────────────────────────────────────
  Future<Map<String, dynamic>> getDashboardStats() async {
    final res = await _dio.get('/dashboard/');
    return res.data as Map<String, dynamic>;
  }

  // ── Upload ────────────────────────────────────────────────────────────────
  /// Upload multiple resume files (PDF/DOCX) to the backend.
  /// [files] — list of PlatformFile objects from file_picker.
  /// [onProgress] — optional upload progress callback (0.0 → 1.0).
  Future<Map<String, dynamic>> uploadResumes(
    List<PlatformFile> files, {
    void Function(double progress)? onProgress,
  }) async {
    final formData = FormData();

    for (final file in files) {
      if (file.bytes == null) continue;
      formData.files.add(MapEntry(
        'files[]',
        MultipartFile.fromBytes(
          file.bytes!,
          filename: file.name,
        ),
      ));
    }

    final res = await _dio.post(
      AppConstants.apiUpload,
      data: formData,
      options: Options(
        headers: {'Content-Type': 'multipart/form-data'},
      ),
      onSendProgress: (sent, total) {
        if (total > 0 && onProgress != null) {
          onProgress(sent / total);
        }
      },
    );
    return res.data as Map<String, dynamic>;
  }

  // ── Resumes ───────────────────────────────────────────────────────────────
  /// Fetch all uploaded resumes (newest first).
  Future<Map<String, dynamic>> getResumes() async {
    final res = await _dio.get(AppConstants.apiResumes);
    return res.data as Map<String, dynamic>;
  }

  /// Fetch a single resume by its resume_id (UUID string).
  Future<Map<String, dynamic>> getResumeById(String resumeId) async {
    final res = await _dio.get('${AppConstants.apiResume}/$resumeId');
    return res.data as Map<String, dynamic>;
  }

  /// Delete a resume by resume_id (removes file + MongoDB doc).
  Future<void> deleteResume(String resumeId) async {
    await _dio.delete('${AppConstants.apiResume}/$resumeId');
  }

  /// Returns the URL to stream the original uploaded file in an iframe/viewer.
  String getResumeFileUrl(String resumeId) {
    return '${AppConstants.apiBaseUrl}${AppConstants.apiResumeFile}/$resumeId/file';
  }

  // ── Candidates (Phase 1 stubs — updated in future phases) ─────────────────
  Future<List<dynamic>> getAllCandidates() async {
    final res = await _dio.get('/candidate/');
    return (res.data['data'] ?? []) as List<dynamic>;
  }

  Future<Map<String, dynamic>> getCandidateById(String resumeId) async {
    final res = await _dio.get('/candidate/$resumeId');
    return res.data as Map<String, dynamic>;
  }

  Future<void> deleteCandidate(String resumeId) async {
    await _dio.delete('/candidate/$resumeId');
  }

  // ── Roles ─────────────────────────────────────────────────────────────────
  Future<List<dynamic>> getJobRoles() async {
    final res = await _dio.get('/api/roles/');
    return (res.data['roles'] ?? []) as List<dynamic>;
  }

  Future<Map<String, dynamic>> createJobRole(Map<String, dynamic> data) async {
    final res = await _dio.post('/api/roles/', data: data);
    return res.data as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> updateJobRole(String roleId, Map<String, dynamic> data) async {
    final res = await _dio.put('/api/roles/$roleId', data: data);
    return res.data as Map<String, dynamic>;
  }

  Future<void> deleteJobRole(String roleId) async {
    await _dio.delete('/api/roles/$roleId');
  }

  Future<List<String>> getSkillSuggestions(String query) async {
    final res = await _dio.get('/api/roles/suggest-skills', queryParameters: {'query': query});
    final suggestions = (res.data['suggestions'] ?? []) as List<dynamic>;
    return suggestions.map((s) => s.toString()).toList();
  }

  // ── ATS Scoring Engine (Phase 3) ─────────────────────────────────────────

  /// Generate ATS report for a resume (POST — runs engine, persists to DB).
  Future<Map<String, dynamic>> generateAts(String resumeId) async {
    final res = await _dio.post('${AppConstants.apiAts}/$resumeId');
    return res.data as Map<String, dynamic>;
  }

  /// Retrieve a cached ATS report (GET).
  Future<Map<String, dynamic>> getAtsReport(String resumeId) async {
    final res = await _dio.get('${AppConstants.apiAts}/$resumeId');
    return res.data as Map<String, dynamic>;
  }

  /// Force fresh ATS recalculation (POST).
  Future<Map<String, dynamic>> recalculateAts(String resumeId) async {
    final res = await _dio.post('${AppConstants.apiAts}/recalculate/$resumeId');
    return res.data as Map<String, dynamic>;
  }

  // ── AI Resume Analysis ───────────────────────────────────────────────────

  /// Fetch or generate AI resume analysis (POST — runs engine, cached in DB).
  Future<Map<String, dynamic>> getOrGenerateAiAnalysis(String resumeId) async {
    final res = await _dio.post('/analyze/$resumeId');
    return res.data as Map<String, dynamic>;
  }

  /// Force fresh AI recalculation (POST).
  Future<Map<String, dynamic>> recalculateAiAnalysis(String resumeId) async {
    final res = await _dio.post('/analyze/recalculate/$resumeId');
    return res.data as Map<String, dynamic>;
  }

  // ── Job Description Matching (Phase 4) ───────────────────────────────────
  
  /// Match resume against a job description.
  Future<Map<String, dynamic>> matchJobDescription(String resumeId, String jobDescription) async {
    final res = await _dio.post('/api/job-match/$resumeId', data: {
      'job_description': jobDescription,
    });
    return res.data as Map<String, dynamic>;
  }

  // ── Interview Questions (future Phase 4) ──────────────────────────────────
  Future<Map<String, dynamic>> getInterviewQuestions(String resumeId) async {
    final res = await _dio.get('/questions/$resumeId');
    return res.data as Map<String, dynamic>;
  }

  // ── Search ────────────────────────────────────────────────────────────────
  Future<List<dynamic>> searchCandidates({
    String? query,
    String? role,
    double? minAts,
    double? maxAts,
  }) async {
    final res = await _dio.get('/search/', queryParameters: {
      if (query != null) 'q': query,
      if (role != null) 'role': role,
      if (minAts != null) 'min_ats': minAts,
      if (maxAts != null) 'max_ats': maxAts,
    });
    return (res.data['data'] ?? []) as List<dynamic>;
  }

  // ── Download (future phases) ──────────────────────────────────────────────
  Future<Response> downloadAtsPdf(String resumeId) async {
    return _dio.get('/download/ats/$resumeId/pdf',
        options: Options(responseType: ResponseType.bytes));
  }

  Future<Response> downloadQuestionsPdf(String resumeId) async {
    return _dio.get('/download/questions/$resumeId/pdf',
        options: Options(responseType: ResponseType.bytes));
  }
}
