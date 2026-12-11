import '../terminal/models/chat_message.dart';

/// What a tool call did, read from its title.
enum ToolKind { read, edit, run, search, other }

ToolKind toolKindOf(String toolName) {
  final n = toolName.toLowerCase().split(RegExp(r'[ ·:]')).first;
  if (n.startsWith('`')) return ToolKind.run;
  bool any(List<String> words) => words.any(n.contains);
  if (any(['edit', 'write', 'patch', 'create', 'delete'])) {
    return ToolKind.edit;
  }
  if (any(['read', 'open', 'view', 'cat'])) return ToolKind.read;
  if (any(['grep', 'search', 'find', 'glob', 'list'])) return ToolKind.search;
  if (any([
    'run',
    'exec',
    'bash',
    'shell',
    'command',
    'terminal',
    'test',
    'analy',
    'lint',
  ])) {
    return ToolKind.run;
  }
  return ToolKind.other;
}

// Accept a check invocation, including the command label emitted by ACP tools.
final _toolPrefix = RegExp(
  r'^(?:run_command|bash|shell|terminal|exec_command)\s*[·:]\s*',
  caseSensitive: false,
);
String toolCommand(String title) {
  final command = title.trim().replaceFirst(_toolPrefix, '');
  return command.length >= 2 && command.startsWith("`") && command.endsWith("`")
      ? command.substring(1, command.length - 1)
      : command;
}

final _verifyCommand = RegExp(
  r'^(?:(?:flutter|dart)\s+(?:test|analyze|build)|cargo\s+(?:test|check|clippy|build)|go\s+(?:test|vet|build)|'
  r'(?:python3?\s+-m\s+)?(?:pytest|unittest)|(?:npx\s+)?(?:jest|vitest|tsc|eslint)|'
  r'(?:npm|pnpm|yarn|bun)\s+(?:run\s+)?(?:test|lint|check|typecheck|build)|'
  r'(?:make|gradle|\./gradlew)\s+(?:test|lint|check|build)|(?:swift|xcodebuild)\s+test)(?:\s|$)',
);
bool looksLikeVerification(String title) {
  final command = toolCommand(title);
  if (RegExp(
    r'[;&|\n]|\s(?:--help|-h|--version|--listTests|--collect-only|--dry-run)(?:\s|$)',
  ).hasMatch(command)) {
    return false;
  }
  return _verifyCommand.hasMatch(command);
}

ToolKind activityOf(ToolCallMessage call) => switch (call.kind) {
  'edit' || 'delete' || 'move' => ToolKind.edit,
  'read' => ToolKind.read,
  'search' => ToolKind.search,
  'execute' => ToolKind.run,
  _ =>
    call.command != null || looksLikeVerification(call.commandOrTitle)
        ? ToolKind.run
        : toolKindOf(call.toolName),
};

const reviewInstruction =
    'After reviewing the diff, report your findings on a line starting with "Review completed:" followed by the result.';

final reviewReceipt = RegExp(
  r'^Review completed:[ \t]+\S',
  multiLine: true,
  caseSensitive: false,
);

/// What the agent did in one play, read from the transcript.
class TurnReport {
  final int edits;
  final List<String> failedCommands;
  final List<ToolCallMessage> checks;
  final bool editedSinceCheck;
  final bool? reviewed;
  bool get hasReview => reviewed ?? reviewReceipt.hasMatch(lastAgentText);
  final bool answered;
  final int commands;
  final List<String> failedTitles;
  final List<String> passedCommands;

  /// All observed checks since the last edit passed on their latest run.
  final bool verified;
  final bool askedQuestion;
  final String lastAgentText;

  const TurnReport({
    this.edits = 0,
    this.failedCommands = const [],
    this.checks = const [],
    this.editedSinceCheck = false,
    this.reviewed,
    this.answered = false,
    this.commands = 0,
    this.failedTitles = const [],
    this.passedCommands = const [],
    this.verified = false,
    this.askedQuestion = false,
    this.lastAgentText = '',
  });

  bool get didWork => edits > 0 || commands > 0;

  factory TurnReport.fromHistory(
    Iterable<ChatMessage> history, {
    int since = 0,
  }) {
    var edits = 0;
    var commands = 0;
    final failed = <String>[];
    final commandsByName = <String, bool>{};
    final checks = <ToolCallMessage>[];
    final results = <String, bool>{};
    var editedSinceCheck = false;
    var reviewed = false;
    var lastText = '';
    for (final m in history.skip(since)) {
      switch (m) {
        case ToolCallMessage(:final status):
          if (status == ToolCallStatus.running) continue;
          final success = status == ToolCallStatus.completed;
          final kind = activityOf(m);
          if (!success) failed.add(m.commandOrTitle);
          if (kind == ToolKind.edit && success) {
            edits++;
            results.clear();
            commandsByName.clear();
            editedSinceCheck = true;
            reviewed = false;
          }
          if (kind == ToolKind.run) {
            commands++;
            final command = toolCommand(m.commandOrTitle);
            commandsByName[command] = success;
            if (looksLikeVerification(command)) {
              checks.add(m);
              results[command] = success;
              editedSinceCheck = false;
            }
          }
        case AgentMessage(:final text) when text.trim().isNotEmpty:
          lastText = text;
          if (reviewReceipt.hasMatch(text)) reviewed = true;
        default:
          break;
      }
    }
    // A question quoted in a change summary shouldn't block the queue.
    final ending = lastText.trimRight().replaceFirst(RegExp(r'[*_]+$'), '');

    return TurnReport(
      edits: edits,
      commands: commands,
      failedTitles: failed,
      passedCommands: [
        for (final e in commandsByName.entries)
          if (e.value) e.key,
      ],
      failedCommands: [
        for (final e in commandsByName.entries)
          if (!e.value) e.key,
      ],
      checks: checks,
      editedSinceCheck: editedSinceCheck,
      reviewed: reviewed,
      answered: lastText.isNotEmpty,
      verified: results.isNotEmpty && results.values.every((passed) => passed),
      askedQuestion:
          ending.endsWith('?') ||
          ending.endsWith('？') ||
          RegExp(
            r'(?:^|[.!?]\s+|\n)\s*(?:would you like|should i|want me to)\b',
            caseSensitive: false,
          ).hasMatch(ending),
      lastAgentText: lastText,
    );
  }
}
