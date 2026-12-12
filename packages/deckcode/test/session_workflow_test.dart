import 'dart:async';
import 'package:deckcode/terminal/session_store.dart';
import 'package:sqlite3/sqlite3.dart';
import 'dart:convert';
import 'dart:io';

import 'package:deckcode/card_mode/dealer.dart';
import 'package:deckcode/card_mode/repo_radar.dart';
import 'package:deckcode/card_mode/shell_provider.dart';
import 'package:deckcode/card_mode/table_provider.dart';
import 'package:deckcode/card_mode/turn_state.dart';
import 'package:deckcode/terminal/models/chat_message.dart';
import 'package:deckcode/terminal/terminal_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'new sessions remember an agent only inside the chosen folder',
    () async {
      SharedPreferences.setMockInitialValues({});
      final c = ProviderContainer();
      c.listen(terminalProvider, (_, _) {});
      addTearDown(c.dispose);
      final terminal = c.read(terminalProvider.notifier);
      await Future<void>.delayed(Duration.zero);
      await terminal.createSession(
        'One',
        workingDirectory: '/tmp/one',
        agentId: 'codex',
      );
      terminal.setDraft(terminal.activeSession.id, 'Unsent');
      await terminal.createSession('Two');
      expect(terminal.activeSession.selectedAgentId, 'codex');
      await terminal.createSession('Other', workingDirectory: '/tmp/two');
      expect(terminal.activeSession.selectedAgentId, isNull);
      await terminal.createSession(
        'Other',
        workingDirectory: '/tmp/two',
        agentId: 'demo',
      );
      expect(terminal.activeSession.selectedAgentId, 'demo');
    },
  );

  test(
    'real agents require a project and local commands bypass house rules',
    () async {
      SharedPreferences.setMockInitialValues({});
      final c = ProviderContainer();
      addTearDown(c.dispose);
      c.listen(terminalProvider, (_, _) {});
      final terminal = c.read(terminalProvider.notifier);
      await Future<void>.delayed(Duration.zero);
      await terminal.connect('fixture');
      expect(terminal.activeSession.statusMessage, contains('Open a project'));
      final table = c.read(cardTableControllerProvider);
      await table.reload();
      expect(c.read(cardTableProvider).activeJokers, isNotEmpty);
      await table.playCustomPrompt('/help');
      expect(terminal.activeSession.history.whereType<UserMessage>(), isEmpty);
      expect(
        (terminal.activeSession.history.last as SystemMessage).text,
        contains('Available Commands'),
      );
      final id = terminal.activeSession.id;
      terminal.nameFirstPlay(id, 'Keep this conversation');
      await table.playCustomPrompt('/new');
      expect(terminal.activeSession.id, isNot(id));
    },
  );

  test(
    'branch changes respect Demo and running commands in sibling sessions',
    () async {
      SharedPreferences.setMockInitialValues({});
      final dir = await Directory.systemTemp.createTemp('deck-worktree');
      addTearDown(() => dir.delete(recursive: true));
      final c = ProviderContainer();
      addTearDown(c.dispose);
      c.listen(terminalProvider, (_, _) {});
      final terminal = c.read(terminalProvider.notifier);
      await Future<void>.delayed(Duration.zero);
      await terminal.createSession('First', workingDirectory: dir.path);
      final first = c.read(cardTableControllerProvider);
      expect(await first.switchBranch('other'), contains('Demo'));
      final running = c.read(shellControllerProvider).run('echo waiting');
      await terminal.createSession(
        'Second',
        workingDirectory: dir.path,
        agentId: 'fixture',
      );
      final second = c.read(cardTableControllerProvider);
      expect(second, isNot(first));
      expect(await second.switchBranch('other'), contains('terminal command'));
      await running;
    },
  );

  for (final crash in [false, true]) {
    test(
      crash
          ? 'agent exit dismisses a pending permission'
          : 'streamed work restores as interrupted and cancellation drains late replies',
      () async {
        SharedPreferences.setMockInitialValues({});
        final c = ProviderContainer();
        c.listen(terminalProvider, (_, _) {});
        addTearDown(c.dispose);
        final terminal = c.read(terminalProvider.notifier);
        await Future<void>.delayed(Duration.zero);
        await terminal.setWorkingDirectory(
          terminal.activeSession.id,
          Directory.current.path,
        );
        await terminal.connect(
          'dart',
          args: [File('../acp_client/test/fake_agent.dart').absolute.path],
          env: {'FAKE_WAITING_TURN': '1', if (crash) 'FAKE_CRASH': '1'},
        );
        final submitted = terminal.submitCommand('Read the fixture');
        final pending = Completer<void>();
        final sub = c.listen(terminalProvider, (_, next) {
          if (!pending.isCompleted &&
              terminal.activeSession.pendingPermission != null) {
            pending.complete();
          }
        });
        addTearDown(sub.close);
        await pending.future.timeout(const Duration(seconds: 10));
        if (!crash) {
          await Future<void>.delayed(const Duration(milliseconds: 1200));
          final session = c.read(sessionStoreProvider).load().open.single;
          expect(
            session.history.whereType<AgentMessage>().single.text,
            'Progress so far',
          );
          expect(session.pendingPermission, isNull);
          expect(
            session.history.whereType<SystemMessage>().last.endsTurnEarly,
            isTrue,
          );
          expect(
            session.history.whereType<ToolCallMessage>().single.status,
            ToolCallStatus.failed,
          );
          await terminal.cancelActive();
        }
        expect(await submitted, isFalse);
        // stdout EOF and process exit are distinct events.
        final deadline = DateTime.now().add(const Duration(seconds: 5));
        while (terminal.activeSession.pendingPermission != null &&
            DateTime.now().isBefore(deadline)) {
          await Future<void>.delayed(const Duration(milliseconds: 20));
        }
        expect(terminal.activeSession.pendingPermission, isNull);
        expect(
          terminal.activeSession.history.whereType<AgentMessage>().last.text,
          'Progress so far',
        );
        expect(
          terminal.activeSession.history.whereType<SystemMessage>().any(
            (m) => m.endsTurnEarly,
          ),
          isTrue,
        );
      },
    );
  }
  test(
    'switching projects isolates shells, drafts and an already queued turn',
    () async {
      SharedPreferences.setMockInitialValues({});
      final root = await Directory.systemTemp.createTemp('deckcode_sessions');
      addTearDown(() => root.delete(recursive: true));
      final a = await Directory('${root.path}/a').create();
      final b = await Directory('${root.path}/b').create();
      final c = ProviderContainer();
      addTearDown(c.dispose);
      c.listen(terminalProvider, (_, _) {});
      c.listen(cardTableProvider, (_, _) {});
      final terminal = c.read(terminalProvider.notifier);
      await Future<void>.delayed(Duration.zero);
      await terminal.createSession('A', workingDirectory: a.path);
      final first = terminal.activeSession.id;
      terminal.renameSession(first, 'Project A');
      final table = c.read(cardTableControllerProvider);
      table.draft = 'A draft';
      table.selectAgent('local');
      await terminal.connect('local', sessionId: first);
      final gate = File('${a.path}/release');
      final firstTurn = table.playCustomPrompt(
        'while [ ! -f release ]; do sleep 0.05; done',
      );
      await table.playCustomPrompt('pwd');
      expect(c.read(cardTableProvider).queue, hasLength(1));

      await terminal.createSession('B', workingDirectory: b.path);
      expect(c.read(cardTableControllerProvider).draft, isEmpty);
      expect(c.read(cardTableProvider).queue, isEmpty);
      final bResult = await c.read(shellControllerProvider).run('pwd');
      expect(bResult?.output.trim(), b.resolveSymbolicLinksSync());
      await gate.create();
      await firstTurn;
      final deadline = DateTime.now().add(const Duration(seconds: 10));
      while (!c
          .read(terminalProvider)
          .sessions
          .firstWhere((s) => s.id == first)
          .history
          .whereType<AgentMessage>()
          .any((m) => m.text.contains(a.resolveSymbolicLinksSync()))) {
        if (DateTime.now().isAfter(deadline)) {
          fail('Queued pwd did not finish in A');
        }
        await Future<void>.delayed(const Duration(milliseconds: 30));
      }
      expect(terminal.activeSession.history.whereType<UserMessage>(), isEmpty);
      terminal.switchSession(first);
      expect(c.read(cardTableControllerProvider).draft, 'A draft');
      expect(c.read(shellProvider).entries, isEmpty);
    },
  );

  test(
    'closed conversation survives restart and reopens with its title',
    () async {
      SharedPreferences.setMockInitialValues({});
      final store = SessionStore(sqlite3.openInMemory());
      addTearDown(store.close);
      ProviderContainer restart() => ProviderContainer(
        overrides: [sessionStoreProvider.overrideWithValue(store)],
      );
      final c = restart();
      c.listen(terminalProvider, (_, _) {});
      final terminal = c.read(terminalProvider.notifier);
      await Future<void>.delayed(Duration.zero);
      final first = terminal.activeSession.id;
      terminal.renameSession(first, 'Keep this conversation');
      await terminal.createSession('Next');
      terminal.closeSession(first);
      await Future<void>.delayed(Duration.zero);
      expect(c.read(sessionStoreProvider).load().closed.single.id, first);
      c.dispose();
      final reopened = restart();
      addTearDown(reopened.dispose);
      reopened.listen(terminalProvider, (_, _) {});
      final next = reopened.read(terminalProvider.notifier);
      await Future<void>.delayed(Duration.zero);
      next.reopenSession(first);
      expect(next.activeSession.displayTitle, 'Keep this conversation');
      expect(reopened.read(terminalProvider).closedSessions, isEmpty);
    },
  );

  test(
    'the first wire prompt includes the saved profile, and refusal fails the turn',
    () async {
      SharedPreferences.setMockInitialValues({
        'active_profile_id': 'architect',
      });
      final c = ProviderContainer();
      addTearDown(c.dispose);
      c.listen(terminalProvider, (_, _) {});
      final terminal = c.read(terminalProvider.notifier);
      await terminal.setWorkingDirectory(
        terminal.activeSession.id,
        Directory.current.path,
      );
      await terminal.connect('demo');
      await terminal.submitCommand('demo example');
      await terminal.connect(
        'dart',
        args: [File('../acp_client/test/fake_agent.dart').absolute.path],
        env: {'FAKE_STOP_REASON': 'refusal'},
        displayName: 'Fixture',
      );
      expect(await terminal.submitCommand('inspect this'), isFalse);
      final reply = terminal.activeSession.history
          .whereType<AgentMessage>()
          .last
          .text;
      expect(reply, contains('You are a software architect.'));
      expect(reply, contains('inspect this'));
      expect(reply, isNot(contains('demo example')));
      expect(HandScore.of(terminal.activeSession.history).total, 0);
    },
    timeout: const Timeout(Duration(minutes: 2)),
  );

  test(
    'unsent drafts survive switching, closing the last session and restarting',
    () async {
      SharedPreferences.setMockInitialValues({});
      final store = SessionStore(sqlite3.openInMemory());
      addTearDown(store.close);
      ProviderContainer restart() => ProviderContainer(
        overrides: [sessionStoreProvider.overrideWithValue(store)],
      );
      final c = restart();
      c.listen(terminalProvider, (_, _) {});
      await Future<void>.delayed(Duration.zero);
      final terminal = c.read(terminalProvider.notifier);
      final original = terminal.activeSession.id;
      c.read(cardTableControllerProvider).draft = 'My unfinished question';
      await terminal.createSession('New session');
      expect(terminal.activeSession.id, isNot(original));
      terminal.switchSession(original);
      expect(
        c.read(cardTableControllerProvider).draft,
        'My unfinished question',
      );
      expect(c.read(terminalProvider).sessions, hasLength(1));
      terminal.closeSession(original);
      expect(terminal.activeSession.isBlank, isTrue);
      expect(c.read(terminalProvider).closedSessions.single.id, original);
      await Future<void>.delayed(Duration.zero);
      c.dispose();
      final next = restart();
      addTearDown(next.dispose);
      next.listen(terminalProvider, (_, _) {});
      await Future<void>.delayed(Duration.zero);
      next.read(terminalProvider.notifier).reopenSession(original);
      expect(
        next.read(cardTableControllerProvider).draft,
        'My unfinished question',
      );
    },
  );

  test(
    'disposing a workspace flushes the last draft without waiting a second',
    () {
      final store = SessionStore(sqlite3.openInMemory());
      addTearDown(store.close);
      final c = ProviderContainer(
        overrides: [sessionStoreProvider.overrideWithValue(store)],
      );
      final terminal = c.read(terminalProvider.notifier);
      terminal.setDraft(terminal.activeSession.id, 'Last few words');
      c.dispose();
      expect(store.load().open.single.draft, 'Last few words');
    },
  );

  test('saved Minimal Diff preference survives a new table', () async {
    SharedPreferences.setMockInitialValues({
      'deckcode.progress.v1': jsonEncode({
        'ownedJokers': ['joker_min_diff'],
        'offJokers': ['joker_min_diff'],
      }),
    });
    final c = ProviderContainer();
    addTearDown(c.dispose);
    await c.read(cardTableControllerProvider).reload();
    expect(c.read(cardTableProvider).activeJokers, isEmpty);
  });

  test('a non-check command earns no verification bonus', () {
    final time = DateTime.now();
    final score = HandScore.ofTurn([
      for (final name in ['Edit source.dart', 'Run pwd'])
        ToolCallMessage(
          id: name,
          timestamp: time,
          toolName: name,
          callId: name,
          status: ToolCallStatus.completed,
        ),
    ]);
    expect(score.multItems, isEmpty);
    expect(
      score.chipItems.map((item) => item.$1),
      isNot(contains('Ran a check')),
    );
  });

  test(
    'an automatic review goal clears from review findings, checks and a commit',
    () {
      const repo = RepoSnapshot(
        isGitRepo: true,
        head: 'before',
        changedFileCount: 1,
      );
      final goal = GoalEngine.goalOptions(repo).first;
      final reviewed = GoalEngine.checkTurn(
        goal,
        const TurnReport(
          verified: true,
          lastAgentText: 'Review completed: Found no issues in the diff.',
        ),
        ok: true,
      );
      expect(
        GoalEngine.checkRepo(
          reviewed,
          const RepoSnapshot(
            isGitRepo: true,
            head: 'after',
            headIsCommit: true,
          ),
        ).cleared,
        isTrue,
      );
      expect(
        GoalEngine.checkTurn(
          goal,
          const TurnReport(lastAgentText: 'I will review this later.'),
          ok: true,
        ).needs(GoalCheckKind.review),
        isTrue,
      );
    },
  );

  test('an unborn git branch reports its name and staged lines', () async {
    final root = await Directory.systemTemp.createTemp('deckcode_repo');
    addTearDown(() => root.delete(recursive: true));
    await Process.run('git', [
      'init',
      '-q',
      '-b',
      'main',
    ], workingDirectory: root.path);
    await File('${root.path}/a').writeAsString('one\n');
    await Process.run('git', ['add', 'a'], workingDirectory: root.path);
    final snapshot = await RepoRadar.inspect(root.path);
    expect(snapshot.isGitRepo, isTrue);
    expect(snapshot.branch, 'main');
    expect(snapshot.stagedFileCount, 1);
    expect(snapshot.insertions, 1);
  });
}
