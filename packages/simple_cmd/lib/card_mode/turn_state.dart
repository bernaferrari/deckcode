import 'package:simple_cmd/terminal/models/chat_message.dart';
import 'package:simple_cmd/terminal/widgets/plan_widget.dart';

enum TurnPhase { idle, working, needsYou, done }

/// Whose move it is, and what the agent is doing right now.
class TurnState {
  final TurnPhase phase;

  /// What the agent is doing (working), asking (needs you), or did (done).
  final String detail;
  final DateTime? startedAt;
  final Duration? took;

  /// The turn ended because the user stopped it.
  final bool stopped;

  const TurnState(
    this.phase, {
    this.detail = '',
    this.startedAt,
    this.took,
    this.stopped = false,
  });

  static TurnState from({
    required List<ChatMessage> history,
    required bool isWorking,
    String? statusMessage,
    bool stopped = false,
  }) {
    final userIndex = history.lastIndexWhere((m) => m is UserMessage);
    if (userIndex == -1) {
      return isWorking
          ? const TurnState(TurnPhase.working, detail: 'Starting')
          : const TurnState(TurnPhase.idle);
    }
    final started = history[userIndex].timestamp;
    final turn = history.sublist(userIndex + 1);

    final pending = turn.whereType<PermissionMessage>().where(
      (p) => p.isPending,
    );
    if (pending.isNotEmpty) {
      return TurnState(
        TurnPhase.needsYou,
        detail: pending.last.title,
        startedAt: started,
      );
    }

    if (isWorking) {
      final last = turn.lastOrNull;
      final detail = switch (last) {
        ToolCallMessage(status: ToolCallStatus.running) => last.toolName,
        ThoughtMessage() => 'Thinking',
        AgentMessage() => 'Writing the answer',
        PlanMessage() => _activeStep(last) ?? 'Planning',
        _ =>
          statusMessage == null || statusMessage == 'Processing...'
              ? 'Starting'
              : statusMessage,
      };
      return TurnState(TurnPhase.working, detail: detail, startedAt: started);
    }

    final tools = turn.whereType<ToolCallMessage>().length;
    final end = switch (turn.lastOrNull) {
      ThoughtMessage t => t.updatedAt,
      final m? => m.timestamp,
      null => started,
    };
    return TurnState(
      TurnPhase.done,
      detail: tools == 0 ? '' : (tools == 1 ? '1 tool' : '$tools tools'),
      took: end.difference(started),
      stopped: stopped,
    );
  }

  static String? _activeStep(PlanMessage plan) {
    for (final item in plan.items) {
      final (state, text) = parsePlanStep(item);
      if (state == PlanStepState.active) return text;
    }
    return null;
  }
}
