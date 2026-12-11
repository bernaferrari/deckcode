import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:deckcode/card_mode/card_hand.dart';
import 'package:deckcode/card_mode/card_mode_screen.dart';
import 'package:deckcode/card_mode/table_provider.dart';
import 'package:deckcode/card_mode/playing_card.dart';

void main() {
  setUp(
    () => SharedPreferences.setMockInitialValues({
      'deckcode.progress.v1': '{"practiced":true}',
    }),
  );

  testWidgets('a card dragged out of the deck closes it and lands in a slot', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1400, 900);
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
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }

    await tester.tap(find.textContaining(' left').first);
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('The deck'), findsOneWidget);

    // A deck card that isn't in the hand yet.
    final inHand = {
      for (final c in container.read(cardTableProvider).hand) c.id,
    };
    final tile = find.byWidgetPredicate(
      (w) => w is PlayingCard && !w.showRole && !inHand.contains(w.card.id),
    );
    final card = (tester.widget(tile.first) as PlayingCard).card;
    final start = tester.getCenter(tile.first);

    final g = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await g.addPointer(location: start);
    await g.down(start);
    await tester.pump(const Duration(milliseconds: 50));
    await g.moveTo(start + const Offset(0, 30));
    await tester.pump(const Duration(milliseconds: 50));

    // The deck gets out of the way; the card is now in the hand and held.
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('The deck'), findsNothing);
    expect(CardAnchors.lifted.value, card.id);
    expect(
      container.read(cardTableProvider).hand.map((c) => c.id),
      contains(card.id),
    );

    // The drag layer's first slot takes it.
    final slot = tester.getCenter(find.text('1').last);
    for (var i = 1; i <= 10; i++) {
      await g.moveTo(Offset.lerp(start + const Offset(0, 30), slot, i / 10)!);
      await tester.pump(const Duration(milliseconds: 16));
    }
    await g.up();
    await tester.pump(const Duration(seconds: 1));

    expect(container.read(cardTableProvider).slotIds.first, card.id);
    expect(CardAnchors.dragging.value, isFalse);

    await g.removePointer();
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
  });
}
