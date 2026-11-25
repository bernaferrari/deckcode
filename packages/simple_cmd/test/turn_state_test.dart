import 'package:flutter_test/flutter_test.dart';
import 'package:simple_cmd/card_mode/turn_state.dart';
import 'package:simple_cmd/terminal/models/chat_message.dart';

void main() {
  final t0 = DateTime(2026, 1, 1, 12);
  final user = UserMessage(id: 'u', timestamp: t0, text: 'fix it');

  test('no prompt yet is idle', () {
    expect(
      TurnState.from(history: const [], isWorking: false).phase,
      TurnPhase.idle,
    );
  });

  test('a streaming thought reads as Thinking', () {
    final turn = TurnState.from(
      history: [
        user,
        ThoughtMessage(id: 't', timestamp: t0, text: 'hm', updatedAt: t0),
      ],
      isWorking: true,
    );
    expect(turn.phase, TurnPhase.working);
    expect(turn.detail, 'Thinking');
  });

  test('a running tool names the tool', () {
    final turn = TurnState.from(
      history: [
        user,
        ToolCallMessage(
          id: 'c',
          timestamp: t0,
          toolName: 'Read lib/main.dart',
          callId: 'c',
          status: ToolCallStatus.running,
        ),
      ],
      isWorking: true,
    );
    expect(turn.detail, 'Read lib/main.dart');
  });

  test('a pending permission means it needs you', () {
    final turn = TurnState.from(
      history: [
        user,
        PermissionMessage(
          id: 'p',
          timestamp: t0,
          title: 'Run flutter test',
          options: const [],
        ),
      ],
      isWorking: true,
    );
    expect(turn.phase, TurnPhase.needsYou);
    expect(turn.detail, 'Run flutter test');
  });

  test('a finished turn reports time and tools', () {
    final turn = TurnState.from(
      history: [
        user,
        ToolCallMessage(
          id: 'c',
          timestamp: t0.add(const Duration(seconds: 3)),
          toolName: 'Edit',
          callId: 'c',
          status: ToolCallStatus.completed,
        ),
        AgentMessage(
          id: 'a',
          timestamp: t0.add(const Duration(seconds: 12)),
          text: 'Done',
          agentName: 'Demo',
        ),
      ],
      isWorking: false,
    );
    expect(turn.phase, TurnPhase.done);
    expect(turn.took, const Duration(seconds: 12));
    expect(turn.detail, '1 tool');
  });
}
