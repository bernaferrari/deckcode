import 'package:acp_client/acp_client.dart';
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:deckcode/card_mode/model_picker.dart';

void main() {
  const model = AcpConfigOption(
    id: 'model',
    name: 'Model',
    category: 'model',
    currentValue: 'b',
    values: [
      AcpConfigValue(value: 'a', name: 'GPT-6 Sol', description: 'Fast'),
      AcpConfigValue(value: 'b', name: 'GPT-6 Astra'),
      AcpConfigValue(value: 'c', name: 'GPT-6 Luna'),
    ],
  );
  const effort = AcpConfigOption(
    id: 'effort',
    name: 'Effort',
    category: 'thought_level',
    currentValue: 'medium',
    values: [
      AcpConfigValue(value: 'low', name: 'Low'),
      AcpConfigValue(value: 'medium', name: 'Medium'),
      AcpConfigValue(value: 'high', name: 'High'),
    ],
  );

  const fast = AcpConfigOption(
    id: 'fast',
    name: 'Fast mode',
    currentValue: 'off',
    values: [
      AcpConfigValue(value: 'off', name: 'Off', description: 'Normal speed'),
      AcpConfigValue(value: 'on', name: 'On'),
    ],
  );

  Future<List<(String, String)>> open(WidgetTester tester) async {
    final set = <(String, String)>[];
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.bottomLeft,
            child: Padding(
              padding: const EdgeInsets.all(40),
              child: ModelPicker(
                agents: const [
                  PickerAgent(id: 'codex', name: 'Codex'),
                  PickerAgent(id: 'demo', name: 'Demo agent'),
                ],
                selectedAgentId: 'codex',
                options: const [model, effort, fast],
                link: PickerLink.ready,
                onSelectAgent: (_) {},
                onSetOption: (id, v) => set.add((id, v)),
              ),
            ),
          ),
        ),
      ),
    );
    // The trigger reads as model and effort.
    expect(
      find.text('GPT-6 Astra  Medium', findRichText: true),
      findsOneWidget,
    );
    await tester.tap(find.byType(ModelPicker));
    await tester.pumpAndSettle();
    return set;
  }

  testWidgets('shows models, search and reasoning side by side', (
    tester,
  ) async {
    final set = await open(tester);
    expect(find.text('GPT-6 Sol'), findsOneWidget);
    expect(find.text('Reasoning'), findsOneWidget);
    expect(find.text('High'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'lun');
    await tester.pump();
    expect(find.text('GPT-6 Sol'), findsNothing);
    expect(find.text('GPT-6 Luna'), findsOneWidget);

    // Reasoning changes without closing the panel.
    await tester.tap(find.text('High'));
    await tester.pump();
    expect(set, [('effort', 'high')]);
    expect(find.text('Reasoning'), findsOneWidget);
  });

  testWidgets('arrow keys and enter pick a model and close', (tester) async {
    final set = await open(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(set, [('model', 'c')]);
    expect(find.text('Reasoning'), findsNothing);
  });

  testWidgets(
    'the agent list stays on screen and can be dismissed from the keyboard',
    (tester) async {
      tester.view.physicalSize = const Size(1040, 720);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Align(
              alignment: Alignment.bottomRight,
              child: ModelPicker(
                agents: const [
                  PickerAgent(id: 'demo', name: 'Demo agent'),
                  PickerAgent(id: 'local', name: 'Local shell'),
                ],
                selectedAgentId: 'demo',
                options: const [],
                link: PickerLink.none,
                onSelectAgent: (_) {},
                onSetOption: (_, _) {},
              ),
            ),
          ),
        ),
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      final shell = find.text('Local shell');
      expect(shell, findsOneWidget);
      expect(tester.getRect(shell).right, lessThan(1040));
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(shell, findsNothing);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(shell, findsOneWidget);
      await tester.tap(shell);
      await tester.pumpAndSettle();
      expect(shell, findsNothing);
    },
  );

  testWidgets('hovering rows and the trigger does not throw', (tester) async {
    await open(tester);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);
    for (final t in [
      'GPT-6 Sol',
      'GPT-6 Luna',
      'High',
      'Off',
      'On',
      'Fast mode',
    ]) {
      await mouse.moveTo(tester.getCenter(find.text(t)));
      await tester.pump(const Duration(seconds: 2));
    }
    await mouse.moveTo(tester.getCenter(find.byType(ModelPicker).first));
    await tester.pump(const Duration(seconds: 2));
    expect(tester.takeException(), isNull);
  });
}
