import 'package:auto_route/auto_route.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:simple_cmd/terminal/terminal_provider.dart';
import 'package:simple_cmd/terminal/widgets/smart_command_input.dart';
import 'package:simple_cmd/terminal/widgets/output_renderer.dart';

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

    return Container(
      color: theme.colorScheme.surface,
      child: Column(
        children: [
          // Output Renderer (handles WelcomeScreen if history is empty)
          const Expanded(child: OutputRenderer()),

          // Only show bottom input if we are NOT in the Welcome Screen state (history is empty)
          // Because Welcome Screen has its own input.
          if (history.isNotEmpty)
            SmartCommandInput(workingDirectory: workingDirectory),
        ],
      ),
    );
  }
}
