import 'dart:io';
import 'package:deckcode/app/app.dart';
import 'package:deckcode/card_mode/shell_panel.dart';
import 'package:deckcode/card_mode/composer.dart';
import 'package:deckcode/terminal/terminal_provider.dart';
import 'package:deckcode/theme/deck_button.dart';
import 'package:deckcode/history/history_screen.dart';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:deckcode/card_mode/card_mode_screen.dart';
import 'package:deckcode/card_mode/shell_provider.dart';
import 'package:deckcode/card_mode/table_provider.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('terminal fits the minimum window beside an expanded sidebar', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({'sidebar_compact': false});
    tester.view.physicalSize = const Size(1040, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const App());
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    final container = ProviderScope.containerOf(
      tester.element(find.byType(AppScreen)),
    );
    container.read(shellControllerProvider).open();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.bySemanticsLabel('Close terminal'), findsWidgets);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets(
    'a closed draft reopens from a full-width dialog on the compact rail',
    (tester) async {
      tester.view.physicalSize = const Size(1040, 720);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(const App());
      await tester.pump(const Duration(milliseconds: 500));
      final container = ProviderScope.containerOf(
        tester.element(find.byType(AppScreen)),
      );
      final terminal = container.read(terminalProvider.notifier);
      final id = terminal.activeSession.id;
      await tester.enterText(find.byType(TextField).first, 'Keep my draft');
      await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyW);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(terminal.activeSession.id, isNot(id));
      await tester.tap(find.byTooltip('Closed sessions'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(
        tester.getSize(find.byType(HistoryScreen)).width,
        greaterThan(400),
      );
      await tester.tap(find.text('Draft: Keep my draft'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(terminal.activeSession.id, id);
      expect(
        tester.widget<TextField>(find.byType(TextField).first).controller!.text,
        'Keep my draft',
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 3));
    },
  );

  testWidgets('a keyboard user can focus and activate a painted control', (
    tester,
  ) async {
    var count = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: DeckButton(
          label: 'Pick card',
          onTap: () => count++,
          child: const Text('Pick'),
        ),
      ),
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    expect(count, 2);
    expect(find.bySemanticsLabel('Pick card'), findsOneWidget);
  });

  testWidgets(
    'terminal history restores unsent input and a busy terminal keeps it',
    (tester) async {
      final entry = ShellEntry(
        id: 1,
        command: 'previous command',
        startedAt: DateTime.now(),
      );
      final focus = FocusNode();
      addTearDown(focus.dispose);
      final c = ProviderContainer(
        overrides: [
          shellProvider.overrideWithValue(
            ShellState(cwd: '/tmp', entries: [entry], isOpen: true),
          ),
        ],
      );
      addTearDown(c.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: c,
          child: MaterialApp(
            home: Scaffold(
              body: ShellPanel(
                focusNode: focus,
                onPin: (_) {},
                onAskAgent: (_) {},
              ),
            ),
          ),
        ),
      );
      final field = find.byType(TextField);
      String input() => tester.widget<TextField>(field).controller!.text;
      await tester.showKeyboard(field);
      await tester.enterText(field, 'unfinished');
      await tester.pump();
      expect(input(), 'unfinished', reason: 'typing into the running terminal');
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      expect(input(), 'unfinished');
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      expect(input(), 'previous command');
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      expect(input(), 'unfinished');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      expect(input(), 'unfinished');
    },
  );

  group('ShellNotifier', () {
    test('runs a command and captures output and exit code', () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final entry = await container
          .read(shellControllerProvider)
          .run('echo hello deck');

      expect(entry, isNotNull);
      expect(entry!.exitCode, 0);
      expect(entry.output.trim(), 'hello deck');
      expect(container.read(shellProvider).isOpen, isTrue);
    });

    test('reports failures with their exit code', () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final entry = await container
          .read(shellControllerProvider)
          .run('echo boom >&2; exit 3');

      expect(entry!.exitCode, 3);
      expect(entry.failed, isTrue);
      expect(entry.output, contains('boom'));
      expect(shellEntryAsContext(entry), contains('(exit 3)'));
    });

    test('cd changes the working directory for later commands', () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final tmp = Directory.systemTemp.createTempSync('deck_shell');
      addTearDown(() => tmp.deleteSync(recursive: true));

      final shell = container.read(shellControllerProvider);
      await shell.run('cd ${tmp.path}');
      final pwd = await shell.run('pwd');

      expect(pwd!.output.trim(), tmp.resolveSymbolicLinksSync());
      final spaced = Directory('${tmp.path}/My Project')..createSync();
      final compound = await shell.run('cd "My Project" && pwd');
      expect(compound!.exitCode, 0);
      expect(compound.output.trim(), spaced.resolveSymbolicLinksSync());
      expect(
        (await shell.run('pwd'))!.output.trim(),
        spaced.resolveSymbolicLinksSync(),
      );
      final missing = await shell.run('cd does-not-exist');
      expect(missing!.exitCode, 1);
    });
  });

  testWidgets('number keys pick cards and Escape clears the hand', (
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
    await tester.pump(const Duration(milliseconds: 800));

    final hand = container.read(cardTableProvider).hand;
    await tester.sendKeyEvent(LogicalKeyboardKey.digit1);
    await tester.sendKeyEvent(LogicalKeyboardKey.digit3);
    await tester.pump(const Duration(milliseconds: 400));

    // A picked card leaves the hand, so the cards after it renumber.
    expect(container.read(cardTableProvider).selectedCardIds, [
      hand[0].id,
      hand[3].id,
    ]);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump(const Duration(milliseconds: 400));
    expect(container.read(cardTableProvider).selectedCardIds, isEmpty);

    await tester.sendKeyEvent(LogicalKeyboardKey.backquote);
    await tester.pump(const Duration(milliseconds: 400));
    expect(container.read(shellProvider).isOpen, isTrue);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets(
    'demo messages starting with ! and dollar amounts never run locally',
    (tester) async {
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
      await tester.pump(const Duration(milliseconds: 800));

      final composer = find.descendant(
        of: find.byType(Composer),
        matching: find.byType(TextField),
      );
      expect(composer, findsOneWidget);
      await tester.showKeyboard(composer);
      await tester.enterText(composer, '!echo deckcode-bang');
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump(const Duration(milliseconds: 400));
      await tester.enterText(composer, r'$50 cart');
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      final shell = container.read(shellProvider);
      expect(shell.isOpen, isFalse);
      expect(shell.entries, isEmpty);
      expect(container.read(cardTableProvider).queue.single.text, r'$50 cart');
      await container.read(cardTableControllerProvider).cancelExecution();
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 2));
    },
  );
}
