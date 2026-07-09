/// ai_analysis_model.dart
/// Represents the parsed Gemini AI analysis response with typed safe getters.

class AiAnalysisReport {
  final String resumeId;
  final int overallScore;
  final int atsScore;
  final List<String> strengths;
  final List<String> weaknesses;
  final List<String> missingSkills;
  final List<String> recommendedRoles;
  final String experienceLevel;
  final String technicalLevel;
  final String communicationLevel;
  final String summary;
  final String createdAt;

  AiAnalysisReport({
    required this.resumeId,
    required this.overallScore,
    required this.atsScore,
    required this.strengths,
    required this.weaknesses,
    required this.missingSkills,
    required this.recommendedRoles,
    required this.experienceLevel,
    required this.technicalLevel,
    required this.communicationLevel,
    required this.summary,
    required this.createdAt,
  });

  factory AiAnalysisReport.fromJson(Map<String, dynamic> json) {
    List<String> mapList(dynamic list) {
      if (list == null || list is! List) return [];
      return list.map((e) => e.toString()).toList();
    }

    return AiAnalysisReport(
      resumeId: json['resume_id']?.toString() ?? '',
      overallScore: (json['overall_score'] as num?)?.toInt() ?? 0,
      atsScore: (json['ats_score'] as num?)?.toInt() ?? 0,
      strengths: mapList(json['strengths']),
      weaknesses: mapList(json['weaknesses']),
      missingSkills: mapList(json['missing_skills']),
      recommendedRoles: mapList(json['recommended_roles']),
      experienceLevel: json['experience_level']?.toString() ?? 'Unknown',
      technicalLevel: json['technical_level']?.toString() ?? 'Unknown',
      communicationLevel: json['communication_level']?.toString() ?? 'Unknown',
      summary: json['summary']?.toString() ?? '',
      createdAt: json['created_at']?.toString() ?? '',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'resume_id': resumeId,
      'overall_score': overallScore,
      'ats_score': atsScore,
      'strengths': strengths,
      'weaknesses': weaknesses,
      'missing_skills': missingSkills,
      'recommended_roles': recommendedRoles,
      'experience_level': experienceLevel,
      'technical_level': technicalLevel,
      'communication_level': communicationLevel,
      'summary': summary,
      'created_at': createdAt,
    };
  }
}
