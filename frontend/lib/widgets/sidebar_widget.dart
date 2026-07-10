import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import '../theme/app_theme.dart';
import '../utils/constants.dart';
import '../utils/responsive_layout.dart';
import 'upload_dialog.dart';

const _navItems = [
  _NavItem(icon: Icons.dashboard_rounded, label: 'Dashboard', route: AppConstants.routeDashboard),
  _NavItem(icon: Icons.people_rounded, label: 'Resumes', route: AppConstants.routeResumes),
  _NavItem(icon: Icons.search_rounded, label: 'Search', route: AppConstants.routeSearch),
];

class _NavItem {
  final IconData icon;
  final String label;
  final String route;
  const _NavItem({required this.icon, required this.label, required this.route});
}

/// Global Page Shell wrapping all pages. Automatically chooses:
/// - Desktop (width >= 1100): Permanent full sidebar.
/// - Tablet (800 - 1099): Collapsed sidebar (icon rail).
/// - Mobile (< 800): Left Drawer with hamburger menu in the topbar.
class ResponsiveScaffold extends StatelessWidget {
  final Widget child;
  final int selectedIndex;

  const ResponsiveScaffold({
    super.key,
    required this.child,
    required this.selectedIndex,
  });

  @override
  Widget build(BuildContext context) {
    final isMobile = ResponsiveBreakpoints.isMobile(context);
    final isTablet = ResponsiveBreakpoints.isTablet(context);

    // Sidebar/Drawer child
    Widget buildSidebarContent({bool isCollapsed = false, bool isDrawer = false}) {
      return ResponsiveSidebar(
        selectedIndex: selectedIndex,
        isCollapsed: isCollapsed,
        isDrawer: isDrawer,
      );
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      drawer: isMobile
          ? Drawer(
              width: 240,
              backgroundColor: AppColors.sidebarBg,
              child: buildSidebarContent(isCollapsed: false, isDrawer: true),
            )
          : null,
      body: Row(
        children: [
          if (!isMobile)
            // Left sidebar: either collapsed (72px) on tablet or full (220px) on desktop
            SizedBox(
              width: isTablet ? 72 : 220,
              child: buildSidebarContent(isCollapsed: isTablet),
            ),
          Expanded(
            child: Column(
              children: [
                _ResponsiveTopBar(isMobile: isMobile),
                Expanded(child: child),
              ],
            ),
          ),
        ],
      ),
      floatingActionButton: _ResponsiveFAB(isMobile: isMobile),
    );
  }
}

/// Dynamic floating action button that changes placement or matches responsive specs.
class _ResponsiveFAB extends StatelessWidget {
  final bool isMobile;
  const _ResponsiveFAB({required this.isMobile});

  @override
  Widget build(BuildContext context) {
    return Padding(
      // Keep it centered on mobile, or bottom-right on desktop/tablet
      padding: isMobile ? const EdgeInsets.only(bottom: 12) : EdgeInsets.zero,
      child: FloatingActionButton.extended(
        onPressed: () {
          showDialog(
            context: context,
            barrierDismissible: false,
            builder: (context) => UploadDialog(
              onUploadComplete: () {
                final router = GoRouter.of(context);
                final location = router.routeInformationProvider.value.uri.toString();
                router.go(location);
              },
            ),
          );
        },
        icon: const Icon(Icons.add, color: Colors.white, size: 20),
        label: Text(
          'Upload Resume',
          style: GoogleFonts.inter(
            color: Colors.white,
            fontWeight: FontWeight.w600,
            fontSize: 13,
          ),
        ),
        backgroundColor: AppColors.primary,
        elevation: 8,
      ),
    );
  }
}

/// The responsive Sidebar container.
class ResponsiveSidebar extends StatelessWidget {
  final int selectedIndex;
  final bool isCollapsed;
  final bool isDrawer;

  const ResponsiveSidebar({
    super.key,
    required this.selectedIndex,
    required this.isCollapsed,
    this.isDrawer = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.sidebarBg,
      child: Column(
        children: [
          // ── Logo ────────────────────────────────────────────────────────
          Container(
            padding: EdgeInsets.symmetric(
              horizontal: isCollapsed ? 12 : 20,
              vertical: 28,
            ),
            alignment: Alignment.centerLeft,
            child: Row(
              mainAxisAlignment: isCollapsed ? MainAxisAlignment.center : MainAxisAlignment.start,
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [AppColors.primary, AppColors.primaryLight],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.psychology_rounded, color: Colors.white, size: 20),
                ),
                if (!isCollapsed) ...[
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'HR Analyzer',
                      style: GoogleFonts.inter(
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const Divider(color: AppColors.divider, thickness: 1, height: 1),
          const SizedBox(height: 12),
          // ── Nav Items ───────────────────────────────────────────────────
          Expanded(
            child: ListView.builder(
              padding: EdgeInsets.zero,
              itemCount: _navItems.length,
              itemBuilder: (context, i) {
                final item = _navItems[i];
                final isSelected = i == selectedIndex;
                return _SidebarItem(
                  icon: item.icon,
                  label: item.label,
                  isSelected: isSelected,
                  isCollapsed: isCollapsed,
                  onTap: () {
                    if (isDrawer) {
                      Navigator.pop(context); // Close drawer on mobile
                    }
                    context.go(item.route);
                  },
                );
              },
            ),
          ),
          // ── Footer ─────────────────────────────────────────────────────
          if (!isCollapsed)
            Container(
              padding: const EdgeInsets.all(16),
              child: Text(
                'AI Resume Analyzer\nv1.0.0',
                style: GoogleFonts.inter(
                  color: AppColors.textMuted,
                  fontSize: 11,
                ),
                textAlign: TextAlign.center,
              ),
            ),
        ],
      ),
    );
  }
}

class _SidebarItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool isSelected;
  final bool isCollapsed;
  final VoidCallback onTap;

  const _SidebarItem({
    required this.icon,
    required this.label,
    required this.isSelected,
    required this.isCollapsed,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    Widget iconWidget = Icon(
      icon,
      size: 18,
      color: isSelected ? AppColors.primaryLight : AppColors.textMuted,
    );

    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        margin: EdgeInsets.symmetric(horizontal: isCollapsed ? 8 : 12, vertical: 3),
        padding: EdgeInsets.symmetric(
          horizontal: isCollapsed ? 0 : 14,
          vertical: 11,
        ),
        height: 40,
        decoration: BoxDecoration(
          color: isSelected ? AppColors.primaryGlow : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
          border: isSelected
              ? Border.all(color: AppColors.primary.withValues(alpha: 0.3))
              : null,
        ),
        child: isCollapsed
            ? Center(child: iconWidget)
            : Row(
                children: [
                  iconWidget,
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      label,
                      style: GoogleFonts.inter(
                        fontSize: 13,
                        fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
                        color: isSelected ? AppColors.primaryLight : AppColors.textSecondary,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

class _ResponsiveTopBar extends StatelessWidget {
  final bool isMobile;
  const _ResponsiveTopBar({required this.isMobile});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 60,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(bottom: BorderSide(color: AppColors.divider, width: 1)),
      ),
      child: Row(
        children: [
          if (isMobile) ...[
            IconButton(
              icon: const Icon(Icons.menu_rounded, color: AppColors.textSecondary),
              onPressed: () => Scaffold.of(context).openDrawer(),
            ),
            const SizedBox(width: 8),
          ],
          Expanded(
            child: Text(
              'AI Resume Analyzer & Recruitment Assistant',
              style: GoogleFonts.inter(
                color: AppColors.textSecondary,
                fontSize: 12,
                fontWeight: FontWeight.w400,
              ),
              overflow: TextOverflow.ellipsis,
              maxLines: 1,
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: AppColors.primaryGlow,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: AppColors.primary.withValues(alpha: 0.4)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 6,
                  height: 6,
                  decoration: const BoxDecoration(
                    color: AppColors.success,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  'HR Internal System',
                  style: GoogleFonts.inter(
                    color: AppColors.primaryLight,
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Fallback AppShell definition to keep compatibility where needed
class AppShell extends StatelessWidget {
  final Widget child;
  final int selectedIndex;

  const AppShell({
    super.key,
    required this.child,
    required this.selectedIndex,
  });

  @override
  Widget build(BuildContext context) {
    return ResponsiveScaffold(
      selectedIndex: selectedIndex,
      child: child,
    );
  }
}
