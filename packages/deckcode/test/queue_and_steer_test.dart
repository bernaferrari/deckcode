import 'package:flutter/services.dart';
import 'package:deckcode/card_mode/card_mode_screen.dart';
import 'package:deckcode/card_mode/repo_radar.dart';
import 'package:deckcode/card_mode/hand_suggestion.dart';
import 'dart:async';

import 'package:deckcode/card_mode/composer.dart';
import 'package:material_ui/material_ui.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:deckcode/terminal/models/chat_message.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:deckcode/card_mode/card_deck.dart';
import 'package:deckcode/card_mode/dealer.dart';
import 'package:deckcode/card_mode/table_provider.dart';
import 'package:deckcode/terminal/models/session.dart' as model;
import 'package:deckcode/terminal/terminal_provider.dart';

/// A terminal whose turns end only when the test says so.
class _FakeTerminal extends Terminal {
  final prompts = <String>[];
  Completer<bool>? turn;

  @override
  TerminalState build() {
    // Keep the real save timer and store lifecycle when overriding sessions.
    super.build();
    return TerminalState(
      sessions: [
        model.Session(
          id: 's',
          name: 'Test',
          connectionState: model.ConnectionState.connected,
          acpAgentKey: 'demo',
        ),
      ],
      activeSessionId: 's',
    );
  }

  @override
  Future<void> connect(
    String command, {
    List<String> args = const [],
    Map<String, String> env = const {},
    String? sessionId,
    String? displayName,
    String? agentKey,
  }) async {}

  @override
  Future<bool> submitCommand(
    String input, {
    List<String> imagePaths = const [],
    String? displayText,
    String? sessionId,
    PlayedHand? hand,
    int activeRules = 0,
  }) {
    prompts.add(input);
    turn = Completer<bool>();
    return turn!.future;
  }

  @override
  Future<void> cancelActive({String? sessionId}) async {
    if (turn case final t? when !t.isCompleted) t.complete(false);
  }

  void connectAs(String id) {
    state = state.copyWith(
      sessions: [activeSession.copyWith(acpAgentKey: id, selectedAgentId: id)],
    );
  }

  void addSampleCheck({bool failed = false, String command = 'flutter test'}) {
    state = state.copyWith(
      sessions: [
        activeSession.copyWith(
          history: [
            ...activeSession.history,
            ToolCallMessage(
              id: 'sample',
              timestamp: DateTime.now(),
              toolName: command,
              callId: 'pass',
              status: failed ? ToolCallStatus.failed : ToolCallStatus.completed,
            ),
          ],
        ),
      ],
    );
  }

  void finishTurn({String? answer, bool ok = true}) {
    if (answer != null) {
      final session = activeSession;
      state = state.copyWith(
        sessions: [
          session.copyWith(
            history: [
              ...session.history,
              AgentMessage(
                id: 'answer',
                timestamp: DateTime.now(),
                text: answer,
                agentName: 'Fake',
              ),
            ],
          ),
        ],
      );
    }
    turn!.complete(ok);
  }
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  late ProviderContainer container;
  late _FakeTerminal terminal;
  late CardTableNotifier table;
  CardTableState state() => container.read(cardTableProvider);

  setUp(() {
    container = ProviderContainer(
      overrides: [
        terminalProvider.overrideWith(() => terminal = _FakeTerminal()),
      ],
    );
    container.listen(terminalProvider, (_, _) {});
    table = container.read(cardTableControllerProvider);
  });
  tearDown(() => container.dispose());

  Future<void> settle() => Future<void>.delayed(Duration.zero);

  test(
    'mixed diffs take priority over a recent hand, then clean projects offer it again',
    () {
      final saved = [fullDeck.first];
      HandSuggestion? choose(RepoSnapshot repo) => HandSuggestion.choose(
        repo: repo,
        hand: [],
        recentName: 'Daily',
        recentCards: saved,
      );
      expect(
        choose(
          const RepoSnapshot(
            isGitRepo: true,
            changedFileCount: 2,
            stagedFileCount: 1,
            unstagedStat: 'other.dart',
          ),
        )!.cards.map((c) => c.id),
        ['clubs_staged', 'clubs_diff', 'diamonds_review'],
      );
      expect(choose(const RepoSnapshot(isGitRepo: true))!.cards, saved);
    },
  );

  test('a fifth pick never silently evicts an earlier choice', () {
    final cards = state().hand;
    for (final card in cards.take(4)) {
      table.toggleCardSelection(card.id);
    }
    final before = state().selectedCardIds;
    expect(before.length, 4);
    table.toggleCardSelection(cards[4].id);
    table.placeCard(cards[4].id);
    expect(state().selectedCardIds, before);
    table.placeCard(cards[4].id, 1);
    expect(state().selectedCardIds[1], cards[4].id);
  });

  test('the same project always lays out the same cards', () {
    final before = state().hand;
    expect(before, deckOrder(starterDecks.first).take(Dealer.handSize));
    expect(table.putAway(before[1].id), isTrue);
    expect(state().hand, isNot(contains(before[1])));
    expect(state().hand, hasLength(Dealer.handSize));
    expect(state().hand.first, before.first);
    table.resetCards();
    expect(state().hand, before);
  });

  test('new conflicts leave the staged prompt alone', () async {
    await table.reload();
    void conflict(String path) => table.debugSetRepo(
      RepoSnapshot(isGitRepo: true, changedFileCount: 1, conflicted: [path]),
    );
    conflict('old.dart');
    table.stageSuggestion();
    expect(state().selectedCards.single.prompt, contains('old.dart'));
    conflict('new.dart');
    expect(state().selectedCards.single.prompt, contains('old.dart'));
  });

  testWidgets('Space previews the staged review and Enter sends it once', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1024, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: ThemeData.dark(),
          home: const CardModeScreen(),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 500));
    table.dismissPractice();
    table.debugSetRepo(
      const RepoSnapshot(
        isGitRepo: true,
        changedFileCount: 1,
        stagedFileCount: 1,
      ),
    );
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump();
    expect(state().selectedCardIds, ['clubs_staged', 'diamonds_review']);
    expect(terminal.prompts, isEmpty);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(terminal.prompts.single, contains('@git:staged'));
    expect(terminal.prompts.single, contains('Review the current changes'));
    terminal.finishTurn();
    await tester.pump();
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('resuming with a different picker requires confirmation', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1180, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: ThemeData.dark(),
          home: const CardModeScreen(),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 500));
    table.dismissPractice();
    terminal.connectAs('fixture');
    final work = table.playCustomPrompt('now');
    await tester.pump();
    await table.playCustomPrompt('later');
    expect(terminal.activeSession.queuedCount, 1);
    table.selectAgent('demo');
    terminal.finishTurn();
    await tester.pump();
    await work;
    for (final action in ['Cancel', 'Switch and send']) {
      await tester.pump(const Duration(milliseconds: 500));
      await tester.tap(find.text('Resume queue'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Switch to fixture?'), findsOneWidget);
      expect(terminal.prompts, hasLength(1));
      await tester.tap(find.text(action));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
    }
    expect(state().selectedAgentId, 'fixture');
    expect(terminal.prompts.last, contains('later'));
    expect(terminal.activeSession.queuedCount, 0);
    terminal.finishTurn();
    await tester.pump();
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('long queues scroll without pushing the input off screen', (
    tester,
  ) async {
    final controller = TextEditingController();
    final focus = FocusNode();
    addTearDown(controller.dispose);
    addTearDown(focus.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Composer(
            controller: controller,
            focusNode: focus,
            cards: const [],
            queue: List.generate(
              30,
              (i) => QueuedPlay(id: '$i', text: 'Task $i'),
            ),
            queuePaused: true,
            busy: false,
            agentLabel: 'Demo agent',
            onSubmit: ({required steer}) {},
            onStop: () {},
            onRemoveCard: (_) {},
            onSendQueuedNow: (_) {},
            onRemoveQueued: (_) {},
            onResumeQueue: () {},
          ),
        ),
      ),
    );
    expect(find.text('Task 0').hitTestable(), findsOneWidget);
    await tester.drag(find.text('Task 0'), const Offset(0, -850));
    await tester.pumpAndSettle();
    expect(find.text('Task 29').hitTestable(), findsOneWidget);
    expect(find.byType(EditableText).hitTestable(), findsOneWidget);
  });

  test('a prompt sent while the agent works waits in the queue', () async {
    unawaited(table.playCustomPrompt('first'));
    await settle();
    expect(state().isExecuting, isTrue);

    await table.playCustomPrompt('second');
    expect(state().queue.map((p) => p.label), ['second']);
    expect(terminal.prompts, hasLength(1));

    terminal.finishTurn();
    await settle();
    await settle();
    expect(state().queue, isEmpty);
    expect(terminal.prompts.last, contains('second'));
    expect(state().isExecuting, isTrue);
  });

  test('sending the last paused item releases the next prompt', () async {
    unawaited(table.playCustomPrompt('first'));
    await settle();
    await table.playCustomPrompt('second');
    await table.cancelExecution();
    final send = table.sendQueuedNow(state().queue.single.id);
    await settle();
    terminal.finishTurn();
    await send;
    expect(state().queue, isEmpty);
    expect(state().queuePaused, isFalse);
    unawaited(table.playCustomPrompt('third'));
    await settle();
    expect(terminal.prompts.last, contains('third'));
  });

  test(
    'a question holds remaining steps with their note and context',
    () async {
      for (final id in ['clubs_diff', 'spades_fix', 'diamonds_tests']) {
        table.toggleCardSelection(id);
      }
      unawaited(table.playSelectedHand(note: 'Keep the API'));
      await settle();
      await table.playCustomPrompt('Later');
      terminal.finishTurn(answer: 'Which version should I support?');
      await settle();
      await settle();
      expect(terminal.prompts, hasLength(1));
      expect(state().isExecuting, isFalse);
      expect(state().queuePaused, isTrue);
      expect(state().queue.last.text, 'Later');
      expect(state().queue.first.cards.map((c) => c.id), [
        'clubs_diff',
        'diamonds_tests',
      ]);
      final reply = table.playCustomPrompt('Support version 3');
      await settle();
      expect(terminal.prompts.last, contains('Support version 3'));
      terminal.finishTurn();
      await reply;
      expect(state().queuePaused, isTrue);
      expect(state().queue, hasLength(2));
      table.resumeQueue();
      await settle();
      expect(terminal.prompts.last, contains('@git'));
      expect(terminal.prompts.last, contains('Keep the API'));
      expect(terminal.prompts.last, contains('Write focused unit tests'));
    },
  );

  test(
    'unresolved checks pause the rest of a hand before queued work',
    () async {
      for (final id in ['clubs_diff', 'spades_fix', 'diamonds_tests']) {
        table.toggleCardSelection(id);
      }
      final hand = table.playSelectedHand(note: 'keep my note');
      await settle();
      await table.playCustomPrompt('commit later');
      terminal.addSampleCheck(
        failed: true,
        command: 'cd packages/deckcode && flutter test',
      );
      terminal.addSampleCheck(command: 'dart analyze');
      terminal.finishTurn(answer: 'Tests failed.');
      await settle();
      expect(terminal.prompts, hasLength(1));
      await hand;
      expect(state().queuePaused, isTrue);
      expect(state().queue.first.note, 'keep my note');
      expect(state().queue.last.text, 'commit later');
      expect(state().playedSteps.last.resultBadge, 'FAIL');
      table.resumeQueue();
      await settle();
      expect(terminal.prompts.last, contains('Write focused unit tests'));
      terminal.addSampleCheck(failed: true);
      terminal.finishTurn();
      await settle();
      expect(state().queuePaused, isTrue);
      expect(state().queue.single.text, 'commit later');
    },
  );

  test('a resumed goal gets a fresh run budget and retains elapsed time', () {
    final now = DateTime(2026);
    final paused = GoalRun(
      goalId: 'g',
      status: GoalRunStatus.running,
      turns: GoalEngine.maxGoalTurns,
      since: now,
    ).pause(now.add(const Duration(seconds: 10)));
    final resumed = paused
        .resume(now.add(const Duration(seconds: 20)))
        .withTurn();
    expect(resumed.turns, 1);
    expect(resumed.banked, const Duration(seconds: 10));
  });

  test('steering interrupts the turn and sends right away', () async {
    unawaited(table.playCustomPrompt('first'));
    await settle();

    unawaited(table.playCustomPrompt('change course', steer: true));
    await settle();
    await settle();

    expect(terminal.prompts, hasLength(2));
    expect(terminal.prompts.last, contains('interrupted your previous turn'));
    expect(terminal.prompts.last, contains('change course'));
    expect(state().isExecuting, isTrue);
  });

  test('stopping pauses the queue until it is resumed', () async {
    unawaited(table.playCustomPrompt('first'));
    await settle();
    await table.playCustomPrompt('later');

    await table.cancelExecution();
    await settle();
    expect(state().isExecuting, isFalse);
    expect(state().queuePaused, isTrue);
    expect(terminal.prompts, hasLength(1));

    table.resumeQueue();
    await settle();
    expect(terminal.prompts.last, contains('later'));
    expect(state().queue, isEmpty);
  });

  test(
    'an unsent hand and note wait for explicit retry when connection fails',
    () async {
      table.selectAgent('missing-agent');
      final card = state().hand.first;
      table.toggleCardSelection(card.id);
      await table.playSelectedHand(note: 'Keep this note');
      expect(state().queuePaused, isTrue);
      final play = state().queue.single;
      expect(play.cards.single.id, card.id);
      expect(play.note, 'Keep this note');
      expect(terminal.prompts, isEmpty);
      table.resumeQueue();
      await settle();
      await settle();
      expect(state().queue.single.id, play.id);
      expect(state().queuePaused, isTrue);
    },
  );

  test('a finished turn deals follow-up cards', () async {
    unawaited(table.playCustomPrompt('explain the parser'));
    await settle();
    terminal.finishTurn();
    await settle();
    await settle();

    final loot = state().hand.where((c) => c.source == CardSource.loot);
    expect(loot, isNotEmpty);
    expect(state().freshCardIds, containsAll(loot.map((c) => c.id)));
    expect(state().hand.length, Dealer.handSize);
  });

  test('a card in a play slot is taken off the table when put away', () {
    final card = state().hand.first;
    table.placeCard(card.id, 2);
    expect(state().slotIds[2], card.id);
    expect(table.putAway(card.id), isTrue);
    expect(state().slotIds, isNot(contains(card.id)));
    expect(state().selectedCardIds, isNot(contains(card.id)));
    expect(state().hand, isNot(contains(card)));
  });

  test('any card can be pulled from the deck into the hand', () {
    final inHand = state().hand.map((c) => c.id).toSet();
    final pick = table.catalog.firstWhere((c) => !inHand.contains(c.id));
    table.pullCard(pick);
    expect(state().hand.map((c) => c.id), contains(pick.id));
    expect(state().freshCardIds, contains(pick.id));

    for (final c in table.catalog.take(6)) {
      table.pullCard(c);
    }
    expect(state().hand.length, lessThanOrEqualTo(Dealer.maxHandSize));
  });

  test('simulated passes never change the real goal', () async {
    await table.reload();
    table.debugSetRepo(
      const RepoSnapshot(
        isGitRepo: true,
        changedFileCount: 1,
        branch: 'main',
        head: 'before',
      ),
    );
    final goal = state().goal!;
    final work = table.playCustomPrompt('test this');
    await settle();
    terminal.addSampleCheck();
    terminal.finishTurn();
    await work;
    expect(state().goal, same(goal));
    expect(state().progress.verifiedHands, 0);
    expect(state().hand.any((c) => c.source == CardSource.loot), isTrue);
    table.selectAgent('fixture');
    expect(state().hand.any((c) => c.source == CardSource.loot), isFalse);
  });

  test(
    'queue waits for its original branch even after an explicit resume',
    () async {
      terminal.connectAs('fixture');
      await table.reload();
      void branch(String name) =>
          table.debugSetRepo(RepoSnapshot(isGitRepo: true, branch: name));
      branch('main');
      final work = table.playCustomPrompt('first');
      await settle();
      expect(terminal.activeSession.agentRunning, isTrue);
      await table.playCustomPrompt('second');
      branch('other');
      terminal.finishTurn();
      await work;
      expect(terminal.activeSession.agentRunning, isFalse);
      expect(state().queue.single.branch, 'main');
      table.resumeQueue();
      await table.sendQueuedNow(state().queue.single.id);
      expect(state().queuePaused, isTrue);
      expect(terminal.prompts, hasLength(1));
      branch('main');
      table.resumeQueue();
      await settle();
      expect(terminal.prompts.last, contains('second'));
      terminal.finishTurn();
      await settle();
    },
  );

  test('changing the picker pauses work targeted at another agent', () async {
    terminal.connectAs('fixture');
    final work = table.playCustomPrompt('now');
    await settle();
    await table.playCustomPrompt('later');
    final queued = state().queue.single;
    expect(queued.destination, 'fixture');
    table.selectAgent('demo');
    terminal.finishTurn();
    await work;
    table.resumeQueue();
    await table.sendQueuedNow(queued.id);
    await settle();
    expect(terminal.prompts, hasLength(1));
    expect(state().queue.single.id, queued.id);
    expect(state().queuePaused, isTrue);
    table.selectAgent('fixture');
    table.resumeQueue();
    await settle();
    expect(terminal.prompts.last, contains('later'));
    terminal.finishTurn();
    await settle();
  });

  test('a goal run keeps going, pauses, resumes, and stops', () async {
    await table.reload();
    expect(state().goal, isNull);
    table.debugSetRepo(
      const RepoSnapshot(
        isGitRepo: true,
        changedFileCount: 1,
        branch: 'test',
        head: 'before',
      ),
    );
    expect(state().goal, isNotNull);

    await table.startGoal();
    expect(terminal.prompts, isEmpty);
    terminal.connectAs('fixture');
    final firstTurn = table.startGoal();
    await settle();
    expect(terminal.prompts.single, contains('Goal: '));
    expect(state().goalRun?.running, isTrue);

    terminal.finishTurn();
    await firstTurn;
    await settle();
    expect(terminal.prompts, hasLength(2));
    expect(terminal.prompts.last, contains('Keep going on the goal'));

    table.pauseGoal();
    terminal.finishTurn();
    final idle = Completer<void>();
    final sub = container.listen(cardTableProvider, (_, next) {
      if (!next.isExecuting && !idle.isCompleted) idle.complete();
    }, fireImmediately: true);
    await idle.future.timeout(const Duration(seconds: 10));
    sub.close();
    expect(terminal.prompts, hasLength(2));
    expect(state().goalRun?.running, isFalse);
    await table.playCheckout();
    expect(terminal.prompts, hasLength(2));

    unawaited(table.resumeGoal());
    await settle();
    expect(terminal.prompts, hasLength(3));
    expect(state().goalRun?.running, isTrue);

    table.stopGoal();
    expect(state().goalRun, isNull);
  });

  test('cards return to their places after they are sent', () async {
    final before = state().hand;
    for (final card in before.take(2)) {
      table.toggleCardSelection(card.id);
    }
    unawaited(table.playSelectedHand());
    await settle();
    expect(state().selectedCardIds, isEmpty);
    expect(state().hand, before);
  });

  test('a paused fix still knows which review it came from', () async {
    for (final id in ['diamonds_bugs', 'spades_fix']) {
      table.pullCard(fullDeck.firstWhere((c) => c.id == id));
      table.toggleCardSelection(id);
    }
    unawaited(table.playSelectedHand());
    await settle();
    terminal.finishTurn(answer: 'Which version should I check?');
    await settle();
    await settle();
    expect(state().queue.single.finished.single.id, 'diamonds_bugs');
    table.resumeQueue();
    await settle();
    expect(terminal.prompts.last, contains('reported in "Find Bugs" above'));
  });

  group('an interrupted workflow keeps its place', () {
    Future<void> start() async {
      for (final id in ['diamonds_bugs', 'spades_fix', 'diamonds_tests']) {
        table.pullCard(fullDeck.firstWhere((c) => c.id == id));
        table.toggleCardSelection(id);
      }
      unawaited(table.playSelectedHand(note: 'Keep the API'));
      await settle();
      terminal.finishTurn();
      await settle();
      await settle();
      expect(terminal.prompts, hasLength(2));
    }

    void expectHeld(List<String> ids) {
      final held = state().queue.single;
      expect(held.cards.map((c) => c.id), ids);
      expect(held.finished.first.id, 'diamonds_bugs');
      expect(held.note, 'Keep the API');
      expect(state().queuePaused, isTrue);
      expect(state().running, isNull);
    }

    test('when the agent fails', () async {
      await start();
      terminal.finishTurn(ok: false);
      await settle();
      expectHeld(['spades_fix', 'diamonds_tests']);
      table.resumeQueue();
      await settle();
      expect(terminal.prompts.last, contains('reported in "Find Bugs" above'));
    });

    test('when stopped', () async {
      await start();
      await table.cancelExecution();
      await settle();
      expectHeld(['spades_fix', 'diamonds_tests']);
    });

    test('when a new message replaces the step', () async {
      await start();
      unawaited(table.playCustomPrompt('Fix it another way', steer: true));
      await settle();
      await settle();
      expectHeld(['diamonds_tests']);
      expect(terminal.prompts.last, contains('Fix it another way'));
    });

    test('when the app quits mid-step', () async {
      await start();
      final saved = PendingWork.restore(
        terminal.activeSession.pending.toJson(),
      );
      expect(saved.queue.single.cards.map((c) => c.id), [
        'spades_fix',
        'diamonds_tests',
      ]);
      expect(terminal.activeSession.queuedCount, 0);
    });
  });

  test('a test step without a passing test holds the rest', () async {
    for (final id in ['diamonds_tests', 'hearts_pr']) {
      table.pullCard(fullDeck.firstWhere((c) => c.id == id));
      table.toggleCardSelection(id);
    }
    unawaited(table.playSelectedHand());
    await settle();
    terminal.finishTurn(answer: 'All good.');
    await settle();
    await settle();
    expect(terminal.prompts, hasLength(1));
    expect(state().playedSteps.single.resultBadge, 'NO CHECK');
    expect(state().queue.single.cards.single.id, 'hearts_pr');
  });

  test('cards can be picked while the agent works', () async {
    unawaited(table.playCustomPrompt('first'));
    await settle();
    final card = state().hand.first;
    table.toggleCardSelection(card.id);
    expect(state().selectedCardIds, [card.id]);
  });
}
