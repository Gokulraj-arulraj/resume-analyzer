/// main.dart - Flutter Web entry point with GoRouter routing
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'theme/app_theme.dart';
import 'screens/dashboard_screen.dart';
import 'screens/upload_screen.dart';
import 'screens/resumes_screen.dart';
import 'screens/resume_detail_screen.dart';
import 'screens/role_screen.dart';
import 'screens/candidate_detail_screen.dart';
import 'screens/search_screen.dart';
import 'screens/job_match_screen.dart';
import 'utils/constants.dart';

void main() {
  runApp(const ResumeAnalyzerApp());
}

/// GoRouter configuration — all app routes defined here
final _router = GoRouter(
  initialLocation: '/',
  routes: [
    GoRoute(
      path: '/',
      builder: (context, state) => const DashboardScreen(),
    ),
    GoRoute(
      path: '/upload',
      builder: (context, state) => const UploadScreen(),
    ),
    // ── Phase 2 Routes ──────────────────────────────────────────────────────
    GoRoute(
      path: '/resumes',
      builder: (context, state) => const ResumesScreen(),
    ),
    GoRoute(
      path: '/resume/:id',
      builder: (context, state) {
        final resumeId = state.pathParameters['id'] ?? '';
        return ResumeDetailScreen(resumeId: resumeId);
      },
    ),
    // ── Future Phase Routes (stubs) ─────────────────────────────────────────
    GoRoute(
      path: '/role/:roleId',
      builder: (context, state) {
        final roleId = state.pathParameters['roleId'] ?? '';
        return RoleScreen(roleId: roleId);
      },
    ),
    GoRoute(
      path: '/candidate/:resumeId',
      builder: (context, state) {
        final resumeId = state.pathParameters['resumeId'] ?? '';
        return CandidateDetailScreen(resumeId: resumeId);
      },
    ),
    GoRoute(
      path: '/search',
      builder: (context, state) => const SearchScreen(),
    ),
    GoRoute(
      path: '/job-match',
      builder: (context, state) => const JobMatchScreen(),
    ),
  ],
  // Redirect unknown routes to dashboard
  errorBuilder: (context, state) => const DashboardScreen(),
);

class ResumeAnalyzerApp extends StatelessWidget {
  const ResumeAnalyzerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: AppConstants.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.dark,
      routerConfig: _router,
    );
  }
}
