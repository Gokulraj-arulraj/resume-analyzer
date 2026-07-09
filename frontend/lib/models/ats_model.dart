/// ats_model.dart — Data models for Phase 3 ATS Report
/// Maps to the ats_report field stored in MongoDB.
library;

import 'package:flutter/material.dart';

class AtsReport {
  final int overallScore;
  final String label;
  final Map<String, SectionScore> sectionScores;
  final Map<String, SectionDetail> sectionDetails;
  final List<String> strengths;
  final List<String> weaknesses;
  final List<String> suggestions;
  final List<String> missingSections;
  final List<String> missingKeywords;
  final String generatedAt;
  final String version;

  const AtsReport({
    required this.overallScore,
    required this.label,
    required this.sectionScores,
    required this.sectionDetails,
    required this.strengths,
    required this.weaknesses,
    required this.suggestions,
    required this.missingSections,
    required this.missingKeywords,
    required this.generatedAt,
    required this.version,
  });

  /// UI color based on score band.
  Color get scoreColor {
    if (overallScore >= 85) return const Color(0xFF10B981); // Excellent – green
    if (overallScore >= 70) return const Color(0xFF3B82F6); // Good – blue
    if (overallScore >= 50) return const Color(0xFFF59E0B); // Average – amber
    return const Color(0xFFEF4444);                         // Poor – red
  }

  factory AtsReport.fromJson(Map<String, dynamic> json) {
    final rawScores  = (json['section_scores']  as Map<String, dynamic>?) ?? {};
    final rawDetails = (json['section_details'] as Map<String, dynamic>?) ?? {};

    return AtsReport(
      overallScore:    (json['overall_score'] ?? 0) as int,
      label:           json['label'] ?? 'Unknown',
      sectionScores:   rawScores.map(
        (k, v) => MapEntry(k, SectionScore.fromJson(v as Map<String, dynamic>)),
      ),
      sectionDetails:  rawDetails.map(
        (k, v) => MapEntry(k, SectionDetail.fromJson(v as Map<String, dynamic>)),
      ),
      strengths:       _strList(json['strengths']),
      weaknesses:      _strList(json['weaknesses']),
      suggestions:     _strList(json['suggestions']),
      missingSections: _strList(json['missing_sections']),
      missingKeywords: _strList(json['missing_keywords']),
      generatedAt:     json['generated_at'] ?? '',
      version:         json['version'] ?? '',
    );
  }

  static List<String> _strList(dynamic val) =>
      (val as List<dynamic>?)?.map((e) => e.toString()).toList() ?? [];
}

// ─────────────────────────────────────────────────────────────────────────────

class SectionScore {
  final int score;
  final int maxScore;
  final int pct;

  const SectionScore({
    required this.score,
    required this.maxScore,
    required this.pct,
  });

  /// Fraction for LinearProgressIndicator (0.0 – 1.0).
  double get fraction => maxScore > 0 ? score / maxScore : 0.0;

  factory SectionScore.fromJson(Map<String, dynamic> json) => SectionScore(
        score:    (json['score'] ?? 0) as int,
        maxScore: (json['max_score'] ?? 0) as int,
        pct:      (json['pct'] ?? 0) as int,
      );
}

// ─────────────────────────────────────────────────────────────────────────────

class SectionDetail {
  final int score;
  final int maxScore;
  final List<String> strengths;
  final List<String> weaknesses;
  final List<String> recommendations;

  const SectionDetail({
    required this.score,
    required this.maxScore,
    required this.strengths,
    required this.weaknesses,
    required this.recommendations,
  });

  factory SectionDetail.fromJson(Map<String, dynamic> json) => SectionDetail(
        score:           (json['score'] ?? 0) as int,
        maxScore:        (json['max_score'] ?? 0) as int,
        strengths:       AtsReport._strList(json['strengths']),
        weaknesses:      AtsReport._strList(json['weaknesses']),
        recommendations: AtsReport._strList(json['recommendations']),
      );
}
