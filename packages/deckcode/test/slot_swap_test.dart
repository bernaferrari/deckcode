import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:deckcode/card_mode/card_mode_screen.dart';
import 'package:deckcode/card_mode/table_provider.dart';

Future<void> _settle(WidgetTester tester, [int frames = 20]) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('dragging a played card onto a filled slot swaps the two', (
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
    await _settle(tester, 30);

    await tester.sendKeyEvent(LogicalKeyboardKey.digit1);
    await tester.sendKeyEvent(LogicalKeyboardKey.digit1);
    await tester.sendKeyEvent(LogicalKeyboardKey.digit1);
    await _settle(tester);
    final before = container.read(cardTableProvider).slotIds;
    expect(before.whereType<String>().length, 3);

    final from = tester.getCenter(find.byKey(ValueKey('slot_${before[0]}')));
    final to = tester.getCenter(find.byKey(ValueKey('slot_${before[2]}')));
    final g = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await g.addPointer(location: from);
    await tester.pump();
    await g.down(from);
    for (var i = 1; i <= 12; i++) {
      await g.moveTo(Offset.lerp(from, to, i / 12)!);
      await tester.pump(const Duration(milliseconds: 16));
    }
    await g.up();
    await _settle(tester);

    final after = container.read(cardTableProvider).slotIds;
    expect(after[0], before[2]);
    expect(after[2], before[0]);
    expect(after[1], before[1]);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
  });
}
