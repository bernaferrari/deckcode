import 'package:simple_cmd/tailwind_colors.dart';
import 'package:flutter/material.dart';

ColorScheme getColorScheme(
  BuildContext context, [
  AppColorsEnum tailwindColor = AppColorsEnum.stone,
]) {
  return ColorScheme.fromSeed(
    seedColor: appColorsMap[tailwindColor]![500]!,
    brightness: Theme.of(context).brightness,
  ).copyWith(
    surface:
        Theme.of(context).brightness == Brightness.dark
            ? Color.alphaBlend(
              appColorsMap[AppColorsEnum.gray]![900]!.withValues(alpha: 0.90),
              appColorsMap[tailwindColor]![900]!,
            )
            : Colors.white,
  );
}

Color getContainerColor(ColorScheme colorScheme) =>
    (colorScheme.brightness == Brightness.dark)
        ? colorScheme.secondaryContainer.withValues(alpha: 0.25)
        : colorScheme.secondaryContainer.withValues(alpha: 0.50);

Color getHoverColor(BuildContext context, Color baseColor) {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  if (isDark) {
    return baseColor.withValues(alpha: 0.20);
  } else {
    return baseColor.withValues(alpha: 0.10);
  }
}

Color getTerminalLineColor(BuildContext context, String lineType) {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  final colorScheme = Theme.of(context).colorScheme;

  switch (lineType) {
    case 'input':
      return isDark ? Colors.cyan[300]! : colorScheme.primary;
    case 'output':
      return isDark
          ? Colors.grey[300]!
          : colorScheme.onSurface.withValues(alpha: 0.8);
    case 'error':
      return isDark ? Colors.red[400]! : colorScheme.error;
    default:
      return isDark ? Colors.grey[300]! : colorScheme.onSurface;
  }
}
