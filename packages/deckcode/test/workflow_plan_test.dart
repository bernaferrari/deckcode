import 'package:deckcode/card_mode/card_visuals.dart';
import 'package:acp_client/acp_client.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:deckcode/card_mode/card_deck.dart';
import 'package:deckcode/card_mode/card_mode_screen.dart';
import 'package:deckcode/card_mode/table_provider.dart';

void main() {
  test('muted labels stay legible on every table cloth and on paper', () {
    double contrast(Color a, Color b) {
      final values = [a.computeLuminance(), b.computeLuminance()]..sort();
      return (values.last + 0.05) / (values.first + 0.05);
    }

    for (final cloth in TableCloth.all) {
      for (final surface in [
        cloth.feltLight,
        cloth.felt,
        cloth.feltDeep,
        cloth.pocket,
      ]) {
        expect(
          contrast(Color.alphaBlend(CardVisuals.chalkFaint, surface), surface),
          greaterThanOrEqualTo(4.5),
          reason: cloth.name,
        );
      }
    }
    expect(
      contrast(CardVisuals.inkMutedOnStock, CardVisuals.stock),
      greaterThanOrEqualTo(4.5),
    );
  });
  PromptCard card(String id) => fullDeck.firstWhere((c) => c.id == id);
  final diff = card('clubs_diff');
  final bugs = card('diamonds_bugs');
  final fix = card('spades_fix');
  final tests = card('diamonds_tests');

  group('WorkflowPlan', () {
    test('context is shared, every other card is one request', () {
      final plan = WorkflowPlan.of([diff, fix, tests]);
      expect(plan.contextCards, [diff]);
      expect(plan.steps, [fix, tests]);
      expect(plan.stepCount, 2);
      for (final step in plan.steps) {
        expect(plan.request(step, const []), contains('@git'));
      }
    });

    test('house rules, handoff, card and note keep their order', () {
      final plan = WorkflowPlan.of([diff, bugs, fix]);
      final request = plan.request(
        fix,
        defaultJokers.take(2).toList(),
        note: 'Keep the API',
      );
      final order = [
        '[HOUSE RULES: Strict TDD, Minimal Diff]',
        '"Find Bugs" above',
        fix.prompt,
        'A note from me: Keep the API',
      ].map(request.indexOf).toList();
      expect(order, everyElement(greaterThanOrEqualTo(0)));
      expect(order, [...order]..sort());
    });

    test('a fix works on what the review found', () {
      expect(stepHandoff(bugs, const []), isNull);
      expect(
        stepHandoff(fix, [bugs]),
        allOf(contains('problems reported in "Find Bugs"'), contains('none')),
      );
      expect(
        stepHandoff(fix, [bugs, card('diamonds_security')]),
        contains('"Find Bugs" and "Security Scan" above'),
      );
      // A second change follows the first one, not the older report.
      expect(
        stepHandoff(card('spades_refactor'), [bugs, fix]),
        contains('Build on the result of "Patch Bug"'),
      );
    });

    test('a check looks at the change, even with a check in between', () {
      expect(stepHandoff(tests, [bugs, fix]), contains('"Patch Bug" above'));
      expect(
        stepHandoff(card('diamonds_review'), [fix, tests]),
        contains('Check the changes made in "Patch Bug"'),
      );
    });

    test('a resumed workflow remembers the steps that ran', () {
      final rest = WorkflowPlan.of([diff, fix], finished: [bugs]);
      expect(rest.stepCount, 1);
      expect(rest.request(fix, const []), contains('"Find Bugs" above'));
      final saved = QueuedPlay.fromJson(
        QueuedPlay(id: 'a', cards: [diff, fix], finished: [bugs]).toJson(),
      );
      expect(saved.finished, [bugs]);
    });

    test('only a change without a later check needs one', () {
      expect(WorkflowPlan.of([diff, bugs, fix]).needsCheck, isTrue);
      expect(WorkflowPlan.of([tests, fix]).needsCheck, isTrue);
      expect(WorkflowPlan.of([fix, tests]).needsCheck, isFalse);
      expect(WorkflowPlan.of([diff, bugs]).needsCheck, isFalse);
      PromptCard own(String prompt) => PromptCard(
        id: 'own',
        title: 'Mine',
        prompt: prompt,
        suit: CardSuit.diamonds,
        emoji: '',
        role: CardRole.verify,
      );
      expect(WorkflowPlan.of([fix, own('Read it again')]).needsCheck, isTrue);
      expect(WorkflowPlan.of([fix, own('Run the tests')]).needsCheck, isFalse);
    });
  });

  test('every starter deck keeps its cards first and never changes', () {
    for (final deck in starterDecks) {
      final cards = deckOrder(deck);
      expect(cards.take(deck.cardIds.length).map((c) => c.id), deck.cardIds);
      expect(cards.toSet(), hasLength(fullDeck.length));
      expect(deckOrder(deck), cards);
    }
  });

  group('DemoAgentAdapter', () {
    test(
      'verification replays checks instead of claiming another patch',
      () async {
        final adapter = DemoAgentAdapter();
        await adapter.initialize();
        final events = <Map<String, dynamic>>[];
        final sub = adapter.onUpdate.listen(events.add);
        await adapter.prompt(
          'Verify the latest changes. Run the tests and fix anything that fails.',
        );
        await sub.cancel();
        await adapter.close();
        final calls = events
            .map((e) => e['params']['update'])
            .where((u) => u['sessionUpdate'] == 'tool_call')
            .map((u) => u['title']);
        expect(calls, [contains('flutter test'), contains('dart analyze')]);
      },
    );
    test('streams plan, self-handled tool calls, and text chunks', () async {
      final adapter = DemoAgentAdapter();
      final init = await adapter.initialize();
      expect(init['agentInfo']['name'], 'demo');

      final events = <Map<String, dynamic>>[];
      final sub = adapter.onUpdate.listen(events.add);

      final result = await adapter.prompt(
        '[HOUSE RULES: Strict TDD]\n\nWrite unit tests for this change',
      );
      await sub.cancel();
      await adapter.close();

      expect(result['stopReason'], 'end_turn');
      final updateTypes = events
          .map((e) => e['params']?['update']?['sessionUpdate'])
          .toList();
      expect(updateTypes, contains('plan'));
      expect(updateTypes, contains('tool_call'));
      expect(updateTypes, contains('tool_call_update'));
      expect(updateTypes, contains('agent_message_chunk'));

      final fullText = events
          .where(
            (e) =>
                e['params']?['update']?['sessionUpdate'] ==
                'agent_message_chunk',
          )
          .map((e) => e['params']['update']['content']['text'] as String)
          .join();
      expect(fullText, contains('Strict TDD'));
    });
  });

  group('CardModeScreen widget', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
    });

    testWidgets('the table names the steps and offers a missing check', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1280, 820);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final container = ProviderContainer();
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: ThemeData.dark(),
            home: const CardModeScreen(),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 800));

      expect(find.text('New session'), findsOneWidget);
      expect(find.text('House rules'), findsNothing);
      expect(find.text('Open folder'), findsOneWidget);
      expect(find.text('Run the demo'), findsOneWidget);
      await tester.tap(find.text('Skip demo'));
      await tester.pump();
      expect(find.text('Try an example'), findsOneWidget);
      expect(find.text('House rules'), findsOneWidget);

      final notifier = container.read(cardTableControllerProvider);
      notifier.toggleCardSelection('clubs_diff');
      notifier.toggleCardSelection('spades_fix');
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('One request, with Git Diff attached'), findsOneWidget);
      await tester.tap(find.textContaining('Add a test step'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Git Diff  →  Patch Bug  →  Add Tests'), findsOneWidget);
      expect(find.textContaining('2 requests, one after'), findsOneWidget);
      expect(find.textContaining('Add a test step'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });
}
