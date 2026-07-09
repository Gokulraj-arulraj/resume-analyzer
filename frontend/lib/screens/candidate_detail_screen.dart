/// candidate_detail_screen.dart - Candidate detail stub (Phase 8)
import 'package:flutter/material.dart';
import '../widgets/sidebar_widget.dart';

class CandidateDetailScreen extends StatelessWidget {
  final String resumeId;
  const CandidateDetailScreen({super.key, required this.resumeId});

  @override
  Widget build(BuildContext context) {
    return AppShell(
      selectedIndex: -1,
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.person_rounded, size: 64, color: Color(0xFF7C3AED)),
            const SizedBox(height: 16),
            Text('Candidate Profile', style: Theme.of(context).textTheme.headlineLarge),
            const SizedBox(height: 8),
            Text('ID: $resumeId', style: Theme.of(context).textTheme.bodyMedium),
            const SizedBox(height: 4),
            Text('Full implementation in Phase 8',
                style: Theme.of(context).textTheme.bodyMedium),
          ],
        ),
      ),
    );
  }
}
