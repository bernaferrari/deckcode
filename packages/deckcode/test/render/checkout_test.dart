import 'package:acp_client/acp_client.dart';
import 'package:deckcode/app/settings_provider.dart';
import 'package:deckcode/card_mode/project_picker.dart';
import 'package:deckcode/projects/projects_provider.dart';
import 'package:material_ui/material_ui.dart';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:deckcode/app/app.dart';
import 'package:deckcode/card_mode/card_receipt.dart';
import 'package:deckcode/card_mode/playing_card.dart';
import 'render_harness.dart';

void main() {
  testWidgets('checkout demo reaches inspectable results without a CLI', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await loadAppFonts();
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const App());
    final film = Platform.environment['FILM_DIR'];
    var frame = 0;
    Future<void> advance(int ticks) async {
      for (var i = 0; i < ticks; i++) {
        await tester.pump(const Duration(milliseconds: 50));
        if (film != null) {
          final view = tester.binding.renderViews.first;
          final layer = view.debugLayer! as OffsetLayer;
          await tester.runAsync(() async {
            final image = await layer.toImage(Offset.zero & view.size);
            final data = await image.toByteData(format: ui.ImageByteFormat.png);
            File(
              '$film/${frame++}.png',
            ).writeAsBytesSync(data!.buffer.asUint8List());
            image.dispose();
          });
        }
      }
    }

    await advance(50);
    expect(find.byType(PlayingCard), findsNWidgets(3));
    expect(find.text('Open folder'), findsOneWidget);
    await shoot(tester, 'practice');
    if (film == null) {
      await tester.tap(find.text('Preview requests'));
      await advance(10);
      expect(find.text('2 requests'), findsOneWidget);
      expect(find.text('1   Patch Bug'), findsOneWidget);
      expect(find.text('2   Add Tests'), findsOneWidget);
      expect(find.text('Save hand'), findsNothing);
      await tester.tap(find.text('Done'));
      await advance(10);
    }
    await tester.tap(find.text('Play checkout demo'));
    await advance(275);
    await shoot(tester, 'results');
    expect(find.textContaining('Checks passed'), findsWidgets);
    expect(find.text('Open folder'), findsOneWidget);
    await tester.tap(
      find.descendant(
        of: find.byType(CardReceipt).last,
        matching: find.textContaining('Checks passed'),
      ),
    );
    await advance(60);
    expect(find.text('Copy answer'), findsWidgets);
    await shoot(tester, 'receipt');
    await tester.tap(find.text('Done').last);
    await advance(15);
    await tester.tap(find.byTooltip('My collection'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('My collection'), findsOneWidget);
    await shoot(tester, 'collection');
    await tester.tap(find.text('Done').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    final choice = showDialog<String>(
      context: tester.element(find.byType(CardReceipt).last),
      builder: (_) => const ProjectAgentDialog(
        project: Project('/sample/checkout'),
        settings: SettingsState(
          agents: [
            AgentConfig(
              id: 'claude-code',
              name: 'Claude Code',
              command: 'claude',
            ),
            AgentConfig(id: 'codex', name: 'Codex', command: 'codex'),
          ],
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await shoot(tester, 'choose-agent');
    await tester.tap(find.text('Codex').last);
    await tester.pump();
    expect(await choice, 'codex');
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 2));
  }, skip: renderDir == null);
}
