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
        leading: const CloseButton(),
        title: Text(
          'Closed sessions',
          style: TextStyle(fontFamily: 'PlexSans', fontWeight: FontWeight.w600),
        ),
      ),
      body: state.closedSessions.isEmpty
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Sessions you close will appear here.',
                    style: TextStyle(
                      fontFamily: 'PlexSans',
                      color: colorScheme.onSurface.withValues(alpha: 0.5),
                    ),
                  ),
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Back to table'),
                  ),
                ],
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: state.closedSessions.length,
              itemBuilder: (context, index) {
                final session = state
                    .closedSessions[state.closedSessions.length - 1 - index];

                void reopen() {
                  ref.read(terminalProvider.notifier).reopenSession(session.id);
                  Navigator.of(context).pop();
                }

                return Card(
                  margin: const EdgeInsets.only(bottom: 8),

                  child: ListTile(
                    leading: Tooltip(
                      message: 'Reopen session',
                      child: DeckIcon(
                        DeckGlyph.clock,
                        size: 18,
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                    title: Text(
                      session.displayTitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'PlexSans',
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    subtitle: Text(
                      session.workingDirectory ?? session.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'PlexMono',
                        fontSize: 12,
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        TextButton(
                          onPressed: reopen,
                          child: const Text('Reopen'),
                        ),
                        IconButton(
                          tooltip: 'Delete permanently',
                          icon: const DeckIcon(DeckGlyph.trash, size: 18),
                          onPressed: () async {
                            final confirmed = await showDialog<bool>(
                              context: context,
                              builder: (ctx) => AlertDialog(
                                title: const Text(
                                  'Permanently delete this session?',
                                ),
                                content: Text(
                                  '“${session.displayTitle}” and its history will be removed.',
                                ),
                                actions: [
                                  TextButton(
                                    onPressed: () => Navigator.pop(ctx, false),
                                    child: const Text('Cancel'),
                                  ),
                                  TextButton(
                                    onPressed: () => Navigator.pop(ctx, true),
                                    child: const Text('Delete permanently'),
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
                      ],
                    ),
                    onTap: reopen,
                  ),
                );
              },
            ),
    );
  }
}
