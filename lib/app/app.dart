import 'package:beamer/beamer.dart';
import 'package:dev_cleaner/app/cubit/home_cubit.dart';
import 'package:dev_cleaner/app/cubit/process_cubit.dart';
import 'package:flex_color_scheme/flex_color_scheme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_fonts/google_fonts.dart';

import '../details/details_page.dart';
import '../home_page.dart';
import 'cubit/detail_cubit.dart';

class App extends StatelessWidget {
  const App({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider(create: (_) => HomeCubit()),
        BlocProvider(create: (_) => DetailCubit()),
        BlocProvider(create: (_) => ProcessCubit()),
      ],
      child: AppView(),
    );
  }
}

final routerDelegate = BeamerDelegate(
  locationBuilder: RoutesLocationBuilder(
    routes: {
      // Return either Widgets or BeamPages if more customization is needed
      '/': (context, state, data) => HomePage(),
      '/details': (context, state, data) => DetailsPage(),
    },
  ),
);

class AppView extends StatelessWidget {
  AppView({Key? key}) : super(key: key);

  // This widget is the root of your application.
  @override
  Widget build(BuildContext context) {
    final textTheme = TextTheme(
      labelSmall: GoogleFonts.ibmPlexMono(),
      bodyMedium: GoogleFonts.ibmPlexMono(),
      bodyLarge: GoogleFonts.inter(),
      titleLarge: GoogleFonts.rubik(),
      headlineSmall: GoogleFonts.rubikMonoOne(),
    );

    return MaterialApp.router(
      routeInformationParser: BeamerParser(),
      routerDelegate: routerDelegate,
      theme: getFlexThemeData(Brightness.light, textTheme: textTheme),
      darkTheme: getFlexThemeData(Brightness.dark, textTheme: textTheme),
    );
  }
}

final double defaultBorderRadius = 16;

ThemeData getFlexThemeData(
  Brightness brightness, {
  ColorScheme? colorScheme,
  TextTheme? textTheme,
}) {
  if (brightness == Brightness.light) {
    return FlexThemeData.light(
      useSubThemes: true,
      colors: (colorScheme != null)
          ? FlexSchemeColor(
              primary: colorScheme.primary,
              primaryVariant: colorScheme.primaryContainer,
              secondary: colorScheme.secondary,
              secondaryVariant: colorScheme.secondaryContainer,
              error: colorScheme.error,
            )
          : null,
      scheme: (colorScheme != null) ? null : FlexScheme.hippieBlue,
      subThemesData: FlexSubThemesData(
        defaultRadius: defaultBorderRadius,
        buttonMinSize: const Size(48, 48),
      ),
      surfaceMode: FlexSurfaceMode.highBackgroundLowScaffold,
      visualDensity: VisualDensity.standard,
      textTheme: textTheme,
    ).copyWith(colorScheme: colorScheme);
  } else {
    return FlexThemeData.dark(
      useSubThemes: true,
      colors: (colorScheme != null)
          ? FlexSchemeColor(
              primary: colorScheme.primary,
              primaryVariant: colorScheme.primaryContainer,
              secondary: colorScheme.secondary,
              secondaryVariant: colorScheme.secondaryContainer,
              error: colorScheme.error,
            )
          : FlexSchemeColor(
              primary: Colors.white,
              primaryVariant: Colors.white,
              secondary: Colors.white,
              secondaryVariant: Colors.white,
              error: Colors.red,
            ),
      subThemesData: FlexSubThemesData(
        defaultRadius: 16,
        buttonMinSize: const Size(48, 48),
      ),
      surfaceMode: FlexSurfaceMode.highBackgroundLowScaffold,
      visualDensity: VisualDensity.standard,
      textTheme: textTheme,
    ).copyWith(colorScheme: colorScheme);
  }
}

class ErrorScreen extends StatelessWidget {
  final Exception? exception;

  const ErrorScreen(this.exception, {Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Container();
  }
}
