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
// Only && propagates failure from every step. Keep the original command
// as the retry key, including the directory where the check ran.
final _changeDirectory = RegExp(
  r"""^cd[ \t]+(?:--[ \t]+)?(?:[^\s'";&|]+|'[^']+'|"[^"]+")$""",
);
final _notACheck = RegExp(
  r'[;|\r\n]|\s(?:--help|-h|--version|--listTests|--collect-only|--dry-run)(?:\s|$)',
);
bool looksLikeVerification(String title) {
  final command = toolCommand(title);
  if (_notACheck.hasMatch(command)) return false;
  final steps = command.split('&&').map((step) => step.trim()).toList();
  for (final (i, step) in steps.indexed) {
    if (step.contains('&')) return false;
    if (i < steps.length - 1 && _changeDirectory.hasMatch(step)) continue;
    if (!_verifyCommand.hasMatch(step)) return false;
  }
  return true;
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
    'Review by reading the changed files or running git diff, not from memory. '
    'End with one line starting "Review completed:" that names each file you '
    'reviewed, followed by the findings or "no issues".';

final _reviewReceipt = RegExp(
  r'^[ \t>*_#-]*Review completed:[ \t*_]*(\S.*)$',
  multiLine: true,
  caseSensitive: false,
);
final _fileName = RegExp(r'[\w@+.-]*\w\.[A-Za-z]\w{0,9}\b');
final _readsDiff = RegExp(r'\bgit\b[^;&|]*\s(?:diff|show)\b');

/// File names cited on a review line, without their folders.
Set<String> _citedFiles(String text) => {
  for (final receipt in _reviewReceipt.allMatches(text))
    for (final file in _fileName.allMatches(receipt[1]!)) file[0]!,
};

/// What the agent did in one play, read from the transcript.
class TurnReport {
  final int edits;
  final List<String> failedCommands;
  final List<ToolCallMessage> checks;
  final bool editedSinceCheck;

  /// Files the review names that the agent also opened, or saw in a diff it
  /// ran, since the last edit. A bare claim leaves this empty.
  final Set<String> reviewedFiles;

  /// The agent said it finished a review, with or without evidence.
  final bool claimedReview;
  bool get hasReview => reviewedFiles.isNotEmpty;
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
    this.reviewedFiles = const {},
    this.claimedReview = false,
    this.answered = false,
    this.commands = 0,
    this.failedTitles = const [],
    this.passedCommands = const [],
    this.verified = false,
    this.askedQuestion = false,
    this.lastAgentText = '',
  });

  bool get didWork => edits > 0 || commands > 0;
  bool get checkFailed => failedCommands.any(looksLikeVerification);
  factory TurnReport.fromHistory(
    Iterable<ChatMessage> history, {
    int since = 0,
  }) {
    var edits = 0;
    var commands = 0;
    // A later successful retry retires the original failure, even when
    // the agent changes the display label for the same command.
    final failed = <(ToolKind, String), String>{};
    final commandsByName = <String, bool>{};
    final results = <String, ToolCallMessage>{};
    var editedSinceCheck = false;
    // Reading that happened since the last edit: a review of older code
    // says nothing about the code as it is now.
    final inspected = <String>[];
    final reviewed = <String>{};
    var claimed = false;
    var lastText = '';
    for (final m in history.skip(since)) {
      switch (m) {
        case ToolCallMessage(:final status):
          if (status == ToolCallStatus.running) continue;
          final success = status == ToolCallStatus.completed;
          final kind = activityOf(m);
          final command = toolCommand(m.commandOrTitle);
          final key = (kind, command);
          if (success) {
            failed.remove(key);
          } else {
            failed[key] = m.commandOrTitle;
          }
          if (kind == ToolKind.edit && success) {
            edits++;
            // Edits invalidate earlier passes. A failing check stays open
            // until that specific check passes on the changed code.
            results.removeWhere(
              (_, call) => call.status == ToolCallStatus.completed,
            );
            commandsByName.removeWhere((_, passed) => passed);
            editedSinceCheck = true;
            inspected.clear();
            reviewed.clear();
            claimed = false;
          }
          if (success && kind != ToolKind.edit) {
            final diff = _readsDiff.hasMatch(command);
            inspected.add(
              [m.toolName, command, if (diff) m.output ?? ''].join('\n'),
            );
          }
          if (kind == ToolKind.run) {
            commands++;
            commandsByName[command] = success;
            if (looksLikeVerification(command)) {
              results.remove(command);
              results[command] = m;
              editedSinceCheck = false;
            }
          }
        case AgentMessage(:final text) when text.trim().isNotEmpty:
          lastText = text;
          if (_reviewReceipt.hasMatch(text)) claimed = true;
          reviewed.addAll(
            _citedFiles(text).where(
              (file) => inspected.any(
                RegExp('(?<![\\w.-])${RegExp.escape(file)}(?!\\w)').hasMatch,
              ),
            ),
          );
        default:
          break;
      }
    }
    // A question quoted in a change summary shouldn't block the queue.
    final ending = lastText.trimRight().replaceFirst(RegExp(r'[*_]+$'), '');

    return TurnReport(
      edits: edits,
      commands: commands,
      failedTitles: failed.values.toList(),
      passedCommands: [
        for (final e in commandsByName.entries)
          if (e.value) e.key,
      ],
      failedCommands: [
        for (final e in commandsByName.entries)
          if (!e.value) e.key,
      ],
      checks: results.values.toList(),
      editedSinceCheck: editedSinceCheck,
      reviewedFiles: reviewed,
      claimedReview: claimed,
      answered: lastText.isNotEmpty,
      verified:
          results.isNotEmpty &&
          results.values.every(
            (call) => call.status == ToolCallStatus.completed,
          ),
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
