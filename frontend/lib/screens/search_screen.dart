/// search_screen.dart - Search screen stub (Phase 10)
import 'package:flutter/material.dart';
import '../widgets/sidebar_widget.dart';

class SearchScreen extends StatelessWidget {
  const SearchScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return AppShell(
      selectedIndex: 2,
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.search_rounded, size: 64, color: Color(0xFF7C3AED)),
            const SizedBox(height: 16),
            Text('Search & Filter', style: Theme.of(context).textTheme.headlineLarge),
            const SizedBox(height: 8),
            Text('Full implementation in Phase 10',
                style: Theme.of(context).textTheme.bodyMedium),
          ],
        ),
      ),
    );
  }
}
