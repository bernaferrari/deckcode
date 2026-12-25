import 'package:deckcode/card_mode/card_deck.dart';
import 'package:deckcode/card_mode/card_mode_screen.dart';
import 'package:deckcode/card_mode/table_progress.dart';
import 'package:deckcode/card_mode/table_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  test(
    'kept cards survive resets and deck changes, saved workflows restore order',
    () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      container.listen(cardTableProvider, (_, _) {});
      final table = container.read(cardTableControllerProvider);
      await table.reload();
      CardTableState state() => container.read(cardTableProvider);
      expect(
        state().jokers.map((j) => j.id),
        containsAll(defaultJokers.map((j) => j.id)),
      );
      table.toggleJoker('joker_tdd');
      expect(state().activeJokers.map((j) => j.id), contains('joker_tdd'));
      table.togglePin('clubs_diff');
      table.togglePin('spades_fix');
      table.togglePin('hearts_ui');
      table.resetCards();
      table.selectDeck(starterDecks.last.id);
      expect(
        state().hand.map((c) => c.id),
        containsAll(['clubs_diff', 'spades_fix']),
      );
      expect(table.putAway('clubs_diff'), isFalse);
      final custom = PromptCard.custom(
        title: 'Explain',
        prompt: 'Explain it',
        emoji: '✨',
      );
      final cards = [custom, fullDeck.firstWhere((c) => c.id == 'clubs_diff')];
      table.saveHand('Explain diff', cards);
      final saved = TableProgress.fromJson(state().progress.toJson());
      expect(saved.pins, {'clubs_diff', 'spades_fix'});
      expect(saved.savedHands['Explain diff']!.first.prompt, 'Explain it');
      // A shared card already in slot one must move to its saved slot.
      table.placeCard('clubs_diff', 0);
      table.restoreHand('Explain diff');
      expect(state().selectedCards, cards);
      expect(state().isExecuting, isFalse);
      table.forgetHand('Explain diff');
      expect(state().progress.savedHands, isEmpty);
    },
  );

  testWidgets('preview shows the actual plan and saves without dispatching', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1100, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final container = ProviderContainer();
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: CardModeScreen()),
      ),
    );
    final table = container.read(cardTableControllerProvider);
    table.toggleCardSelection('spades_fix');
    table.toggleCardSelection('diamonds_tests');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 450));
    expect(find.text('Send 2 requests'), findsOneWidget);
    await tester.tap(find.text('Preview'));
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 450));
    expect(find.text('2 requests'), findsOneWidget);
    expect(find.text('Keep in reach'), findsNWidgets(2));
    await tester.tap(find.text('Keep in reach').first);
    await tester.pump();
    expect(find.text('Stop keeping'), findsOneWidget);
    await tester.tap(find.text('Save workflow'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 450));
    final state = container.read(cardTableProvider);
    expect(state.progress.savedHands.keys.single, 'Patch Bug → Add Tests');
    expect(state.isExecuting, isFalse);
    expect(state.queue, isEmpty);
    table.clearSelection();
    await tester.pump();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.digit1);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
    await tester.pump();
    expect(container.read(cardTableProvider).selectedCardIds, [
      'spades_fix',
      'diamonds_tests',
    ]);
    expect(container.read(cardTableProvider).isExecuting, isFalse);
    expect(tester.takeException(), isNull);
  });
}
