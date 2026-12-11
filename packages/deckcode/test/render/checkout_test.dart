import 'dart:io';
import 'package:flutter/widgets.dart';
import 'dart:ui' as ui;
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:deckcode/app/app.dart';
import 'package:deckcode/card_mode/card_receipt.dart';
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
    await shoot(tester, 'practice');
    await tester.tap(find.text('Play checkout demo'));
    await advance(275);
    await shoot(tester, 'results');
    expect(find.textContaining('Checks passed'), findsWidgets);
    expect(find.text('Open your project'), findsOneWidget);
    await tester.tap(find.byType(CardReceipt).last);
    await advance(60);
    expect(find.text('Copy answer'), findsWidgets);
    await tester.tap(find.text('Done').last);
    await advance(15);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 2));
  }, skip: renderDir == null);
}
