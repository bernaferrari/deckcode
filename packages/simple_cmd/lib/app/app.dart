import 'package:auto_route/auto_route.dart';
import 'package:simple_cmd/app/router/app_router.dart';
import 'package:simple_cmd/app/settings_provider.dart';

import 'package:flex_color_scheme/flex_color_scheme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter/services.dart';
import 'package:simple_cmd/terminal/terminal_provider.dart';
import 'package:simple_cmd/app/layout_provider.dart';

// Theme seed colors
const List<Color> themeColors = [
  Colors.blue,
  Colors.purple,
  Colors.deepPurple,
  Colors.indigo,
  Colors.teal,
  Colors.green,
  Colors.orange,
  Colors.pink,
  Colors.red,
  Colors.brown,
];

class App extends StatelessWidget {
  const App({super.key});

  @override
  Widget build(BuildContext context) {
    return const ProviderScope(child: AppView());
  }
}

class AppScreen extends ConsumerStatefulWidget {
  const AppScreen({super.key});

  @override
  ConsumerState<AppScreen> createState() => _AppScreenState();
}

class _AppScreenState extends ConsumerState<AppScreen> {
  // Independent Routers
  final _leftRouter = AppRouter();
  final _rightRouter = AppRouter();

  @override
  Widget build(BuildContext context) {
    final isCompact = ref.watch(layoutProvider);
    final colorScheme = Theme.of(context).colorScheme;
    final containerColor = colorScheme.surface;

    final leftConfig = _leftRouter.config(
      deepLinkBuilder: (_) =>
          DeepLink([HomeRoute(containerColor: containerColor)]),
    );
    final rightConfig = _rightRouter.config(
      deepLinkBuilder: (_) =>
          DeepLink([TerminalRoute(containerColor: containerColor)]),
    );

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.keyN, meta: true): () {
          ref
              .read(terminalProvider.notifier)
              .createSession('New Chat', command: null);
        },
      },
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                colorScheme.surface,
                colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
                colorScheme.primaryContainer.withValues(alpha: 0.2),
              ],
              stops: const [0.0, 0.7, 1.0],
            ),
          ),
          child: Row(
            children: [
              // Sidebar Region
              AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeInOut,
                width: isCompact ? 72 : 280,
                child: Router.withConfig(config: leftConfig),
              ),

              // Terminal Region
              Expanded(child: Router.withConfig(config: rightConfig)),
            ],
          ),
        ),
      ),
    );
  }
}

class AppView extends ConsumerWidget {
  const AppView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final seedColor =
        themeColors[settings.selectedColorIndex.clamp(
          0,
          themeColors.length - 1,
        )];

    final textTheme = TextTheme(
      labelSmall: GoogleFonts.ibmPlexMono(),
      bodyMedium: GoogleFonts.ibmPlexMono(),
      bodyLarge: GoogleFonts.inter(),
      titleLarge: GoogleFonts.rubik(),
      headlineSmall: GoogleFonts.rubikMonoOne(),
    );

    return MaterialApp(
      home: const AppScreen(),
      themeMode: settings.themeMode,
      theme: _buildTheme(Brightness.light, seedColor, textTheme),
      darkTheme: _buildTheme(Brightness.dark, seedColor, textTheme),
    );
  }

  ThemeData _buildTheme(
    Brightness brightness,
    Color seedColor,
    TextTheme textTheme,
  ) {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: seedColor,
      brightness: brightness,
    );

    if (brightness == Brightness.light) {
      return FlexThemeData.light(
        colors: FlexSchemeColor(
          primary: colorScheme.primary,
          secondary: colorScheme.secondary,
          error: colorScheme.error,
        ),
        subThemesData: const FlexSubThemesData(
          defaultRadius: 16,
          buttonMinSize: Size(48, 48),
        ),
        surfaceMode: FlexSurfaceMode.highBackgroundLowScaffold,
        visualDensity: VisualDensity.standard,
        textTheme: textTheme,
      ).copyWith(colorScheme: colorScheme);
    } else {
      return FlexThemeData.dark(
        colors: FlexSchemeColor(
          primary: colorScheme.primary,
          secondary: colorScheme.secondary,
          error: colorScheme.error,
        ),
        subThemesData: const FlexSubThemesData(
          defaultRadius: 16,
          buttonMinSize: Size(48, 48),
        ),
        surfaceMode: FlexSurfaceMode.highBackgroundLowScaffold,
        visualDensity: VisualDensity.standard,
        textTheme: textTheme,
      ).copyWith(colorScheme: colorScheme);
    }
  }
}

class ErrorScreen extends StatelessWidget {
  final Exception? exception;

  const ErrorScreen(this.exception, {super.key});

  @override
  Widget build(BuildContext context) {
    return Container();
  }
}
