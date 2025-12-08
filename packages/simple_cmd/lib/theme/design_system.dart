/// FlowCmd Design System
///
/// Centralized design tokens for consistent, scalable UI
/// Maintains visual consistency across the entire application
library;

import 'package:flutter/material.dart';

class DesignSystem {
  /// Spacing Scale (8px base unit)
  static const xs = 4.0;
  static const sm = 8.0;
  static const md = 16.0;
  static const lg = 24.0;
  static const xl = 32.0;
  static const xxl = 48.0;

  /// Border Radius
  static const radiusSmall = 8.0;
  static const radiusMedium = 12.0;
  static const radiusLarge = 16.0;
  static const radiusXL = 20.0;

  /// Icon Sizes
  static const iconSmall = 16.0;
  static const iconMedium = 20.0;
  static const iconLarge = 24.0;
  static const iconXL = 32.0;

  /// Animation Durations
  static const durationFast = Duration(milliseconds: 150);
  static const durationNormal = Duration(milliseconds: 300);
  static const durationSlow = Duration(milliseconds: 500);

  /// Elevation & Shadows
  static BoxShadow shadowSmall(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return BoxShadow(
      color: isDark ? Colors.black26 : Colors.black.withValues(alpha: 0.08),
      blurRadius: 4,
      offset: const Offset(0, 2),
    );
  }

  static BoxShadow shadowMedium(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return BoxShadow(
      color: isDark ? Colors.black38 : Colors.black12,
      blurRadius: 8,
      offset: const Offset(0, 4),
    );
  }

  static BoxShadow shadowLarge(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return BoxShadow(
      color: isDark ? Colors.black45 : Colors.black.withValues(alpha: 0.16),
      blurRadius: 16,
      offset: const Offset(0, 8),
    );
  }

  /// Input Border Radius
  static const inputBorderRadius = radiusMedium;

  /// Button Border Radius
  static const buttonBorderRadius = radiusMedium;

  /// Card Border Radius
  static const cardBorderRadius = radiusLarge;

  /// Dialog Border Radius
  static const dialogBorderRadius = radiusXL;

  /// Content Padding
  static const contentPadding = EdgeInsets.all(md);
  static const dialogPadding = EdgeInsets.all(lg);

  /// Input Decoration Border Width
  static const inputBorderWidth = 1.5;

  /// Focus Outline Width
  static const focusOutlineWidth = 2.0;
}

/// Helper class for responsive breakpoints
class ResponsiveBreakpoints {
  static const mobile = 480;
  static const tablet = 768;
  static const desktop = 1024;
  static const largeDesktop = 1400;

  static bool isMobile(BuildContext context) =>
      MediaQuery.of(context).size.width < tablet;

  static bool isTablet(BuildContext context) =>
      MediaQuery.of(context).size.width >= tablet &&
      MediaQuery.of(context).size.width < desktop;

  static bool isDesktop(BuildContext context) =>
      MediaQuery.of(context).size.width >= desktop;

  static bool isLargeDesktop(BuildContext context) =>
      MediaQuery.of(context).size.width >= largeDesktop;
}

/// Animation curves for consistent motion
class DesignCurves {
  // Standard easing curves
  static const easeInOut = Curves.easeInOut;
  static const easeIn = Curves.easeIn;
  static const easeOut = Curves.easeOut;

  // Custom smooth curves
  static const smoothEnter = Cubic(0.4, 0, 1, 1);
  static const smoothExit = Cubic(0, 0, 0.2, 1);
}
