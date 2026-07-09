/// helpers.dart - Utility functions for the Flutter frontend
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../theme/app_theme.dart';

/// Format a DateTime to a readable string (e.g., "Jul 8, 2026")
String formatDate(DateTime? date) {
  if (date == null) return 'N/A';
  return DateFormat('MMM d, yyyy').format(date);
}

/// Format an ISO 8601 string to a readable date
String formatIsoDate(String? isoString) {
  if (isoString == null || isoString.isEmpty) return 'N/A';
  try {
    final dt = DateTime.parse(isoString);
    return formatDate(dt);
  } catch (_) {
    return 'N/A';
  }
}

/// Return a color based on an ATS score value
Color atsScoreColor(double score) {
  if (score >= 80) return AppColors.success;
  if (score >= 60) return AppColors.warning;
  return AppColors.error;
}

/// Return a color based on a skill match percentage
Color matchScoreColor(double score) {
  if (score >= 75) return AppColors.success;
  if (score >= 50) return AppColors.warning;
  return AppColors.error;
}

/// Format bytes to human-readable file size (e.g., "1.2 MB")
String formatFileSize(int bytes) {
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
  return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
}

/// Convert a role ID to a display title
String roleIdToTitle(String roleId) {
  switch (roleId) {
    case 'python_fullstack':
      return 'Python Full Stack Developer';
    case 'software_tester':
      return 'Software Tester';
    case 'network_engineer':
      return 'Network Engineer';
    default:
      return roleId;
  }
}
