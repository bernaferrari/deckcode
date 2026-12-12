import 'package:deckcode/card_mode/shell_provider.dart';
import 'package:deckcode/card_mode/table_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:deckcode/terminal/terminal_provider.dart';

import 'package:deckcode/terminal/close_session.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<(ProviderContainer, Terminal)> start() async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    container.read(terminalProvider);
    await Future<void>.delayed(Duration.zero);
    return (container, container.read(terminalProvider.notifier));
  }

  testWidgets('closing a queue requires explicit discard', (tester) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    container.listen(terminalProvider, (_, _) {});
    final terminal = container.read(terminalProvider.notifier);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          home: Consumer(
            builder: (_, ref, _) {
              return TextButton(
                onPressed: () =>
                    requestCloseSession(ref, terminal.activeSession.id),
                child: const Text('Close'),
              );
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final id = terminal.activeSession.id;
    terminal.setWorkspaceActivity(id, agentRunning: true);
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('work in progress from the agent'),
      findsOneWidget,
    );
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(terminal.activeSession.id, id);
    terminal.setWorkspaceActivity(
      id,
      agentRunning: false,
      pending: const PendingWork(
        queue: [
          QueuedPlay(id: 'one', text: 'first'),
          QueuedPlay(id: 'two', text: 'second'),
        ],
      ),
    );
    for (final action in ['Cancel', 'Discard and close']) {
      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();
      expect(find.textContaining('2 queued requests'), findsOneWidget);
      await tester.tap(find.text(action));
      await tester.pumpAndSettle();
      if (action == 'Cancel') expect(terminal.activeSession.queuedCount, 2);
    }
    expect(terminal.activeSession.id, isNot(id));
    await tester.pump(const Duration(seconds: 2));
  });

  test(
    'preparing a fix keeps selected cards and does not save or send output',
    () async {
      final (c, terminal) = await start();
      final table = c.read(cardTableControllerProvider);
      table.toggleCardSelection('clubs_diff');
      final entry = ShellEntry(
        id: 1,
        command: 'example',
        startedAt: DateTime.now(),
        exitCode: 1,
        output: 'private output',
      );
      expect(table.stageShellEntry(entry), isTrue);
      expect(table.stageShellEntry(entry, fix: true), isTrue);
      final state = c.read(cardTableProvider);
      expect(
        state.selectedCardIds,
        unorderedEquals(['clubs_diff', 'shell_1', 'shell_fix_1']),
      );
      expect(state.progress.forged, isEmpty);
      expect(state.isExecuting, isFalse);
      expect(terminal.activeSession.stagedCards, 3);
    },
  );

  test('switching sessions preserves an unsent hand without a note', () async {
    final (c, terminal) = await start();
    final original = terminal.activeSession.id;
    final table = c.read(cardTableControllerProvider);
    table.toggleCardSelection('clubs_diff');
    expect(terminal.activeSession.stagedCards, 1);
    await terminal.createSession('Second');
    expect(terminal.activeSession.id, isNot(original));
    terminal.switchSession(original);
    expect(c.read(cardTableProvider).selectedCardIds, ['clubs_diff']);
    table.clearSelection();
    expect(terminal.activeSession.isBlank, isTrue);
  });

  test(
    'switching sessions keeps the shell alive and retains its output',
    () async {
      final (c, terminal) = await start();
      final original = terminal.activeSession.id;
      final shell = c.read(shellControllerProvider);
      final running = shell.run('echo example');
      await terminal.createSession('Second');
      expect(terminal.activeSession.id, isNot(original));
      expect((await running)?.output, contains('example'));
      terminal.switchSession(original);
      expect(c.read(shellProvider).entries.single.command, 'echo example');
      shell.clear();
      expect(terminal.activeSession.isBlank, isTrue);
    },
  );

  test('new session over and over reuses one blank session', () async {
    final (container, terminal) = await start();
    await terminal.createSession('New session', workingDirectory: '/a');
    final first = container.read(terminalProvider).activeSessionId;
    await terminal.createSession('New session', workingDirectory: '/a');
    await terminal.createSession('New session', workingDirectory: '/a');
    final state = container.read(terminalProvider);
    expect(state.activeSessionId, first);
    expect(
      state.sessions.where((s) => s.isBlank && s.workingDirectory == '/a'),
      hasLength(1),
    );
  });

  test('a blank session in another folder is replaced, not kept', () async {
    final (container, terminal) = await start();
    await terminal.createSession('New session', workingDirectory: '/a');
    await terminal.createSession('New session', workingDirectory: '/b');
    final sessions = container.read(terminalProvider).sessions;
    expect(sessions.where((s) => s.workingDirectory == '/a'), isEmpty);
    expect(sessions.where((s) => s.workingDirectory == '/b'), hasLength(1));
  });

  test('a named session is kept; leaving a blank one drops it', () async {
    final (container, terminal) = await start();
    await terminal.createSession('New session', workingDirectory: '/a');
    final kept = container.read(terminalProvider).activeSessionId;
    terminal.renameSession(kept, 'Real work');

    await terminal.createSession('New session', workingDirectory: '/a');
    final blank = container.read(terminalProvider).activeSessionId;
    expect(blank, isNot(kept));

    terminal.switchSession(kept);
    final ids = container.read(terminalProvider).sessions.map((s) => s.id);
    expect(ids, contains(kept));
    expect(ids, isNot(contains(blank)));
  });
}
