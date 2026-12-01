import 'package:deckcode/theme/deck_icons.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'render_harness.dart';

void main() {
  testWidgets('render the glyph sheet', (tester) async {
    await loadAppFonts();
    tester.view.physicalSize = const Size(1000, 760);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: ColoredBox(
          color: const Color(0xFF1E3A2C),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final g in DeckGlyph.values)
                SizedBox(
                  width: 112,
                  height: 82,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          DeckIcon(g, size: 32, color: const Color(0xFFEEE7D5)),
                          const SizedBox(width: 10),
                          DeckIcon(g, size: 16, color: const Color(0xFFEEE7D5)),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        g.name,
                        style: const TextStyle(
                          fontSize: 11,
                          color: Color(0xA0EEE7D5),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    await tester.pump();
    await shoot(tester, 'glyphs');
  }, skip: renderDir == null);
}
