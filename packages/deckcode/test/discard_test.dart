import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:deckcode/card_mode/card_mode_screen.dart';
import 'package:deckcode/card_mode/table_provider.dart';
import 'package:deckcode/card_mode/playing_card.dart';

void main() {
  setUp(
    () => SharedPreferences.setMockInitialValues({
      'deckcode.progress.v1': '{"practiced":true}',
    }),
  );

  testWidgets('hovering a card offers to discard it from the hand actions', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1400, 860);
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

    final hand = container.read(cardTableProvider).hand;
    final victim = hand[2];
    final at = tester.getCenter(
      find
          .byWidgetPredicate((w) => w is PlayingCard && w.card.id == victim.id)
          .first,
    );

    final g = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await g.addPointer(location: at - const Offset(0, 300));
    await g.moveTo(at);
    await tester.pump(const Duration(milliseconds: 400));

    // Hovering a card wakes the Discard link in the row of hand actions;
    // it keeps that card while the pointer travels to it.
    final link = find.textContaining('Discard', findRichText: true);
    expect(link, findsWidgets);
    final target = tester.getCenter(link.last);
    await g.moveTo(target);
    await tester.pump(const Duration(milliseconds: 200));
    await g.down(target);
    await g.up();
    await tester.pump(const Duration(seconds: 2));

    final after = container.read(cardTableProvider).hand.map((c) => c.id);
    expect(after, isNot(contains(victim.id)));
    expect(after.length, hand.length);

    await g.removePointer();
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
  });
}
