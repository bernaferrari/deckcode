import 'package:material_ui/material_ui.dart';
import 'package:deckcode/theme/deck_icons.dart';
import 'package:auto_route/auto_route.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:deckcode/terminal/terminal_provider.dart';

/// Shows real session history from TerminalProvider
@RoutePage(name: 'HistoryRoute')
class HistoryScreen extends ConsumerWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(terminalProvider);
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Closed sessions',
          style: TextStyle(fontFamily: 'PlexSans', fontWeight: FontWeight.w600),
        ),
      ),
      body: state.closedSessions.isEmpty
          ? Center(
              child: Text(
                'No closed sessions.',
                style: TextStyle(
                  fontFamily: 'PlexSans',
                  color: colorScheme.onSurface.withValues(alpha: 0.5),
                ),
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: state.closedSessions.length,
              itemBuilder: (context, index) {
                final session = state.closedSessions[index];

                return Card(
                  margin: const EdgeInsets.only(bottom: 8),

                  child: ListTile(
                    leading: DeckIcon(
                      session.isConnected ? DeckGlyph.check : DeckGlyph.laptop,
                      size: 18,
                      color: colorScheme.onSurfaceVariant,
                    ),
                    title: Text(
                      session.displayTitle,
                      style: TextStyle(
                        fontFamily: 'PlexSans',
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    subtitle: Text(
                      session.workingDirectory ?? session.name,
                      style: TextStyle(
                        fontFamily: 'PlexMono',
                        fontSize: 12,
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                    trailing: IconButton(
                      tooltip: 'Delete permanently',
                      icon: const DeckIcon(DeckGlyph.trash, size: 18),
                      onPressed: () async {
                        final confirmed = await showDialog<bool>(
                          context: context,
                          builder: (ctx) => AlertDialog(
                            title: const Text('Delete this conversation?'),
                            content: Text(session.displayTitle),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.pop(ctx, false),
                                child: const Text('Cancel'),
                              ),
                              TextButton(
                                onPressed: () => Navigator.pop(ctx, true),
                                child: const Text('Delete'),
                              ),
                            ],
                          ),
                        );
                        if (confirmed == true && context.mounted) {
                          ref
                              .read(terminalProvider.notifier)
                              .deleteClosedSession(session.id);
                        }
                      },
                    ),
                    onTap: () {
                      ref
                          .read(terminalProvider.notifier)
                          .reopenSession(session.id);
                      context.router.maybePop();
                    },
                  ),
                );
              },
            ),
    );
  }
}
