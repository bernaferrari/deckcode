import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:deckcode/card_mode/joker_card.dart';
import 'package:deckcode/card_mode/model_picker.dart';
import 'package:deckcode/card_mode/table_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:deckcode/app/app.dart';
import 'package:deckcode/settings/settings_screen.dart';

import 'render_harness.dart';

Future<void> settle(WidgetTester tester, [int frames = 20]) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  setUp(
    () => SharedPreferences.setMockInitialValues({
      'deckcode.progress.v1': '{"practiced":true}',
    }),
  );

  testWidgets('render the main screens', (tester) async {
    await loadAppFonts();
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const App());
    await settle(tester, 40);
    await shoot(tester, 'table');

    showSettingsDialog(tester.element(find.byType(AppScreen)));
    await settle(tester, 8);
    await shoot(tester, 'settings-agents');

    await tester.tap(find.text('Appearance').first);
    await settle(tester, 8);
    await shoot(tester, 'settings-appearance');

    Navigator.of(tester.element(find.byType(SettingsScreen))).pop();
    await settle(tester, 6);

    await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyP);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
    await settle(tester, 12);
    await shoot(tester, 'deck');
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    await mouse.moveTo(tester.getCenter(find.text('Patch Bug').last));
    await settle(tester, 6);
    await shoot(tester, 'deck-read');
    await mouse.removePointer();
    await tester.enterText(find.byType(TextField).last, 'review');
    await settle(tester, 5);
    await shoot(tester, 'card-search');
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await settle(tester, 6);

    final container = ProviderScope.containerOf(
      tester.element(find.byType(AppScreen)),
    );
    final table = container.read(cardTableControllerProvider);
    for (final c in container.read(cardTableProvider).hand.take(3).toList()) {
      table.toggleCardSelection(c.id);
      await settle(tester, 4);
    }
    await settle(tester, 6);
    await shoot(tester, 'picked');
    await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyP);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
    await settle(tester, 8);
    for (
      var i = 0;
      i < 100 && find.text('Reading context…').evaluate().isNotEmpty;
      i++
    ) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 80)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('Reading context…'), findsNothing);
    expect(find.textContaining('Demo simulates replies'), findsOneWidget);
    expect(find.text('Show attached context'), findsNothing);
    await shoot(tester, 'preview');
    await tester.tap(find.text('Done').last);
    await settle(tester, 8);

    await tester.tap(find.byType(HouseRules));
    await settle(tester, 8);
    await shoot(tester, 'house-rules');
    await tester.tapAt(const Offset(300, 500));
    await settle(tester, 6);

    await tester.tap(find.byType(ModelPicker));
    await settle(tester, 8);
    await shoot(tester, 'model-picker');
    await tester.tapAt(const Offset(300, 500));
    await settle(tester, 6);
    if (container.read(cardTableProvider).selectedCardIds.isEmpty) {
      for (final c in container.read(cardTableProvider).hand.take(3).toList()) {
        table.toggleCardSelection(c.id);
      }
      await settle(tester, 6);
    }

    // Play the hand with the demo agent and watch it run.
    await tester.tap(find.byType(TextField).last);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    // The run reads the repo through real IO, which the test clock alone
    // never finishes: let real time pass between frames.
    Future<void> live(int steps) async {
      for (var i = 0; i < steps; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 60)),
        );
        await tester.pump(const Duration(milliseconds: 120));
      }
    }

    await live(25);
    await shoot(tester, 'running');
    await live(160);
    await shoot(tester, 'ran');
    // The transcript scrolled to its top, too.
    await tester.drag(find.byType(Scrollable).first, const Offset(0, 2000));
    await settle(tester, 6);
    await shoot(tester, 'ran-top');

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 3));
  }, skip: renderDir == null);
}
