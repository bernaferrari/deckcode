import 'session_workspace.dart';
import 'package:auto_route/auto_route.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:deckcode/card_mode/card_mode_provider.dart';
import 'package:deckcode/card_mode/card_mode_screen.dart';
import 'package:deckcode/card_mode/queue_builder.dart';
import 'package:deckcode/card_mode/suggestion_provider.dart';
import 'package:deckcode/card_mode/suggestion_tray.dart';
import 'package:deckcode/terminal/terminal_provider.dart';
import 'package:deckcode/terminal/widgets/output_renderer.dart';
import 'package:deckcode/terminal/widgets/smart_command_input.dart';

@RoutePage(name: 'TerminalRoute')
class TerminalPanel extends ConsumerWidget {
  final Color containerColor;
  const TerminalPanel({super.key, required this.containerColor});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isCardMode = ref.watch(cardModeProvider);
    if (isCardMode) {
      return CardModeScreen(
        key: ValueKey(ref.watch(activeWorkspaceProvider)),
        onExitCardMode: () => ref.read(cardModeProvider.notifier).disable(),
      );
    }

    final theme = Theme.of(context);
    final activeSession = ref.watch(
      terminalProvider.select((s) {
        return s.sessions.firstWhere((sess) => sess.id == s.activeSessionId);
      }),
    );
    final history = activeSession.history;
    final workingDirectory = activeSession.workingDirectory;
    final suggestions = ref.watch(cardSuggestionsProvider);
    final hasSuggestions = suggestions.suggestions.isNotEmpty;

    return Container(
      color: theme.colorScheme.surface,
      child: Column(
        children: [
          // Quick return bar back to the Deckcode Card Table
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(
                  color: theme.colorScheme.outlineVariant.withValues(
                    alpha: 0.2,
                  ),
                ),
              ),
            ),
            child: Row(
              children: [
                Text(
                  activeSession.name,
                  style: TextStyle(
                    fontFamily: 'PlexSans',
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: theme.colorScheme.onSurface,
                  ),
                ),
                const Spacer(),
                TextButton(
                  onPressed: () => ref.read(cardModeProvider.notifier).enable(),
                  style: TextButton.styleFrom(
                    foregroundColor: theme.colorScheme.onSurfaceVariant,
                    textStyle: const TextStyle(
                      fontFamily: 'PlexSans',
                      fontSize: 12.5,
                    ),
                  ),
                  child: const Text('Card table'),
                ),
              ],
            ),
          ),

          // Output Renderer (handles WelcomeScreen if history is empty)
          const Expanded(child: OutputRenderer()),

          // Suggestion tray after agent responses
          if (history.isNotEmpty && hasSuggestions)
            SuggestionTray(
              onCardSelected: (card) async {
                ref.read(cardSuggestionsProvider.notifier).clear();
                await ref
                    .read(terminalProvider.notifier)
                    .submitCommand(card.prompt);
              },
              onOpenQueue: () {
                showQueueBuilder(
                  context,
                  onExecuteCard: (card) async {
                    await ref
                        .read(terminalProvider.notifier)
                        .submitCommand(card.prompt);
                  },
                );
              },
            ),

          if (history.isNotEmpty)
            SmartCommandInput(workingDirectory: workingDirectory),
        ],
      ),
    );
  }
}
