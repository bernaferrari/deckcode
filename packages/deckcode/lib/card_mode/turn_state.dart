import 'dealer.dart' show looksLikeVerification;
import 'package:deckcode/terminal/models/chat_message.dart';
import 'transcript.dart' show ToolKind, toolKindOf;
import 'package:deckcode/terminal/widgets/plan_widget.dart';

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

  /// What the finished turn scored.
  final HandScore score;

  const TurnState(
    this.phase, {
    this.detail = '',
    this.startedAt,
    this.took,
    this.stopped = false,
    this.score = HandScore.none,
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
      score: HandScore.ofTurn(
        turn,
        activeRules: (history[userIndex] as UserMessage).activeRules,
        hand: (history[userIndex] as UserMessage).hand,
      ),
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

/// What a finished turn earned, scored from what the agent actually did:
/// chips for real work, a multiplier for playing well.
class HandScore {
  /// Each source of chips, and of multiplier, with its label.
  final List<(String, int)> chipItems;
  final List<(String, double)> multItems;

  const HandScore(this.chipItems, this.multItems);

  int get chips =>
      chipItems.fold(0, (sum, item) => sum + item.$2).clamp(0, 1 << 20);
  double get mult => multItems.fold(1.0, (m, item) => m + item.$2);
  int get total => (chips * mult).round();

  static const none = HandScore([], []);

  /// Scores the turn after the last prompt in [history].
  static HandScore of(List<ChatMessage> history) {
    final start = history.lastIndexWhere((m) => m is UserMessage);
    if (start == -1) return none;
    return ofTurn(
      history.sublist(start + 1),
      activeRules: (history[start] as UserMessage).activeRules,
      hand: (history[start] as UserMessage).hand,
    );
  }

  /// [hand] is the combo the prompt was played as: its chips and mult are
  /// the base the agent's work adds to. A typed prompt is a plain hand.
  static HandScore ofTurn(
    List<ChatMessage> turn, {
    int activeRules = 0,
    PlayedHand? hand,
  }) {
    if (turn.whereType<SystemMessage>().any(
      (message) => message.endsTurnEarly,
    )) {
      return none;
    }
    var edits = 0;
    var runs = 0;
    var failed = 0;
    for (final m in turn.whereType<ToolCallMessage>()) {
      if (m.status == ToolCallStatus.failed) {
        failed++;
        continue;
      }
      if (m.status != ToolCallStatus.completed) continue;
      final check = looksLikeVerification(m.commandOrTitle);
      switch (check || m.command != null
          ? ToolKind.run
          : toolKindOf(m.toolName)) {
        case ToolKind.edit:
          edits++;
        case ToolKind.run:
          if (check) runs++;
        default:
          break;
      }
    }
    final answered = turn.whereType<AgentMessage>().any(
      (m) => m.text.trim().isNotEmpty,
    );
    final cappedEdits = edits.clamp(0, 6);
    final cappedRuns = runs.clamp(0, 4);
    final chipItems = <(String, int)>[
      if (hand != null && hand.chips > 0)
        (hand.name, hand.chips)
      else
        ('Hand', 10),
      if (cappedEdits > 0)
        (
          cappedEdits == 1 ? 'Edited a file' : 'Edited $cappedEdits files',
          15 * cappedEdits,
        ),
      if (cappedRuns > 0)
        (
          cappedRuns == 1 ? 'Ran a check' : 'Ran $cappedRuns checks',
          10 * cappedRuns,
        ),
      if (answered) ('Answered', 5),
      if (failed > 0)
        (failed == 1 ? 'A tool failed' : '$failed tools failed', -10 * failed),
    ];
    final multItems = <(String, double)>[
      if (hand != null && hand.mult > 1) (hand.name, hand.mult - 1),
      // A played hand's mult already counts the rules that were on.
      if (activeRules > 0 && hand == null)
        (
          activeRules == 1 ? '1 house rule' : '$activeRules house rules',
          0.5 * activeRules,
        ),
      if (edits > 0 && runs > 0 && failed == 0) ('Verified its work', 1.0),
    ];
    return HandScore(chipItems, multItems);
  }

  /// Every turn in [history], in order, with its prompt.
  static List<(UserMessage, HandScore)> perTurn(List<ChatMessage> history) {
    final out = <(UserMessage, HandScore)>[];
    var start = -1;
    for (var i = 0; i <= history.length; i++) {
      if (i == history.length || history[i] is UserMessage) {
        if (start != -1 && i - start > 1) {
          final user = history[start] as UserMessage;
          out.add((
            user,
            ofTurn(
              history.sublist(start + 1, i),
              activeRules: user.activeRules,
              hand: user.hand,
            ),
          ));
        }
        start = i;
      }
    }
    return out;
  }

  /// Every turn in [history], added up.
  static int sessionTotal(List<ChatMessage> history) {
    var total = 0;
    var start = -1;
    for (var i = 0; i <= history.length; i++) {
      if (i == history.length || history[i] is UserMessage) {
        if (start != -1) {
          total += ofTurn(
            history.sublist(start + 1, i),
            activeRules: (history[start] as UserMessage).activeRules,
            hand: (history[start] as UserMessage).hand,
          ).total;
        }
        start = i;
      }
    }
    return total;
  }
}
