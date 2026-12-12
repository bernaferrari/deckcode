import '../terminal/close_session.dart';
import 'dart:ui' show AppExitResponse;

import '../settings/settings_screen.dart';
import '../settings/updates.dart';
import 'keyboard_shortcuts_dialog.dart';
import 'package:flutter/services.dart';
import 'package:auto_route/auto_route.dart';
import 'package:deckcode/app/router/app_router.dart';
import 'package:deckcode/app/settings_provider.dart';

import 'package:material_ui/material_ui.dart';
import 'package:deckcode/theme/app_type.dart';
import 'package:deckcode/card_mode/card_visuals.dart';
import 'package:deckcode/card_mode/table_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:deckcode/terminal/terminal_provider.dart';
import 'package:deckcode/app/layout_provider.dart';
import 'package:deckcode/app/keyboard_shortcuts.dart';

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

  // Global focus node for keyboard shortcuts
  final _focusNode = FocusNode();
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    void flush() => ref.read(terminalProvider.notifier).flushSessions();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Updates.onLaunch(context);
    });
    _lifecycle = AppLifecycleListener(
      onInactive: flush,
      onExitRequested: () async {
        if (!await confirmDiscard(
          context,
          ref.read(terminalProvider).sessions,
          quitting: true,
        )) {
          return AppExitResponse.cancel;
        }
        while (true) {
          if (!mounted) return AppExitResponse.cancel;
          if (ref.read(terminalProvider.notifier).flushSessions()) break;
          final choice = await showDialog<String>(
            context: context,
            builder: (ctx) => AlertDialog(
              title: const Text('Couldn’t save sessions'),
              content: const Text(
                'Recent messages, drafts and queued requests may be lost if you quit now.',
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx, 'cancel'),
                  child: const Text('Cancel'),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(ctx, 'quit'),
                  child: const Text('Quit without saving'),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(ctx, 'retry'),
                  child: const Text('Retry'),
                ),
              ],
            ),
          );
          if (choice == 'quit') break;
          if (choice != 'retry') return AppExitResponse.cancel;
        }
        return AppExitResponse.exit;
      },
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _handleNewSession() {
    ref.read(terminalProvider.notifier).createSession('New session');
  }

  void _handleCloseSession() {
    final state = ref.read(terminalProvider);
    requestCloseSession(ref, state.activeSessionId);
  }

  void _handleToggleSidebar() {
    ref.read(layoutProvider.notifier).toggleSidebar();
  }

  void _handlePrevSession() {
    final state = ref.read(terminalProvider);
    final currentIndex = state.sessions.indexWhere(
      (s) => s.id == state.activeSessionId,
    );
    if (currentIndex > 0) {
      ref
          .read(terminalProvider.notifier)
          .switchSession(state.sessions[currentIndex - 1].id);
    }
  }

  void _handleNextSession() {
    final state = ref.read(terminalProvider);
    final currentIndex = state.sessions.indexWhere(
      (s) => s.id == state.activeSessionId,
    );
    if (currentIndex < state.sessions.length - 1) {
      ref
          .read(terminalProvider.notifier)
          .switchSession(state.sessions[currentIndex + 1].id);
    }
  }

  void _ask(String prompt) {
    final id = ref.read(cardTableProvider).selectedAgentId;
    final agent = ref
        .read(settingsProvider)
        .enabledAgents
        .where((a) => a.id == id)
        .firstOrNull;
    ref
        .read(cardTableControllerProvider)
        .playCustomPrompt(prompt, resolvedAgent: agent);
  }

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

    return Focus(
      focusNode: _focusNode,
      autofocus: true,
      child: CallbackShortcuts(
        bindings: {
          // Session Management
          AppShortcuts.newSession: _handleNewSession,
          AppShortcuts.closeSession: _handleCloseSession,

          // Navigation
          AppShortcuts.settings: () => showSettingsDialog(context),
          const SingleActivator(
            LogicalKeyboardKey.slash,
            meta: true,
            shift: true,
          ): () =>
              KeyboardShortcutsDialog.show(context),
          AppShortcuts.toggleSidebar: _handleToggleSidebar,
          AppShortcuts.prevSession: _handlePrevSession,
          AppShortcuts.nextSession: _handleNextSession,

          // Quick Actions
          AppShortcuts.review: () =>
              _ask('Review the current changes for bugs and regressions.'),
          AppShortcuts.compact: () => _ask(
            'Summarize our conversation and list the decisions and open work.',
          ),
        },
        child: Scaffold(
          backgroundColor: colorScheme.surface,
          body: Container(
            color: colorScheme.surface,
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
      ),
    );
  }
}

class AppView extends ConsumerWidget {
  const AppView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    // The table cloth sets the whole room: the felt and every surface around
    // it. The app is always dark, since that is what the table is made for.
    final cloth = TableCloth
        .all[settings.selectedColorIndex.clamp(0, TableCloth.all.length - 1)];
    CardVisuals.cloth = cloth;

    const textTheme = TextTheme(labelSmall: TextStyle(fontFamily: 'PlexMono'));
    final theme = _buildTheme(Brightness.dark, cloth, textTheme);

    return MaterialApp(
      title: 'Deckcode',
      debugShowCheckedModeBanner: false,
      home: const AppScreen(),
      themeMode: ThemeMode.dark,
      theme: theme,
      darkTheme: theme,
    );
  }

  ThemeData _buildTheme(
    Brightness brightness,
    TableCloth cloth,
    TextTheme textTheme,
  ) {
    const chalk = Color(0xFFEEE7D5);
    Color dark(double t) => Color.lerp(cloth.feltDeep, Colors.black, t)!;
    // Surfaces step up from the cloth's darkest felt so the sidebar, chat
    // and card table read as one room.
    final colorScheme =
        ColorScheme.fromSeed(
          seedColor: cloth.felt,
          brightness: Brightness.dark,
        ).copyWith(
          surface: dark(0.42),
          surfaceContainerLowest: dark(0.55),
          surfaceContainerLow: dark(0.36),
          surfaceContainer: dark(0.28),
          surfaceContainerHigh: dark(0.18),
          surfaceContainerHighest: dark(0.06),
          onSurface: chalk,
          onSurfaceVariant: Color.lerp(chalk, cloth.felt, 0.3),
          outline: Color.lerp(cloth.felt, chalk, 0.22),
          outlineVariant: Color.lerp(dark(0.2), chalk, 0.08),
          primary: chalk,
          onPrimary: const Color(0xFF1D1B18),
          primaryContainer: cloth.feltLight,
          onPrimaryContainer: chalk,
          secondaryContainer: cloth.felt,
          onSecondaryContainer: chalk,
        );

    // Controls share one corner and a comfortable minimum target.
    const radius = BorderRadius.all(Radius.circular(6));
    const shape = RoundedRectangleBorder(borderRadius: radius);
    final buttonStyle = ButtonStyle(
      minimumSize: const WidgetStatePropertyAll(Size(40, 40)),
      shape: const WidgetStatePropertyAll(shape),
    );
    final base = ThemeData(
      brightness: brightness,
      colorScheme: colorScheme,
      fontFamily: 'PlexSans',
      textTheme: textTheme,
      visualDensity: VisualDensity.standard,
      filledButtonTheme: FilledButtonThemeData(style: buttonStyle),
      outlinedButtonTheme: OutlinedButtonThemeData(style: buttonStyle),
      textButtonTheme: TextButtonThemeData(style: buttonStyle),
      elevatedButtonTheme: ElevatedButtonThemeData(style: buttonStyle),
      inputDecorationTheme: const InputDecorationThemeData(
        border: OutlineInputBorder(borderRadius: radius),
      ),
      popupMenuTheme: const PopupMenuThemeData(shape: shape),
      chipTheme: const ChipThemeData(shape: shape),
    );

    return base.copyWith(
      colorScheme: colorScheme,
      scaffoldBackgroundColor: colorScheme.surface,
      textTheme: base.textTheme.apply(fontFamilyFallback: AppType.fallback),
      primaryTextTheme: base.primaryTextTheme.apply(
        fontFamilyFallback: AppType.fallback,
      ),
      // One quiet tooltip everywhere: dark ink, chalk text, a soft shadow.
      tooltipTheme: TooltipThemeData(
        waitDuration: const Duration(milliseconds: 450),
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
        textStyle: const TextStyle(
          fontFamily: 'PlexSans',
          fontSize: 12,
          height: 1.4,
          color: Color(0xFFEEE7D5),
        ),
        decoration: BoxDecoration(
          color: const Color(0xFF0B1712),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: const Color(0x1FEEE7D5)),
          boxShadow: const [
            BoxShadow(
              color: Color(0x66000000),
              blurRadius: 12,
              offset: Offset(0, 4),
            ),
          ],
        ),
      ),
    );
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
