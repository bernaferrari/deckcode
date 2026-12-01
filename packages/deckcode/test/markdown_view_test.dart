import 'package:deckcode/terminal/widgets/markdown_view.dart';
import 'package:deckcode/theme/deck_icons.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _style = MarkdownStyle(
  p: TextStyle(fontSize: 13),
  h1: TextStyle(fontSize: 21),
  h2: TextStyle(fontSize: 18),
  h3: TextStyle(fontSize: 15),
  code: TextStyle(fontFamily: 'PlexMono'),
  strong: TextStyle(fontWeight: FontWeight.w600),
  em: TextStyle(fontStyle: FontStyle.italic),
  link: TextStyle(decoration: TextDecoration.underline),
  rule: Color(0x22000000),
  quoteBar: Color(0x33000000),
);

void main() {
  testWidgets('renders an agent reply: blocks, inline styles and code', (
    tester,
  ) async {
    final fenced = <(String, String, String?)>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MarkdownView(
            style: _style,
            codeBlock: (code, lang, file) {
              fenced.add((code, lang, file));
              return Text('CODE:$code');
            },
            data: '''
# Fixed the bug

Found it in **session state** with `history.length` and *one* [link](x).

- first
- second
  1. nested

- [x] done
- [ ] todo

> quoted

---

| File | Lines |
| ---- | ----- |
| a.dart | +3 |

```dart:lib/a.dart
void main() {}
```
''',
          ),
        ),
      ),
    );

    expect(find.text('Fixed the bug'), findsOneWidget);
    expect(
      find.textContaining('Found it in session state with history.length'),
      findsOneWidget,
    );
    expect(find.text('first'), findsOneWidget);
    expect(find.text('nested'), findsOneWidget);
    expect(find.text('1.'), findsOneWidget);
    Finder glyph(DeckGlyph g) =>
        find.byWidgetPredicate((w) => w is DeckIcon && w.glyph == g);
    expect(glyph(DeckGlyph.boxChecked), findsOneWidget);
    expect(glyph(DeckGlyph.box), findsOneWidget);
    expect(find.text('quoted'), findsOneWidget);
    expect(find.byType(Table), findsOneWidget);
    expect(find.text('a.dart'), findsOneWidget);
    expect(fenced, [('void main() {}', 'dart', 'lib/a.dart')]);
    expect(tester.takeException(), isNull);
  });
}
