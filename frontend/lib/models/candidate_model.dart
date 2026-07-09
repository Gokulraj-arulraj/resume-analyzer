/// candidate_model.dart - Candidate data model
class CandidateModel {
  final String id;
  final String candidateName;
  final String email;
  final String phone;
  final String resumePath;
  final double atsScore;
  final double skillMatch;
  final String assignedRole;
  final Map<String, dynamic> skills;
  final List<dynamic> experience;
  final List<dynamic> education;
  final List<dynamic> projects;
  final List<dynamic> certifications;
  final List<dynamic> softSkills;
  final String summary;
  final String uploadDate;

  const CandidateModel({
    required this.id,
    required this.candidateName,
    required this.email,
    required this.phone,
    required this.resumePath,
    required this.atsScore,
    required this.skillMatch,
    required this.assignedRole,
    required this.skills,
    required this.experience,
    required this.education,
    required this.projects,
    required this.certifications,
    required this.softSkills,
    required this.summary,
    required this.uploadDate,
  });

  factory CandidateModel.fromJson(Map<String, dynamic> json) {
    return CandidateModel(
      id: json['_id'] ?? '',
      candidateName: json['candidate_name'] ?? 'Unknown',
      email: json['email'] ?? '',
      phone: json['phone'] ?? '',
      resumePath: json['resume_path'] ?? '',
      atsScore: (json['ats_score'] ?? 0).toDouble(),
      skillMatch: (json['skill_match'] ?? 0).toDouble(),
      assignedRole: json['assigned_role'] ?? '',
      skills: json['skills'] ?? {},
      experience: json['experience'] ?? [],
      education: json['education'] ?? [],
      projects: json['projects'] ?? [],
      certifications: json['certifications'] ?? [],
      softSkills: json['soft_skills'] ?? [],
      summary: json['summary'] ?? '',
      uploadDate: json['upload_date'] ?? '',
    );
  }

  Map<String, dynamic> toJson() => {
        '_id': id,
        'candidate_name': candidateName,
        'email': email,
        'phone': phone,
        'resume_path': resumePath,
        'ats_score': atsScore,
        'skill_match': skillMatch,
        'assigned_role': assignedRole,
        'skills': skills,
        'experience': experience,
        'education': education,
        'projects': projects,
        'certifications': certifications,
        'soft_skills': softSkills,
        'summary': summary,
        'upload_date': uploadDate,
      };
}
