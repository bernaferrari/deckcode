import 'package:dev_cleaner/terminal/views/terminal_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('TerminalPage renders and shows input', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({});

    await tester.pumpWidget(MaterialApp(home: TerminalPage()));

    // Verify input exists
    expect(find.byType(TextField), findsOneWidget);

    // Verify initial help message
    await tester.pumpAndSettle();
    expect(find.byType(MarkdownBody), findsOneWidget);
  });
}
