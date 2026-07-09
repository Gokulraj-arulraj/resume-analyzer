/// role_screen.dart - Role page stub (fully implemented in Phase 7)
import 'package:flutter/material.dart';
import '../widgets/sidebar_widget.dart';
import '../utils/helpers.dart';

class RoleScreen extends StatelessWidget {
  final String roleId;
  const RoleScreen({super.key, required this.roleId});

  @override
  Widget build(BuildContext context) {
    return AppShell(
      selectedIndex: 2,
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.work_rounded, size: 64, color: Color(0xFF7C3AED)),
            const SizedBox(height: 16),
            Text(roleIdToTitle(roleId),
                style: Theme.of(context).textTheme.headlineLarge),
            const SizedBox(height: 8),
            Text('Role: $roleId', style: Theme.of(context).textTheme.bodyMedium),
            const SizedBox(height: 4),
            Text('Full implementation in Phase 7',
                style: Theme.of(context).textTheme.bodyMedium),
          ],
        ),
      ),
    );
  }
}
