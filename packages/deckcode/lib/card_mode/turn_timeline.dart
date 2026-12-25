import '../terminal/models/chat_message.dart';
import 'turn_report.dart';

/// Consecutive tool calls, shown as one line.
class ToolRun {
  final List<ToolCallMessage> calls;
  const ToolRun(this.calls);
}

/// History with each streak of tool calls folded into a [ToolRun].
List<Object> foldToolRuns(List<ChatMessage> history) {
  final out = <Object>[];
  for (final m in history) {
    if (m is ToolCallMessage) {
      if (out.lastOrNull case ToolRun(:final calls)) {
        calls.add(m);
        continue;
      }
      out.add(ToolRun([m]));
    } else {
      out.add(m);
    }
  }
  return out;
}

/// Everything a finished turn did before answering, folded into one line.
class WorkFold {
  final String id;
  final List<Object> items;
  final Duration took;
  final int tools;
  final TurnReport evidence;
  const WorkFold({
    required this.id,
    required this.items,
    required this.took,
    required this.tools,
    required this.evidence,
  });
}

/// A finished turn's answer message, with the turn's copy button.
class TurnAnswer {
  final AgentMessage message;

  /// The whole answer's text, on its last message, for the hover copy.
  final String? replyText;
  const TurnAnswer(this.message, {this.replyText});
}

class CardResult {
  final UserMessage user;
  final List<ChatMessage> events;
  final TurnReport report;
  const CardResult(this.user, this.events, this.report);
}

/// Builds the feed. A streaming update only
/// needs to fold the last request. Never cache an unanswered permission.
class TurnTimeline {
  List<ChatMessage>? _history;
  bool _working = false;
  bool awaitingAnswer = false;
  List<Object> entries = const [];
  Map<String, _CompletedTurn> _finished = {};

  void update(List<ChatMessage> history, {required bool working}) {
    if (identical(history, _history) && working == _working) return;
    awaitingAnswer = false;
    final rows = <Object>[];
    final finished = <String, _CompletedTurn>{};
    var start = history.indexWhere((m) => m is UserMessage);
    if (start < 0) start = history.length;
    rows.addAll(foldToolRuns(history.sublist(0, start)));
    while (start < history.length) {
      final user = history[start] as UserMessage;
      var end = history.indexWhere((m) => m is UserMessage, start + 1);
      if (end < 0) end = history.length;
      rows.add(user);
      final previous = _finished[user.id];
      final live = working && end == history.length;
      if (!live && previous != null && previous.matches(history, start, end)) {
        finished[user.id] = previous;
      } else {
        final events = history.sublist(start + 1, end);
        if (live ||
            events.isEmpty ||
            events.whereType<PermissionMessage>().any((m) => m.isPending)) {
          rows.addAll(foldToolRuns(events));
        } else {
          finished[user.id] = _CompletedTurn(user, events);
        }
      }
      if (finished[user.id] case final turn?) {
        if (end == history.length) awaitingAnswer = turn.awaitingAnswer;
        rows.addAll(turn.rows);
      }
      start = end;
    }
    _working = working;
    _history = history;
    _finished = finished;
    entries = rows;
  }
}

class _CompletedTurn {
  final UserMessage user;
  final List<ChatMessage> events;
  final rows = <Object>[];
  late final bool awaitingAnswer;

  bool matches(List<ChatMessage> history, int start, int end) {
    if (!identical(history[start], user) || end - start - 1 != events.length) {
      return false;
    }
    for (var i = 0; i < events.length; i++) {
      if (!identical(events[i], history[start + 1 + i])) return false;
    }
    return true;
  }

  _CompletedTurn(this.user, this.events) {
    final interrupted = events
        .whereType<SystemMessage>()
        .where((e) => e.endsTurnEarly)
        .lastOrNull;
    final evidence = TurnReport.fromHistory(events);
    awaitingAnswer = interrupted == null && evidence.askedQuestion;
    final body = foldToolRuns(events);
    var cut = body.length;
    if (interrupted == null) {
      while (cut > 0 && body[cut - 1] is AgentMessage) {
        cut--;
      }
    }
    final work = body.take(cut).where((m) => m != interrupted).toList();
    if (work.isNotEmpty) {
      rows.add(
        WorkFold(
          id: user.id,
          items: work,
          tools: events.whereType<ToolCallMessage>().length,
          took: (interrupted ?? events.last).timestamp.difference(
            user.timestamp,
          ),
          evidence: evidence,
        ),
      );
    }
    if (interrupted != null) {
      rows.add(interrupted);
    } else {
      final answer = body.sublist(cut).cast<AgentMessage>();
      final text = answer
          .map((m) => m.text.trim())
          .where((t) => t.isNotEmpty)
          .join('\n\n');
      for (final (i, m) in answer.indexed) {
        rows.add(
          TurnAnswer(m, replyText: i == answer.length - 1 ? text : null),
        );
      }
    }
    if (user.hand?.card != null) rows.add(CardResult(user, events, evidence));
  }
}
