import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:deckcode/card_mode/table_provider.dart';
import 'package:deckcode/terminal/models/chat_message.dart';
import 'package:deckcode/terminal/terminal_provider.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('on a fresh start, the first hand goes to the picked agent', () async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    // Keep both alive, as the app's widgets do.
    container.listen(terminalProvider, (_, _) {});
    container.listen(cardTableProvider, (_, _) {});
    final table = container.read(cardTableControllerProvider);
    // Let startup settle, the way the app would before anyone plays.
    await Future<void>.delayed(const Duration(milliseconds: 300));

    expect(container.read(cardTableProvider).selectedAgentId, 'demo');
    table.toggleCardSelection(container.read(cardTableProvider).hand.first.id);
    await table.playSelectedHand();

    final session = container
        .read(terminalProvider)
        .sessions
        .firstWhere(
          (s) => s.id == container.read(terminalProvider).activeSessionId,
        );
    expect(session.activeAgentName, 'Demo agent');
    final user = session.history.whereType<UserMessage>().single;
    expect(user.hand?.demo, isTrue);
    expect(UserMessage.fromJson(user.toJson()).simulated, isTrue);
    expect(session.history.whereType<AgentMessage>(), isNotEmpty);
    final text = session.history
        .whereType<AgentMessage>()
        .map((m) => m.text)
        .join();
    expect(text, isNot(contains('command not found')));
  });
}
