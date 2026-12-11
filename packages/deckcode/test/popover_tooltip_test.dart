import 'package:deckcode/card_mode/joker_card.dart';
import 'package:deckcode/card_mode/table_provider.dart';
import 'package:deckcode/app/app.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('house rules: a rule tooltip survives the panel rebuilding', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'deckcode.progress.v1': '{"practiced":true}',
    });
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const App());
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.tap(find.byType(HouseRules));
    await tester.pump(const Duration(milliseconds: 600));
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(AppScreen)),
    );
    final first = container.read(cardTableProvider).jokers.first;
    await mouse.moveTo(tester.getCenter(find.text(first.name).last));
    await tester.pump(const Duration(milliseconds: 1500));
    // Toggle a rule while its tooltip shows, then close with Esc.
    await tester.tap(find.text(first.name).last);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 3));
  });
}
