import 'package:dev_cleaner/terminal/views/terminal_page.dart';
import 'package:flex_color_scheme/flex_color_scheme.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class App extends StatelessWidget {
  const App({super.key});

  @override
  Widget build(BuildContext context) {
    // We can keep global providers here if needed later, but for now TerminalPage handles its own Bloc.
    return const AppView();
  }
}

class AppView extends StatelessWidget {
  const AppView({super.key});

  @override
  Widget build(BuildContext context) {
    final textTheme = TextTheme(
      labelSmall: GoogleFonts.ibmPlexMono(),
      bodyMedium: GoogleFonts.ibmPlexMono(),
      bodyLarge: GoogleFonts.inter(),
      titleLarge: GoogleFonts.rubik(),
      headlineSmall: GoogleFonts.rubikMonoOne(),
    );

    return MaterialApp(
      title: 'Agentic TermUX',
      debugShowCheckedModeBanner: false,
      theme: getFlexThemeData(Brightness.light, textTheme: textTheme),
      darkTheme: getFlexThemeData(Brightness.dark, textTheme: textTheme),
      themeMode: ThemeMode.system,
      home: const TerminalPage(),
    );
  }
}

final double defaultBorderRadius = 16;

ThemeData getFlexThemeData(
  Brightness brightness, {
  ColorScheme? colorScheme,
  TextTheme? textTheme,
}) {
  // Use a modern scheme - DeepBlue or consistent with "Agentic" feel
  const scheme = FlexScheme.deepBlue;

  if (brightness == Brightness.light) {
    return FlexThemeData.light(
      scheme: scheme,
      subThemesData: const FlexSubThemesData(
        defaultRadius: 12,
        buttonMinSize: Size(48, 48),
        inputDecoratorBorderType: FlexInputBorderType.outline,
        inputDecoratorUnfocusedBorderIsColored: false,
      ),
      keyColors: const FlexKeyColors(useSecondary: true, useTertiary: true),
      visualDensity: VisualDensity.standard,
      textTheme: textTheme,
    );
  } else {
    return FlexThemeData.dark(
      scheme: scheme,
      subThemesData: const FlexSubThemesData(
        defaultRadius: 12,
        buttonMinSize: Size(48, 48),
        inputDecoratorBorderType: FlexInputBorderType.outline,
        inputDecoratorUnfocusedBorderIsColored: false,
      ),
      keyColors: const FlexKeyColors(useSecondary: true, useTertiary: true),
      visualDensity: VisualDensity.standard,
      textTheme: textTheme,
    );
  }
}
