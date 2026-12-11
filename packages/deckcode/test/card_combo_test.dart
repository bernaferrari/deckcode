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
  group('ComboDetector', () {
    final contextCard = fullDeck.firstWhere((c) => c.id == 'clubs_diff');
    final codeCard = fullDeck.firstWhere((c) => c.id == 'spades_fix');
    final verifyCard = fullDeck.firstWhere((c) => c.id == 'diamonds_tests');
    final craftCard = fullDeck.firstWhere((c) => c.id == 'hearts_ui');

    test('detects Safe Ship for Context + Code + Verify', () {
      final combo = ComboDetector.evaluate([contextCard, codeCard, verifyCard]);

      expect(combo.name, 'Safe Ship');
      expect(combo.baseMultiplier, 3.0);
      expect(combo.contextCards, [contextCard]);
      expect(combo.actionCards, [codeCard, verifyCard]);
      expect(combo.stepCount, 2);
    });

    test('detects Full House for 4 multi-suit cards', () {
      final combo = ComboDetector.evaluate([
        contextCard,
        codeCard,
        craftCard,
        verifyCard,
      ]);

      expect(combo.name, 'Full House');
      expect(combo.baseMultiplier, 4.0);
      expect(combo.stepCount, 3);
    });

    test('compiles Context tokens and active Jokers into step prompt', () {
      final jokers = defaultJokers.take(2).toList();
      final compiled = ComboDetector.compileStepPrompt(
        stepCard: codeCard,
        contextCards: [contextCard],
        activeJokers: jokers,
      );

      expect(compiled, contains('@git'));
      expect(compiled, contains('[HOUSE RULES: Strict TDD, Minimal Diff]'));
      expect(compiled, contains(codeCard.prompt));
    });
  });

  group('StarterDecks & CardDeck', () {
    test('every starter deck resolves all cards cleanly', () {
      final deck = CardDeck();
      for (final starter in starterDecks) {
        final hand = deck.drawForDeck(starter, count: 7);
        expect(hand.length, 7);
        expect(hand.map((c) => c.id).toSet().length, 7);
      }
    });

    test('exports hand and active jokers as valid .deck.yaml', () {
      final deck = CardDeck();
      final hand = deck.drawForDeck(starterDecks.first, count: 7);
      final yaml = CardDeck.exportDeckYaml(
        deckName: starterDecks.first.name,
        hand: hand,
        jokers: defaultJokers,
      );

      expect(yaml, contains('name: "Balanced Deck"'));
      expect(yaml, contains('jokers:'));
      expect(yaml, contains('id: joker_tdd'));
      expect(yaml, contains('cards:'));
      expect(yaml, contains('id: clubs_diff'));
    });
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

    testWidgets(
      'renders the table, house rules, and multi-select combo HUD with zero overflow',
      (tester) async {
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
        expect(find.text('Play checkout demo'), findsOneWidget);
        await tester.tap(find.text('Skip demo'));
        await tester.pump();
        expect(find.text('Deal a sample hand'), findsOneWidget);
        expect(find.text('House rules'), findsOneWidget);

        // Select 3 cards programmatically via notifier to verify live Combo HUD
        final notifier = container.read(cardTableControllerProvider);
        notifier.toggleCardSelection('clubs_diff');
        notifier.toggleCardSelection('spades_fix');
        notifier.toggleCardSelection('diamonds_tests');
        await tester.pump(const Duration(milliseconds: 300));

        expect(find.textContaining('Safe Ship'), findsWidgets);
        expect(find.text('Add Tests'), findsWidgets);
      },
    );
  });
}
