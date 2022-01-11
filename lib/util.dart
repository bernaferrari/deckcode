import 'package:dev_cleaner/tailwind_colors.dart';
import 'package:flutter/material.dart';

ColorScheme getColorScheme(BuildContext context,
    [AppColorsEnum tailwindColor = AppColorsEnum.stone]) {
  return ColorScheme.fromSeed(
    seedColor: appColorsMap[tailwindColor]![500]!,
    brightness: Theme.of(context).brightness,
  ).copyWith(
    background: Color.alphaBlend(
        appColorsMap[AppColorsEnum.gray]![900]!.withOpacity(0.90),
        appColorsMap[tailwindColor]![900]!),
  );
}

Color getContainerColor(ColorScheme colorScheme) =>
    (colorScheme.brightness == Brightness.dark)
        ? colorScheme.secondaryContainer.withOpacity(0.07)
        : Color.alphaBlend(
            Colors.black.withOpacity(0.85), colorScheme.secondaryContainer);
