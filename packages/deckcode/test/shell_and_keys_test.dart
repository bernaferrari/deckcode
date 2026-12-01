import 'dart:io';
import 'package:deckcode/app/app.dart';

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
          home: CardModeScreen(onExitCardMode: () {}),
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

  testWidgets('a prompt starting with ! runs in the local shell', (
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
          home: CardModeScreen(onExitCardMode: () {}),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 800));

    final composer = find.byWidgetPredicate(
      (w) =>
          w is TextField &&
          (w.decoration?.hintText?.startsWith('Ask') ?? false),
    );
    expect(composer, findsOneWidget);
    await tester.showKeyboard(composer);
    await tester.enterText(composer, '!echo deckcode-bang');
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.runAsync(() => Future.delayed(const Duration(seconds: 1)));
    await tester.pump(const Duration(milliseconds: 400));

    final shell = container.read(shellProvider);
    expect(shell.isOpen, isTrue);
    expect(shell.entries.map((e) => e.command), contains('echo deckcode-bang'));
    // It went to the shell, not to the agent.
    expect(container.read(cardTableProvider).isExecuting, isFalse);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
  });
}
