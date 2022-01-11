import 'package:beamer/beamer.dart';
import 'package:dev_cleaner/app/cubit/home_cubit.dart';
import 'package:dev_cleaner/app/cubit/process_cubit.dart';
import 'package:dev_cleaner/home/home_panel.dart';
import 'package:flex_color_scheme/flex_color_scheme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_fonts/google_fonts.dart';

import '../details/details_screen.dart';
import '../details/terminal_panel.dart';
import '../tailwind_colors.dart';
import '../util.dart';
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

// LOCATIONS
class LeftLocation extends BeamLocation<BeamState> {
  final Color containerColor;

  LeftLocation(
    RouteInformation routeInformation, {
    required this.containerColor,
  }) : super(routeInformation);

  @override
  List<String> get pathPatterns => ['/home/:details'];

  @override
  List<BeamPage> buildPages(BuildContext context, BeamState state) {
    return [
      BeamPage(
        key: ValueKey('homeScreen'),
        title: 'Home',
        type: BeamPageType.noTransition,
        child: HomePanel(containerColor: containerColor),
      ),
      if (state.pathParameters.containsKey('details'))
        BeamPage(
          key: ValueKey('details'),
          // title: books.firstWhere((book) =>
          // book['id'] == state.pathParameters['bookId'])['title'],
          child: DetailsScreen(),
        ),
    ];
  }
}

class RightLocation extends BeamLocation<BeamState> {
  final Color containerColor;

  RightLocation(
    RouteInformation routeInformation, {
    required this.containerColor,
  }) : super(routeInformation);

  @override
  List<String> get pathPatterns => ['/terminal/:settings'];

  @override
  List<BeamPage> buildPages(BuildContext context, BeamState state) => [
        BeamPage(
          key: ValueKey('terminal'),
          title: 'Terminal',
          type: BeamPageType.noTransition,
          child: TerminalPanel(containerColor: containerColor),
        ),
        if (state.pathParameters.containsKey('settings'))
          BeamPage(
            key: ValueKey('settings'),
            child: DetailsScreen(),
          ),
      ];
}

class AppScreen extends StatefulWidget {
  const AppScreen({Key? key}) : super(key: key);

  @override
  _AppScreenState createState() => _AppScreenState();
}

class _AppScreenState extends State<AppScreen> {
  late final ColorScheme colorScheme =
      getColorScheme(context, AppColorsEnum.stone);

  late final Color containerColor = (colorScheme.brightness == Brightness.dark)
      ? colorScheme.secondaryContainer.withOpacity(0.07)
      : Color.alphaBlend(
          Colors.black.withOpacity(0.85), colorScheme.secondaryContainer);

  late final leftRouterDelegate = BeamerDelegate(
    initialPath: '/home',
    locationBuilder: (routeInformation, _) {
      if (routeInformation.location!.contains('home')) {
        return LeftLocation(
          routeInformation,
          containerColor: containerColor,
        );
      }
      return NotFound(path: routeInformation.location!);
    },
  );

  late final rightRouterDelegate = BeamerDelegate(
    initialPath: '/terminal',
    updateFromParent: false,
    locationBuilder: (routeInformation, _) {
      if (routeInformation.location!.contains('terminal')) {
        return RightLocation(
          routeInformation,
          containerColor: containerColor,
        );
      }
      return NotFound(path: routeInformation.location!);
    },
  );

  void _setStateListener() => setState(() {});

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    Beamer.of(context).addListener(_setStateListener);
  }

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: getFlexThemeData(
        Theme.of(context).brightness,
        colorScheme: colorScheme,
        textTheme: Theme.of(context).textTheme,
      ),
      child: Scaffold(
        body: Row(
          children: [
            Expanded(child: Beamer(routerDelegate: leftRouterDelegate)),
            Expanded(child: Beamer(routerDelegate: rightRouterDelegate)),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    Beamer.of(context).removeListener(_setStateListener);
    super.dispose();
  }
}

final routerDelegate = BeamerDelegate(
  initialPath: '/home',
  locationBuilder: RoutesLocationBuilder(
    routes: {
      '*': (context, state, data) => AppScreen(),
    },
  ),
  // locationBuilder: RoutesLocationBuilder(
  //   routes: {
  //     // Return either Widgets or BeamPages if more customization is needed
  //     '/': (context, state, data) => HomeScreen(),
  //     '/details': (context, state, data) => DetailsScreen(),
  //   },
  // ),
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
