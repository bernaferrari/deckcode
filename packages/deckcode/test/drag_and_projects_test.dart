import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:deckcode/card_mode/card_mode_screen.dart';
import 'package:deckcode/card_mode/table_provider.dart';
import 'package:deckcode/home/home_panel.dart';
import 'package:deckcode/projects/projects_provider.dart';
import 'package:deckcode/terminal/models/session.dart';

void main() {
  setUp(
    () => SharedPreferences.setMockInitialValues({
      'deckcode.progress.v1': '{"practiced":true}',
    }),
  );

  group('placeCard', () {
    test('cards keep the slot they land in, and trade places when moved', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final table = container.read(cardTableControllerProvider);
      final ids = [
        for (final c in container.read(cardTableProvider).hand) c.id,
      ];
      List<String?> slots() => container.read(cardTableProvider).slotIds;
      List<String> selected() =>
          container.read(cardTableProvider).selectedCardIds;

      table.placeCard(ids[0], 2);
      expect(slots(), [null, null, ids[0], null]);

      table.placeCard(ids[1], 0);
      expect(selected(), [ids[1], ids[0]]);

      // Moving a slot card onto another trades them.
      table.placeCard(ids[0], 0);
      expect(slots(), [ids[0], null, ids[1], null]);

      // A hand card dropped on a filled slot swaps with it: the card that
      // was there goes back to the hand.
      table.placeCard(ids[2], 0);
      expect(slots(), [ids[2], null, ids[1], null]);
      expect(selected(), isNot(contains(ids[0])));

      // No index: first open slot.
      table.placeCard(ids[3]);
      expect(slots(), [ids[2], ids[3], ids[1], null]);
    });

    test('tapped cards line up in the order the work happens', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final table = container.read(cardTableControllerProvider);
      final hand = {
        for (final c in container.read(cardTableProvider).hand) c.id,
      };
      const wanted = [
        'clubs_diff',
        'diamonds_bugs',
        'spades_fix',
        'diamonds_tests',
      ];
      expect(hand, containsAll(wanted));

      // Picked backwards, they still read: look, find, fix, test.
      for (final id in wanted.reversed) {
        table.toggleCardSelection(id);
      }
      expect(container.read(cardTableProvider).slotIds, wanted);

      // Taking one away leaves its slot open; tapped back, it slots in order.
      table.toggleCardSelection('diamonds_bugs');
      expect(container.read(cardTableProvider).slotIds, [
        'clubs_diff',
        null,
        'spades_fix',
        'diamonds_tests',
      ]);
      table.toggleCardSelection('diamonds_bugs');
      expect(container.read(cardTableProvider).slotIds, wanted);
    });
  });

  testWidgets('dragging a hand card onto the felt puts it in play', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 820);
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
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 500));
    }

    final first = container.read(cardTableProvider).hand.first;
    final card = find.text(first.title).last;
    await tester.drag(card, const Offset(300, -360));
    await tester.pump(const Duration(milliseconds: 500));

    expect(container.read(cardTableProvider).selectedCardIds, [first.id]);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
  });

  group('projects', () {
    test('sessions group under their folder, latest project first', () {
      final now = DateTime(2026, 11, 25, 12);
      final sessions = [
        Session(
          id: 'a',
          name: 'a',
          workingDirectory: '/x/api',
          lastActive: now.subtract(const Duration(hours: 3)),
        ),
        Session(
          id: 'b',
          name: 'b',
          workingDirectory: '/x/web',
          lastActive: now,
        ),
        Session(
          id: 'c',
          name: 'c',
          workingDirectory: '/x/api',
          lastActive: now.subtract(const Duration(hours: 1)),
        ),
      ];
      final groups = groupSessionsByProject(sessions, const [
        Project('/x/empty'),
      ]);

      expect([for (final g in groups) g.$1.name], ['web', 'api', 'empty']);
      expect([for (final s in groups[1].$2) s.id], ['c', 'a']);
      expect(groups[2].$2, isEmpty);
    });

    test('relative times stay short', () {
      final now = DateTime(2026, 11, 25, 12);
      expect(relativeTime(now, now: now), 'now');
      expect(
        relativeTime(now.subtract(const Duration(minutes: 5)), now: now),
        '5m',
      );
      expect(
        relativeTime(now.subtract(const Duration(hours: 2)), now: now),
        '2h',
      );
      expect(
        relativeTime(now.subtract(const Duration(days: 3)), now: now),
        '3d',
      );
      expect(
        relativeTime(now.subtract(const Duration(days: 15)), now: now),
        '2w',
      );
    });

    test('a session takes its title from the first prompt', () {
      final s = Session(id: '1', name: 'Claude');
      expect(s.displayTitle, 'New session');
      expect(s.copyWith(title: 'Fix login').displayTitle, 'Fix login');
    });
  });
}
