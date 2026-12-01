// Takes the README screenshots from the real app, driven from inside: taps,
// drags and hovers go through the widget tree, so nothing else on the Mac is
// touched, and `screencapture -l` grabs only Deckcode's window.
//
// The app runs on in-memory preferences seeded with a demo table, so your
// own sessions and settings are never read or changed.
//
//   tool/make_demo_repo.sh /tmp/shots
//   swiftc -O tool/window_id.swift -o /tmp/shots/window_id
//   flutter test integration_test/readme_shots_test.dart -d macos \
//     --dart-define=SHOTS_DIR=/tmp/shots \
//     --dart-define=SHOTS_REPO=/tmp/shots/pocket-ledger \
//     --dart-define=SHOTS_WINDOW_TOOL=/tmp/shots/window_id
import 'dart:io';

import 'package:deckcode/app/app.dart';
import 'package:deckcode/card_mode/joker_card.dart';
import 'package:deckcode/card_mode/playing_card.dart';
import 'package:deckcode/card_mode/table_provider.dart';
import 'package:deckcode/settings/settings_screen.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _out = String.fromEnvironment('SHOTS_DIR');
const _repo = String.fromEnvironment('SHOTS_REPO');
const _windowTool = String.fromEnvironment('SHOTS_WINDOW_TOOL');

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;

  testWidgets('README screenshots', (tester) async {
    if (_repo.isNotEmpty) Directory.current = _repo;
    // A table that's been played a little: five house rules earned, three
    // of them on, one goal cleared.
    SharedPreferences.setMockInitialValues({
      'card_mode': true,
      'sidebar_compact': false,
      'settings_theme_mode': 2,
      'settings_color_index': 0,
      'projects_v1': [?_repo.isEmpty ? null : _repo],
      'deckcode.progress.v1':
          '{"ownedJokers":["joker_min_diff","joker_staff_rigor",'
          '"joker_verify","joker_zero_deps","joker_tdd"],'
          '"offJokers":["joker_zero_deps","joker_tdd"],'
          '"habits":{"joker_tdd":4,"joker_staff_rigor":8,"joker_verify":4,'
          '"joker_zero_deps":2},"declinedAt":{"joker_tdd":4},'
          '"combos":["Look First","Safe Ship","Double Check","Solo"],'
          '"goalsCleared":1}',
    });

    Future<void> wait(int ms) async {
      final end = DateTime.now().add(Duration(milliseconds: ms));
      while (DateTime.now().isBefore(end)) {
        await Future<void>.delayed(const Duration(milliseconds: 16));
        await tester.pump();
      }
    }

    Future<void> shot(String name) async {
      await wait(700);
      final id = (await Process.run(_windowTool, [
        'id',
      ])).stdout.toString().split(' ').first;
      await Process.run('screencapture', [
        '-x',
        '-o',
        '-l$id',
        '$_out/$name.png',
      ]);
    }

    await tester.pumpWidget(const App());
    await wait(3000);
    // The README's frame: 1440 by 900 points.
    await Process.run('osascript', [
      '-e',
      'tell application "System Events" to tell (first process whose '
          'unix id is $pid) to set {position, size} of window 1 to '
          '{{300, 120}, {1440, 900}}',
    ]);
    await wait(3000);

    final container = ProviderScope.containerOf(
      tester.element(find.byType(AppScreen)),
    );
    final table = container.read(cardTableControllerProvider);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: const Offset(1300, 300));

    // The table: three cards that make a Safe Ship.
    for (final title in ['Git Diff', 'Patch Bug', 'Review my change']) {
      final card = container
          .read(cardTableProvider)
          .hand
          .where((c) => c.title == title)
          .firstOrNull;
      if (card != null) table.toggleCardSelection(card.id);
      await wait(500);
    }
    await shot('table');

    // The deck, reading a card.
    await tester.tap(find.textContaining(' left').first);
    await wait(1200);
    await mouse.moveTo(tester.getCenter(find.text('Patch Bug').last));
    await shot('deck');
    await mouse.moveTo(const Offset(1300, 300));
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await wait(800);

    // House rules.
    await tester.tap(find.byType(HouseRules));
    await wait(900);
    await mouse.moveTo(const Offset(900, 460));
    await shot('house-rules');
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await wait(600);
    if (find.text('House rules').evaluate().length > 1) {
      await tester.tapAt(const Offset(700, 450));
      await wait(600);
    }

    // Settings: agents, then appearance.
    showSettingsDialog(tester.element(find.byType(AppScreen)));
    await wait(2500);
    await mouse.moveTo(const Offset(1400, 120));
    await shot('settings');
    await tester.tap(find.text('Appearance').first);
    await wait(900);
    await shot('appearance');
    Navigator.of(tester.element(find.byType(SettingsScreen))).pop();
    await wait(800);

    // Play the hand with the demo agent and let it finish.
    await tester.tap(find.byType(TextField).last);
    await wait(200);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await wait(20000);
    await mouse.moveTo(const Offset(1300, 260));
    await shot('session');

    // Mid-drag from the hand after the run: the drag view over the table.
    // Sent as device events, so the test binding draws no crosshair.
    binding.shouldPropagateDevicePointerEvents = true;
    final lift =
        container
            .read(cardTableProvider)
            .hand
            .where((c) => c.title == 'Add Tests')
            .firstOrNull ??
        container.read(cardTableProvider).hand[2];
    final start = tester.getCenter(
      find
          .byWidgetPredicate((w) => w is PlayingCard && w.card.id == lift.id)
          .first,
    );
    await mouse.moveTo(start);
    await wait(900);
    final hand = TestPointer(7, PointerDeviceKind.mouse);
    void send(PointerEvent e) => binding.handlePointerEvent(e);
    send(hand.hover(start));
    send(hand.down(start));
    await wait(80);
    // Up out of the hand, then onto slot 2, so the slot lights under it.
    var at = start;
    Future<void> glide(Offset to, int steps) async {
      final from = at;
      for (var i = 1; i <= steps; i++) {
        at = Offset.lerp(from, to, i / steps)!;
        send(hand.move(at));
        await wait(16);
      }
    }

    await glide(start - const Offset(0, 160), 10);
    await wait(500);
    final slot = find.text('2');
    await glide(
      slot.evaluate().isEmpty
          ? start - const Offset(80, 320)
          : tester.getCenter(slot.last) - const Offset(0, 6),
      18,
    );
    await shot('drag');
    await glide(start, 16);
    send(hand.up());
    binding.shouldPropagateDevicePointerEvents = false;
    await wait(800);
  });
}
