import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:deckcode/card_mode/card_mode_screen.dart';
import 'package:deckcode/card_mode/repo_chip.dart';
import 'package:deckcode/card_mode/repo_radar.dart';
import 'package:deckcode/card_mode/table_provider.dart';

const _repo = RepoSnapshot(
  isGitRepo: true,
  branch: 'fix-rounding',
  root: '/tmp/pocket-ledger',
  changedFileCount: 3,
  insertions: 14,
  deletions: 2,
  changedFiles: ['lib/money.dart', 'lib/ledger.dart', 'test/money_test.dart'],
);

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('the repo chip opens its panel and it stays open', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.topRight,
            child: RepoChip(
              repo: _repo,
              loadBranches: () async => ['fix-rounding', 'main'],
              onSwitch: (_) async => null,
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byType(RepoChip));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Changes'), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Changes'), findsOneWidget);
  });

  testWidgets('on the table, the repo chip stays open too', (tester) async {
    tester.view.physicalSize = const Size(1400, 900);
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
    container.read(cardTableControllerProvider).debugSetRepo(_repo);
    await tester.pump(const Duration(milliseconds: 200));

    await tester.tap(find.byType(RepoChip));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Changes'), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Changes'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
  });
}
