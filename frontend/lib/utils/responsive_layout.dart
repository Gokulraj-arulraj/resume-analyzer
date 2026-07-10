import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../theme/app_theme.dart';

/// Breakpoint values and helper utilities for the application's responsiveness.
class ResponsiveBreakpoints {
  static const double mobileMax = 799;
  static const double tabletMin = 800;
  static const double tabletMax = 1099;
  static const double desktopMin = 1100;
  static const double desktopMax = 1399;
  static const double largeDesktopMin = 1400;

  static bool isMobile(BuildContext context) => MediaQuery.of(context).size.width < tabletMin;

  static bool isTablet(BuildContext context) {
    final w = MediaQuery.of(context).size.width;
    return w >= tabletMin && w <= tabletMax;
  }

  static bool isDesktop(BuildContext context) {
    final w = MediaQuery.of(context).size.width;
    return w >= desktopMin && w <= desktopMax;
  }

  static bool isLargeDesktop(BuildContext context) => MediaQuery.of(context).size.width >= largeDesktopMin;

  static bool isDesktopOrLarger(BuildContext context) => MediaQuery.of(context).size.width >= desktopMin;

  static bool isTabletOrSmaller(BuildContext context) => MediaQuery.of(context).size.width < desktopMin;
}

/// Conditional builder layout that renders different widgets based on screen size breakpoints.
class ResponsiveLayout extends StatelessWidget {
  final Widget mobile;
  final Widget? tablet;
  final Widget? desktop;
  final Widget? largeDesktop;

  const ResponsiveLayout({
    super.key,
    required this.mobile,
    this.tablet,
    this.desktop,
    this.largeDesktop,
  });

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.of(context).size.width;
    if (w >= ResponsiveBreakpoints.largeDesktopMin && largeDesktop != null) {
      return largeDesktop!;
    }
    if (w >= ResponsiveBreakpoints.desktopMin) {
      return desktop ?? largeDesktop ?? mobile;
    }
    if (w >= ResponsiveBreakpoints.tabletMin) {
      return tablet ?? desktop ?? largeDesktop ?? mobile;
    }
    return mobile;
  }
}

/// Enforces margins and max-width wrapping for web page content.
class ResponsivePageWrapper extends StatelessWidget {
  final Widget child;
  final double maxWidth;
  final EdgeInsets padding;

  const ResponsivePageWrapper({
    super.key,
    required this.child,
    this.maxWidth = 1400,
    this.padding = const EdgeInsets.all(28),
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: Padding(
          padding: padding,
          child: child,
        ),
      ),
    );
  }
}

/// Standardized page header supporting dynamic title and buttons wrapping without overflow.
class ResponsiveHeader extends StatelessWidget {
  final String title;
  final String subtitle;
  final Widget? action;

  const ResponsiveHeader({
    super.key,
    required this.title,
    required this.subtitle,
    this.action,
  });

  @override
  Widget build(BuildContext context) {
    final isMobile = ResponsiveBreakpoints.isMobile(context);

    Widget content = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: GoogleFonts.inter(
            color: AppColors.textPrimary,
            fontSize: isMobile ? 24 : 28,
            fontWeight: FontWeight.w700,
          ),
        ),
        if (subtitle.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(
            subtitle,
            style: GoogleFonts.inter(
              color: AppColors.textSecondary,
              fontSize: isMobile ? 12 : 14,
            ),
          ),
        ],
      ],
    );

    if (isMobile) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          content,
          if (action != null) ...[
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: action!,
            ),
          ],
        ],
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: content),
        if (action != null) ...[
          const SizedBox(width: 16),
          action!,
        ],
      ],
    );
  }
}

/// Flexible grid which handles row/column grids for cards dynamically.
class ResponsiveGrid extends StatelessWidget {
  final List<Widget> children;
  final int mobileCrossAxisCount;
  final int tabletCrossAxisCount;
  final int desktopCrossAxisCount;
  final int largeDesktopCrossAxisCount;
  final double spacing;
  final double runSpacing;

  const ResponsiveGrid({
    super.key,
    required this.children,
    this.mobileCrossAxisCount = 1,
    this.tabletCrossAxisCount = 2,
    this.desktopCrossAxisCount = 3,
    this.largeDesktopCrossAxisCount = 3,
    this.spacing = 16,
    this.runSpacing = 16,
  });

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.of(context).size.width;
    int crossCount = desktopCrossAxisCount;
    if (w >= ResponsiveBreakpoints.largeDesktopMin) {
      crossCount = largeDesktopCrossAxisCount;
    } else if (w >= ResponsiveBreakpoints.desktopMin) {
      crossCount = desktopCrossAxisCount;
    } else if (w >= ResponsiveBreakpoints.tabletMin) {
      crossCount = tabletCrossAxisCount;
    } else {
      crossCount = mobileCrossAxisCount;
    }

    final rows = <Widget>[];
    for (var i = 0; i < children.length; i += crossCount) {
      final rowChildren = <Widget>[];
      for (var j = 0; j < crossCount; j++) {
        if (i + j < children.length) {
          rowChildren.add(
            Expanded(
              child: children[i + j],
            ),
          );
          if (j < crossCount - 1) {
            rowChildren.add(SizedBox(width: spacing));
          }
        } else {
          rowChildren.add(const Expanded(child: SizedBox.shrink()));
          if (j < crossCount - 1) {
            rowChildren.add(SizedBox(width: spacing));
          }
        }
      }
      rows.add(
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: rowChildren,
        ),
      );
      if (i + crossCount < children.length) {
        rows.add(SizedBox(height: runSpacing));
      }
    }

    return Column(
      children: rows,
    );
  }
}

/// Responsive wrapper containing standard design for lists/details cards.
class ResponsiveCard extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  final bool hovered;

  const ResponsiveCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(20),
    this.hovered = false,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: hovered ? AppColors.primary.withValues(alpha: 0.5) : AppColors.cardBorder,
          width: hovered ? 1.5 : 1,
        ),
        boxShadow: hovered
            ? [
                BoxShadow(
                  color: AppColors.primary.withValues(alpha: 0.1),
                  blurRadius: 16,
                  spreadRadius: 2,
                )
              ]
            : [],
      ),
      child: Padding(
        padding: padding,
        child: child,
      ),
    );
  }
}

/// Dialog container with auto horizontal/vertical limits for responsive actions.
class ResponsiveDialog extends StatelessWidget {
  final Widget? title;
  final Widget content;
  final List<Widget>? actions;
  final double desktopWidth;

  const ResponsiveDialog({
    super.key,
    this.title,
    required this.content,
    this.actions,
    this.desktopWidth = 600,
  });

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: AppColors.card,
      elevation: 16,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final screenWidth = MediaQuery.of(context).size.width;
          double width;
          if (screenWidth >= ResponsiveBreakpoints.desktopMin) {
            width = desktopWidth;
          } else if (screenWidth >= ResponsiveBreakpoints.tabletMin) {
            width = screenWidth * 0.8;
          } else {
            width = screenWidth * 0.95;
          }

          return ConstrainedBox(
            constraints: BoxConstraints(maxWidth: width),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (title != null) ...[
                    DefaultTextStyle(
                      style: GoogleFonts.inter(
                        color: AppColors.textPrimary,
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                      ),
                      child: title!,
                    ),
                    const SizedBox(height: 16),
                  ],
                  Flexible(
                    child: SingleChildScrollView(
                      child: content,
                    ),
                  ),
                  if (actions != null && actions!.isNotEmpty) ...[
                    const SizedBox(height: 20),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: actions!,
                    ),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
