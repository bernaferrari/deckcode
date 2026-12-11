import 'package:deckcode/card_mode/card_deck.dart';
import 'package:deckcode/card_mode/deck_browser.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  const card = PromptCard(
    id: 'read',
    suit: CardSuit.clubs,
    rank: CardRank.ace,
    title: 'Read changes',
    prompt: 'Inspect the current diff.',
    emoji: '',
  );
  testWidgets(
    'arrow keys preview a match, Enter adds it once, no match never forges implicitly',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1280, 760);
      addTearDown(tester.view.reset);
      final pulls = <String>[];
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () => showDeckBrowser(
                context,
                catalog: fullDeck,
                inHand: {},
                discarded: {},
                onPull: (c) => pulls.add(c.id),
                onForge: (_) => fail('Unexpected forge'),
              ),
              child: const Text('Browse'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Browse'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'nosuchcard');
      await tester.pump();
      expect(find.text('No matching cards.'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(pulls, isEmpty);
      await tester.enterText(find.byType(TextField), 'git');
      await tester.pumpAndSettle();
      final second =
          tester.widget<ListTile>(find.byType(ListTile).at(1)).title as Text;
      final target = fullDeck.firstWhere((c) => c.title == second.data);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      expect(find.text(target.title), findsNWidgets(2));
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(pulls, [target.id]);
    },
  );
  for (final width in [1400.0, 890.0]) {
    testWidgets('Tab previews a deck prompt at width $width', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width, 820);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () => showDeckBrowser(
                context,
                catalog: [card],
                inHand: {},
                discarded: {},
                onPull: (_) {},
                onForge: (_) {},
              ),
              child: const Text('Browse'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Browse'));
      await tester.pumpAndSettle();
      final preview = find.text(card.prompt);
      expect(preview, findsNothing);
      for (var step = 0; step < 16 && preview.evaluate().isEmpty; step++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
      }
      expect(preview, findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
