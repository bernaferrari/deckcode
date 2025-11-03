import 'package:dev_cleaner/tailwind_colors.dart';
import 'package:flutter/material.dart';

ColorScheme getColorScheme(BuildContext context,
    [AppColorsEnum tailwindColor = AppColorsEnum.stone]) {
  return ColorScheme.fromSeed(
    seedColor: appColorsMap[tailwindColor]![500]!,
    brightness: Theme.of(context).brightness,
  ).copyWith(
    background: Theme.of(context).brightness == Brightness.dark
        ? Color.alphaBlend(
            appColorsMap[AppColorsEnum.gray]![900]!.withValues(alpha: 0.90),
            appColorsMap[tailwindColor]![900]!)
        : Colors.white,
  );
}

Color getContainerColor(ColorScheme colorScheme) =>
    (colorScheme.brightness == Brightness.dark)
        ? colorScheme.secondaryContainer.withValues(alpha: 0.15)
        : colorScheme.secondaryContainer.withValues(alpha: 0.50);
