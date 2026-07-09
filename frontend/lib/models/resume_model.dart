/// resume_model.dart
/// Dart model for a Phase 2 MongoDB resume document.
/// All fields map directly to the backend schema.
library;

import 'ats_model.dart';

class ResumeModel {
  final String id;
  final String resumeId;
  final String candidateName;
  final String email;
  final String phone;
  final String linkedin;
  final String github;
  final String portfolio;
  final List<dynamic> education;
  final List<dynamic> experience;
  final List<dynamic> projects;
  final List<dynamic> certifications;
  final Map<String, dynamic> technicalSkills;
  final List<dynamic> softSkills;
  final List<dynamic> languages;
  final List<dynamic> rawSkills;
  final String resumeText;
  final String summary;
  final String resumeFilename;
  final String resumeOriginalName;
  final String fileType;
  final int fileSize;
  final int pageCount;
  final String parser;
  final String uploadedAt;
  final String createdAt;
  final String status;
  final List<dynamic> errors;
  /// ATS report (Phase 3) — null if not yet generated.
  final AtsReport? atsReport;
  /// How long the extraction took in milliseconds.
  final int processingTimeMs;

  const ResumeModel({
    required this.id,
    required this.resumeId,
    required this.candidateName,
    required this.email,
    required this.phone,
    required this.linkedin,
    required this.github,
    required this.portfolio,
    required this.education,
    required this.experience,
    required this.projects,
    required this.certifications,
    required this.technicalSkills,
    required this.softSkills,
    required this.languages,
    required this.rawSkills,
    required this.resumeText,
    required this.summary,
    required this.resumeFilename,
    required this.resumeOriginalName,
    required this.fileType,
    required this.fileSize,
    required this.pageCount,
    required this.parser,
    required this.uploadedAt,
    required this.createdAt,
    required this.status,
    required this.errors,
    this.atsReport,
    this.processingTimeMs = 0,
  });

  /// Display name: use candidateName or fall back to original filename.
  String get displayName =>
      candidateName.isNotEmpty ? candidateName : resumeOriginalName;

  /// Returns true if the resume was successfully parsed.
  bool get isParsed => status == 'parsed';

  /// File size formatted as KB/MB string.
  String get fileSizeFormatted {
    if (fileSize <= 0) return '';
    if (fileSize < 1024 * 1024) {
      return '${(fileSize / 1024).toStringAsFixed(1)} KB';
    }
    return '${(fileSize / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  factory ResumeModel.fromJson(Map<String, dynamic> json) {
    return ResumeModel(
      id:                 json['_id']?.toString() ?? '',
      resumeId:           json['resume_id'] ?? '',
      candidateName:      json['candidate_name'] ?? '',
      email:              json['email'] ?? '',
      phone:              json['phone'] ?? '',
      linkedin:           json['linkedin'] ?? '',
      github:             json['github'] ?? '',
      portfolio:          json['portfolio'] ?? '',
      education:          List<dynamic>.from(json['education'] ?? []),
      experience:         List<dynamic>.from(json['experience'] ?? []),
      projects:           List<dynamic>.from(json['projects'] ?? []),
      certifications:     List<dynamic>.from(json['certifications'] ?? []),
      technicalSkills:    Map<String, dynamic>.from(json['technical_skills'] ?? {}),
      softSkills:         List<dynamic>.from(json['soft_skills'] ?? []),
      languages:          List<dynamic>.from(json['languages'] ?? []),
      rawSkills:          List<dynamic>.from(json['raw_skills'] ?? []),
      resumeText:         json['resume_text'] ?? '',
      summary:            json['summary'] ?? '',
      resumeFilename:     json['resume_filename'] ?? '',
      resumeOriginalName: json['resume_original_name'] ?? '',
      fileType:           json['file_type'] ?? '',
      fileSize:           (json['file_size'] ?? 0) as int,
      pageCount:          (json['page_count'] ?? 0) as int,
      parser:             json['parser'] ?? '',
      uploadedAt:         json['uploaded_at'] ?? '',
      createdAt:          json['created_at'] ?? '',
      status:             json['status'] ?? 'unknown',
      errors:             List<dynamic>.from(json['errors'] ?? []),
      processingTimeMs:   (json['processing_time_ms'] ?? 0) as int,
      atsReport:          json['ats_report'] != null
          ? AtsReport.fromJson(json['ats_report'] as Map<String, dynamic>)
          : null,
    );
  }

  Map<String, dynamic> toJson() => {
    '_id': id,
    'resume_id': resumeId,
    'candidate_name': candidateName,
    'email': email,
    'phone': phone,
    'linkedin': linkedin,
    'github': github,
    'portfolio': portfolio,
    'education': education,
    'experience': experience,
    'projects': projects,
    'certifications': certifications,
    'technical_skills': technicalSkills,
    'soft_skills': softSkills,
    'languages': languages,
    'raw_skills': rawSkills,
    'resume_text': resumeText,
    'summary': summary,
    'resume_filename': resumeFilename,
    'resume_original_name': resumeOriginalName,
    'file_type': fileType,
    'file_size': fileSize,
    'page_count': pageCount,
    'parser': parser,
    'uploaded_at': uploadedAt,
    'created_at': createdAt,
    'status': status,
    'errors': errors,
    'processing_time_ms': processingTimeMs,
  };
}
