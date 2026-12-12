import 'dart:convert';
import 'dart:io';
import 'package:acp_client/acp_client.dart' show AgentConfig;
import 'package:deckcode/card_mode/card_deck.dart';
import 'package:deckcode/card_mode/shell_provider.dart';
import 'package:deckcode/card_mode/table_provider.dart';
import 'package:deckcode/card_mode/repo_radar.dart';
import 'package:deckcode/terminal/session_store.dart';
import 'package:deckcode/terminal/terminal_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqlite3/sqlite3.dart';

void main() {
  late SessionStore store;
  late ProviderContainer c;
  late Terminal terminal;
  Future<void> start() async {
    c = ProviderContainer(
      overrides: [sessionStoreProvider.overrideWithValue(store)],
    );
    c.listen(terminalProvider, (_, _) {});
    terminal = c.read(terminalProvider.notifier);
    await Future<void>.delayed(Duration.zero);
  }

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    store = SessionStore(sqlite3.openInMemory());
    await start();
  });
  tearDown(() {
    c.dispose();
    store.close();
  });

  test('a failed save retains its snapshot for retry', () {
    final db = sqlite3.openInMemory();
    final retryStore = SessionStore(db);
    final scope = ProviderContainer(
      overrides: [sessionStoreProvider.overrideWithValue(retryStore)],
    );
    final notifier = scope.read(terminalProvider.notifier);
    db.execute('PRAGMA query_only = ON');
    notifier.setDraft(notifier.activeSession.id, 'Keep this');
    expect(notifier.flushSessions(), isFalse);
    db.execute('PRAGMA query_only = OFF');
    expect(notifier.flushSessions(), isTrue);
    expect(retryStore.load().open.single.draft, 'Keep this');
    scope.dispose();
    retryStore.close();
  });

  test(
    'reordering a hand survives restart even without a conversation',
    () async {
      final table = c.read(cardTableControllerProvider);
      await table.reload();
      table.placeCard('clubs_diff', 0);
      table.placeCard('spades_fix', 1);
      table.placeCard('clubs_diff', 3);
      final slots = c.read(cardTableProvider).slotIds;
      expect(slots.last, 'clubs_diff');
      c.dispose();
      await start();
      await c.read(cardTableControllerProvider).reload();
      expect(c.read(cardTableProvider).slotIds, slots);
      expect(terminal.activeSession.stagedCards, 2);
      c.read(cardTableControllerProvider).clearSelection();
      terminal.flushSessions();
      expect(store.load().open, isEmpty);
    },
  );

  test(
    'opening the first folder brings a copy of the draft and staged cards only',
    () async {
      final table = c.read(cardTableControllerProvider);
      table.draft = 'example';
      table.toggleCardSelection('clubs_diff');
      final original = terminal.activeSession.id;
      await terminal.createSession(
        'Folder',
        workingDirectory: Directory.current.path,
        carryDraft: true,
        agentId: 'fixture',
      );
      expect(c.read(cardTableProvider).selectedCardIds, ['clubs_diff']);
      expect(terminal.activeSession.draft, 'example');
      expect(terminal.activeSession.selectedAgentId, 'fixture');
      c.read(cardTableControllerProvider).clearSelection();
      terminal.switchSession(original);
      expect(c.read(cardTableProvider).selectedCardIds, ['clubs_diff']);
    },
  );

  test(
    'queues reopen paused with rules, branch, and no launcher secrets',
    () async {
      await terminal.createSession(
        'Folder',
        workingDirectory: Directory.current.path,
        agentId: 'fixture',
      );
      const config = AgentConfig(
        id: 'fixture',
        name: 'Example',
        command: 'private-command',
        env: {'TOKEN': 'private-key'},
      );
      terminal.setWorkspaceActivity(
        terminal.activeSession.id,
        pending: PendingWork(
          queue: [
            QueuedPlay(
              id: '1',
              agentId: 'fixture',
              agent: config,
              branch: 'main',
              cards: [fullDeck.first],
              jokers: [defaultJokers.first],
              note: 'First',
            ),
            const QueuedPlay(id: '2', text: 'Second'),
            const QueuedPlay(id: 'goal_3', text: 'automatic'),
          ],
        ),
      );
      final data = jsonEncode(terminal.activeSession.toJson());
      expect(data, isNot(contains('private-')));
      expect(data, isNot(contains('automatic')));
      c.dispose();
      await start();
      final table = c.read(cardTableProvider);
      expect(table.queuePaused, isTrue);
      expect(table.isExecuting, isFalse);
      expect(table.queue, hasLength(2));
      expect(table.queue.first.agent, isNull);
      expect(table.queue.first.destination, 'Example');
      expect(table.queue.first.cards.single.prompt, fullDeck.first.prompt);
      expect(
        table.queue.first.jokers.single.rulePrompt,
        defaultJokers.first.rulePrompt,
      );
      expect(table.queue.first.note, 'First');
      expect(table.queue.first.branch, 'main');
      expect(table.queue.last.text, 'Second');
      expect(terminal.activeSession.history, isEmpty);
    },
  );

  test(
    'terminal history is opt-in, restores without running, and can be cleared',
    () async {
      final shell = c.read(shellControllerProvider);
      final entry = await shell.run('echo private-example');
      c.read(cardTableControllerProvider).stageShellEntry(entry!, fix: true);
      expect(
        jsonEncode(terminal.activeSession.toJson()),
        isNot(contains('private-example')),
      );
      shell.rememberHistory(true);
      c.dispose();
      await start();
      expect(
        c.read(shellProvider).entries.single.output.trim(),
        'private-example',
      );
      expect(c.read(shellProvider).isRunning, isFalse);
      expect(c.read(cardTableProvider).selectedCards, isEmpty);
      c.read(shellControllerProvider).clear();
      terminal.flushSessions();
      expect(store.load().open, isEmpty);
    },
  );

  test(
    'checkout identity distinguishes detached commits and named branches',
    () async {
      final dir = await Directory.systemTemp.createTemp('deck-branch');
      addTearDown(() => dir.delete(recursive: true));
      Future<void> git(List<String> args) async {
        final result = await Process.run(
          'git',
          args,
          workingDirectory: dir.path,
        );
        expect(result.exitCode, 0, reason: result.stderr.toString());
      }

      await git(['init', '-b', 'trunk']);
      expect(await RepoRadar.checkout(dir.path), 'trunk');
      await git([
        '-c',
        'user.name=Fixture',
        '-c',
        'user.email=test@example.invalid',
        'commit',
        '--no-gpg-sign',
        '--allow-empty',
        '-m',
        'fixture',
      ]);
      await git(['switch', '--detach']);
      expect(await RepoRadar.checkout(dir.path), startsWith('HEAD@'));
    },
  );
}
