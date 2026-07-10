class JobMatchReport {
  final int matchPercentage;
  final String jobTitle;
  final List<String> requiredSkills;
  final List<String> preferredSkills;
  final List<String> matchedSkills;
  final List<String> missingSkills;
  final String recommendation;
  final String analysisSummary;
  final List<String> suggestedTopics;
  final List<String> interviewQuestions;

  JobMatchReport({
    required this.matchPercentage,
    required this.jobTitle,
    required this.requiredSkills,
    required this.preferredSkills,
    required this.matchedSkills,
    required this.missingSkills,
    required this.recommendation,
    required this.analysisSummary,
    required this.suggestedTopics,
    required this.interviewQuestions,
  });

  factory JobMatchReport.fromJson(Map<String, dynamic> json) {
    return JobMatchReport(
      matchPercentage: json['match_percentage'] ?? 0,
      jobTitle: json['job_title'] ?? '',
      requiredSkills: List<String>.from(json['required_skills'] ?? []),
      preferredSkills: List<String>.from(json['preferred_skills'] ?? []),
      matchedSkills: List<String>.from(json['matched_skills'] ?? []),
      missingSkills: List<String>.from(json['missing_skills'] ?? []),
      recommendation: json['recommendation'] ?? 'Needs Review',
      analysisSummary: json['analysis_summary'] ?? '',
      suggestedTopics: List<String>.from(json['suggested_topics'] ?? []),
      interviewQuestions: List<String>.from(json['interview_questions'] ?? []),
    );
  }
}
