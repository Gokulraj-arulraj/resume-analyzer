/// dashboard_screen.dart - Dashboard stub (fully implemented in Phase 6)
import 'package:flutter/material.dart';
import '../widgets/sidebar_widget.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return AppShell(
      selectedIndex: 0,
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.dashboard_rounded, size: 64, color: Color(0xFF7C3AED)),
            const SizedBox(height: 16),
            Text('Dashboard', style: Theme.of(context).textTheme.headlineLarge),
            const SizedBox(height: 8),
            Text('Full implementation in Phase 6',
                style: Theme.of(context).textTheme.bodyMedium),
          ],
        ),
      ),
    );
  }
}
