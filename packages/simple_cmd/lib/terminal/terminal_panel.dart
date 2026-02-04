import 'package:auto_route/auto_route.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:simple_cmd/terminal/terminal_provider.dart';
import 'package:simple_cmd/terminal/widgets/smart_command_input.dart';
import 'package:simple_cmd/terminal/widgets/output_renderer.dart';
import 'package:simple_cmd/card_mode/suggestion_tray.dart';
import 'package:simple_cmd/card_mode/suggestion_provider.dart';
import 'package:simple_cmd/card_mode/queue_builder.dart';

@RoutePage(name: 'TerminalRoute')
class TerminalPanel extends ConsumerWidget {
  final Color containerColor;
  const TerminalPanel({super.key, required this.containerColor});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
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
          // Output Renderer (handles WelcomeScreen if history is empty)
          const Expanded(child: OutputRenderer()),

          // Suggestion tray after agent responses
          if (history.isNotEmpty && hasSuggestions)
            SuggestionTray(
              onCardSelected: (card) async {
                // Clear suggestions and execute the card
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

          // Only show bottom input if we are NOT in the Welcome Screen state (history is empty)
          // Because Welcome Screen has its own input.
          if (history.isNotEmpty)
            SmartCommandInput(workingDirectory: workingDirectory),
        ],
      ),
    );
  }
}
