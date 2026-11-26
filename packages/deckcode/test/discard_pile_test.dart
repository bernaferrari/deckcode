import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:deckcode/card_mode/card_mode_screen.dart';
import 'package:deckcode/card_mode/table_provider.dart';
import 'package:deckcode/card_mode/playing_card.dart';

Finder _painter(String name) => find.byWidgetPredicate(
  (w) => w is CustomPaint && w.painter.runtimeType.toString() == name,
);

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('dropping a card on the discard pile burns it and draws anew', (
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
          home: CardModeScreen(onExitCardMode: () {}),
        ),
      ),
    );
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }

    final hand = container.read(cardTableProvider).hand;
    final victim = hand[2];
    final start = tester.getCenter(
      find
          .byWidgetPredicate((w) => w is PlayingCard && w.card.id == victim.id)
          .first,
    );
    final pile = tester.getCenter(find.text('Discard')) - const Offset(0, 70);

    final g = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await g.addPointer(location: start - const Offset(0, 40));
    await g.moveTo(start);
    await tester.pump(const Duration(milliseconds: 300));
    await g.down(start);
    await tester.pump(const Duration(milliseconds: 50));
    for (var i = 1; i <= 12; i++) {
      await g.moveTo(Offset.lerp(start, pile, i / 12)!);
      await tester.pump(const Duration(milliseconds: 16));
    }
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('Let go to discard'), findsOneWidget);

    await g.up();
    await tester.pump(const Duration(milliseconds: 120));
    expect(_painter('_BurnFlarePainter'), findsOneWidget);

    await tester.pump(const Duration(seconds: 1));
    expect(_painter('_BurnFlarePainter'), findsNothing);
    final after = container.read(cardTableProvider).hand.map((c) => c.id);
    expect(after, isNot(contains(victim.id)));
    expect(after.length, hand.length);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
  });
}
