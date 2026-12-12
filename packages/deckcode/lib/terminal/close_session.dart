import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import '../card_mode/table_dialog.dart';
import 'models/session.dart' show Session;
import 'terminal_provider.dart';

Future<void> requestCloseSession(WidgetRef ref, String id) async {
  final session = ref
      .read(terminalProvider)
      .sessions
      .where((s) => s.id == id)
      .firstOrNull;
  if (session == null) return;
  final context = ref.context;
  if (session.hasTransientWork && !await confirmDiscard(context, [session])) {
    return;
  }
  if (context.mounted) {
    ref.read(terminalProvider.notifier).closeSession(id);
  }
}

Future<bool> confirmDiscard(
  BuildContext context,
  List<Session> sessions, {
  bool quitting = false,
}) async {
  final queued = sessions.fold(
    0,
    (n, s) =>
        n +
        (quitting
            ? s.pending.queue.where((play) => !play.recoverable).length
            : s.queuedCount),
  );
  final cards = sessions.fold(
    0,
    (n, s) => n + (quitting && s.pending.canSaveHand ? 0 : s.stagedCards),
  );
  final items = [
    if (sessions.any((s) => s.agentRunning)) 'work in progress from the agent',
    if (queued > 0) '$queued queued ${queued == 1 ? "request" : "requests"}',
    if (cards > 0) '$cards selected ${cards == 1 ? "card" : "cards"}',
    if (sessions.any((s) => s.hasShellWork))
      'terminal output and any running commands',
  ];
  if (items.isEmpty) return true;
  return await showDialog<bool>(
        context: context,
        builder: (ctx) => TableDialog(
          title: Text(quitting ? 'Quit Deckcode?' : 'Close session?'),
          content: SizedBox(
            width: 380,
            child: Text(
              'You’ll lose ${items.join(", ")}. ${quitting ? "Saved queues will reopen paused." : "The conversation and typed draft stay in history."}',
            ),
          ),
          actions: [
            TextButton(
              autofocus: true,
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(quitting ? 'Discard and quit' : 'Discard and close'),
            ),
          ],
        ),
      ) ??
      false;
}
