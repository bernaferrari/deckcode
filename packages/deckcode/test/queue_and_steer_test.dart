import 'dart:async';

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
  TerminalState build() => TerminalState(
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

  void finishTurn() => turn!.complete(true);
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

  test('draws are free; the deck runs down and the discards reshuffle', () {
    final startLeft = state().deckLeft;
    final card = state().hand.last;
    expect(table.discardCard(card.id), isTrue);
    expect(state().hand.any((c) => c.id == card.id), isFalse);
    expect(state().discardPile, contains(card.id));
    expect(state().deckLeft, startLeft - 1);

    for (var i = 0; i < 12; i++) {
      expect(table.redrawHand(), isTrue);
    }
    expect(state().reshuffles, greaterThan(0));
    expect(state().hand.length, Dealer.handSize);
    expect(state().hand.map((c) => c.id).toSet(), hasLength(Dealer.handSize));
  });

  test('a card in a play slot is taken off the table when discarded', () {
    final card = state().hand.first;
    table.placeCard(card.id, 2);
    expect(state().slotIds[2], card.id);
    expect(table.discardCard(card.id), isTrue);
    expect(state().slotIds, isNot(contains(card.id)));
    expect(state().selectedCardIds, isNot(contains(card.id)));
    expect(state().discardPile, contains(card.id));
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

  test('a goal run keeps going, pauses, resumes, and stops', () async {
    await table.reload();
    expect(state().goal, isNotNull);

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

    unawaited(table.resumeGoal());
    await settle();
    expect(terminal.prompts, hasLength(3));
    expect(state().goalRun?.running, isTrue);

    table.stopGoal();
    expect(state().goalRun, isNull);
  });

  test('played cards leave the hand and the dealer refills it', () async {
    final picked = state().hand.take(2).map((c) => c.id).toList();
    for (final id in picked) {
      table.toggleCardSelection(id);
    }
    unawaited(table.playSelectedHand());
    await settle();
    expect(state().hand.map((c) => c.id), isNot(contains(picked.first)));
    expect(state().hand.length, Dealer.handSize);
  });

  test('cards can be picked while the agent works', () async {
    unawaited(table.playCustomPrompt('first'));
    await settle();
    final card = state().hand.first;
    table.toggleCardSelection(card.id);
    expect(state().selectedCardIds, [card.id]);
  });
}
