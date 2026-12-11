import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:deckcode/app/app.dart';
import 'package:deckcode/card_mode/playing_card.dart';
import 'package:deckcode/card_mode/table_provider.dart';

import 'render_harness.dart';

Future<void> settle(WidgetTester tester, [int frames = 20]) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  setUp(
    () => SharedPreferences.setMockInitialValues({
      'flutter.sidebar_compact': false,
      'deckcode.progress.v1': '{"practiced":true}',
    }),
  );

  testWidgets('render the sidebar, goal details and drag layer', (
    tester,
  ) async {
    await loadAppFonts();
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const App());
    await settle(tester, 40);
    await shoot(tester, 'sidebar');

    final more = find.byTooltip('What this goal needs');
    if (more.evaluate().isNotEmpty) {
      await tester.tap(more.first);
      await settle(tester, 6);
      await shoot(tester, 'goal');
      await tester.tap(find.byTooltip('Hide details').first);
      await settle(tester, 6);
    }

    // Lift a hand card and hold it over the table.
    final container = ProviderScope.containerOf(
      tester.element(find.byType(AppScreen)),
    );
    final card = container.read(cardTableProvider).hand[1];
    final start = tester.getCenter(
      find
          .byWidgetPredicate((w) => w is PlayingCard && w.card.id == card.id)
          .last,
    );
    final g = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await g.addPointer(location: start);
    await g.down(start);
    await tester.pump(const Duration(milliseconds: 50));
    for (var i = 1; i <= 10; i++) {
      await g.moveTo(start - Offset(0, 22.0 * i));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await settle(tester, 6);
    await shoot(tester, 'drag');
    await g.up();
    await settle(tester, 10);

    await tester.tap(find.bySemanticsLabel('Open terminal').first);
    await settle(tester, 10);
    await shoot(tester, 'shell');
    await tester.tap(find.bySemanticsLabel('Close terminal').first);
    await settle(tester, 8);

    await tester.sendKeyEvent(LogicalKeyboardKey.keyF);
    await settle(tester, 8);
    await shoot(tester, 'forge');
    await tester.tapAt(const Offset(20, 450));
    await settle(tester, 8);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 3));
  }, skip: renderDir == null);
}
