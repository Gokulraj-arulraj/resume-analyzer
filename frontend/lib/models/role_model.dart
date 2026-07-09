/// role_model.dart - Job role data model
class RoleModel {
  final String id;
  final String title;
  final List<String> requiredSkills;
  final int candidateCount;

  const RoleModel({
    required this.id,
    required this.title,
    required this.requiredSkills,
    this.candidateCount = 0,
  });

  factory RoleModel.fromJson(Map<String, dynamic> json) {
    return RoleModel(
      id: json['id'] ?? '',
      title: json['title'] ?? '',
      requiredSkills: List<String>.from(json['required_skills'] ?? []),
      candidateCount: json['candidate_count'] ?? 0,
    );
  }
}
