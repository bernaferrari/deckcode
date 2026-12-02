import 'package:deckcode/terminal/models/chat_message.dart';

import 'card_deck.dart';
import 'repo_radar.dart';
import 'transcript.dart';

/// A shell command that last exited non-zero.
class FailedCommand {
  final String command;
  final int exitCode;
  final String output;

  const FailedCommand({
    required this.command,
    required this.exitCode,
    this.output = '',
  });
}

/// An agent skill found on disk (a folder with a SKILL.md).
class SkillInfo {
  final String name;
  final String description;
  final String path;

  /// Lives in the project rather than the user's home.
  final bool inProject;

  const SkillInfo({
    required this.name,
    required this.description,
    required this.path,
    this.inProject = false,
  });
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

/// What the agent did in one play, read from the transcript.
class TurnReport {
  final int edits;
  final int commands;
  final List<String> failedTitles;
  final List<String> passedCommands;

  /// A test, analyzer, or build ran and passed, with no failing one after.
  final bool verified;
  final bool askedQuestion;
  final String lastAgentText;

  const TurnReport({
    this.edits = 0,
    this.commands = 0,
    this.failedTitles = const [],
    this.passedCommands = const [],
    this.verified = false,
    this.askedQuestion = false,
    this.lastAgentText = '',
  });

  bool get didWork => edits > 0 || commands > 0;

  factory TurnReport.fromHistory(List<ChatMessage> history, {int since = 0}) {
    var edits = 0;
    var commands = 0;
    final failed = <String>[];
    final passed = <String>[];
    bool? lastCheckPassed;
    var lastText = '';
    for (final m in history.skip(since.clamp(0, history.length))) {
      switch (m) {
        case ToolCallMessage(:final toolName, :final status):
          final check = looksLikeVerification(m.commandOrTitle);
          final kind = m.command != null || check
              ? ToolKind.run
              : toolKindOf(toolName);
          if (kind == ToolKind.edit) edits++;
          if (kind == ToolKind.run) commands++;
          if (status == ToolCallStatus.failed) failed.add(toolName);
          if (check) {
            if (status == ToolCallStatus.completed) lastCheckPassed = true;
            if (status == ToolCallStatus.failed) lastCheckPassed = false;
          }
          if (kind == ToolKind.run && status == ToolCallStatus.completed) {
            passed.add(m.commandOrTitle);
          }
        case AgentMessage(:final text) when text.trim().isNotEmpty:
          lastText = text;
        default:
          break;
      }
    }
    final lower = lastText.toLowerCase().trimRight();
    return TurnReport(
      edits: edits,
      commands: commands,
      failedTitles: failed,
      passedCommands: passed,
      verified: lastCheckPassed ?? false,
      askedQuestion:
          lower.endsWith('?') ||
          lower.contains('would you like') ||
          lower.contains('should i ') ||
          lower.contains('want me to'),
      lastAgentText: lastText,
    );
  }
}

/// One thing a goal needs before it is cleared.
enum GoalCheckKind { play, review, verify, commit, resolve, fixCommand, push }

class GoalCheck {
  final GoalCheckKind kind;
  final String label;
  final bool done;

  const GoalCheck(this.kind, this.label, {this.done = false});

  GoalCheck finished() => GoalCheck(kind, label, done: true);
}

/// The blind for this stretch of work: a short, real objective with checks
/// that tick from what actually happens in the repo and the transcript.
class TableGoal {
  final String id;
  final String title;
  final String why;
  final List<GoalCheck> checks;

  /// HEAD when the goal was set, to notice a commit.
  final String? startHead;
  final String? startBranch;

  /// For a failing-command goal, the command that has to pass.
  final String? command;

  const TableGoal({
    required this.id,
    required this.title,
    required this.why,
    required this.checks,
    this.startHead,
    this.startBranch,
    this.command,
  });

  bool get cleared => checks.every((c) => c.done);
  int get doneCount => checks.where((c) => c.done).length;
  bool needs(GoalCheckKind kind) =>
      checks.any((c) => c.kind == kind && !c.done);

  TableGoal mark(GoalCheckKind kind) {
    if (!needs(kind)) return this;
    return TableGoal(
      id: id,
      title: title,
      why: why,
      startHead: startHead,
      startBranch: startBranch,
      command: command,
      checks: [for (final c in checks) c.kind == kind ? c.finished() : c],
    );
  }
}

/// A Joker the table offers because of how the user plays.
class JokerHabit {
  final String jokerId;
  final RegExp pattern;
  final int threshold;
  final String reason;

  JokerHabit(
    this.jokerId,
    String pattern, {
    required this.threshold,
    required this.reason,
  }) : pattern = RegExp(pattern, caseSensitive: false);
}

/// Turns the state of the repo and the last turn into cards and goals.
class Dealer {
  static const handSize = 6;
  static const maxLiveCards = 3;
  static const maxHandSize = 8;

  /// Goal turns in a row before the run pauses for a look.
  static const maxGoalTurns = 8;

  static String _openChecks(TableGoal goal) => [
    for (final c in goal.checks)
      if (!c.done) _checkMeaning(c),
  ].join('; ');

  static String _checkMeaning(GoalCheck c) => switch (c.kind) {
    GoalCheckKind.play => 'make a real change',
    GoalCheckKind.review => 'review the change for bugs and edge cases',
    GoalCheckKind.verify => 'run the tests or checks and make them pass',
    GoalCheckKind.commit => 'commit the work with a clear message',
    GoalCheckKind.resolve => 'resolve every merge conflict',
    GoalCheckKind.fixCommand => 'make the failing command pass',
    GoalCheckKind.push => 'push the branch',
  };

  static const _reviewReceipt =
      'After reviewing the diff, report your findings on a line starting with "Review completed:" followed by the result.';
  static final _reviewResult = RegExp(
    r'^Review completed:[ \t]+\S',
    multiLine: true,
    caseSensitive: false,
  );

  /// The first message of a goal run.
  static String goalPrompt(TableGoal goal) => [
    'Goal: ${goal.title}.',
    goal.why,
    if (goal.command case final cmd?) 'The command that has to pass: `$cmd`.',
    if (goal.needs(GoalCheckKind.review)) _reviewReceipt,
    'It is done when you have: ${_openChecks(goal)}.',
    'Work toward it in small steps you can verify. After each step, say in '
        'one line what is left. If you need a decision from me, ask and stop.',
  ].join('\n');

  /// What each following turn of a goal run says.
  static String goalNudge(TableGoal goal) => [
    'Keep going on the goal: ${goal.title}.',
    if (goal.needs(GoalCheckKind.review)) _reviewReceipt,
    'Still open: ${_openChecks(goal)}.',
    'If you are blocked or need a decision from me, ask and stop.',
  ].join('\n');

  static final habits = [
    JokerHabit(
      'joker_tdd',
      r'\btests?\b|\btdd\b|coverage',
      threshold: 3,
      reason: 'You keep asking for tests',
    ),
    JokerHabit(
      'joker_staff_rigor',
      r'review|edge case|audit|security|critique',
      threshold: 3,
      reason: 'You review a lot',
    ),
    JokerHabit(
      'joker_zero_deps',
      r'dependenc|\bpackage|\blibrar|\bdeps?\b',
      threshold: 2,
      reason: 'Dependencies keep coming up',
    ),
    JokerHabit(
      'joker_verify',
      r'verify|make sure|run the|confirm|prove',
      threshold: 3,
      reason: 'You always want proof it works',
    ),
  ];

  static const startingJokers = {'joker_min_diff'};

  /// Live cards about the repository, most urgent first.
  static List<PromptCard> repoCards(
    RepoSnapshot repo, {
    FailedCommand? failure,
  }) {
    final out = <PromptCard>[];
    if (failure != null) {
      out.add(
        PromptCard(
          id: 'repo_fail',
          suit: CardSuit.spades,
          rank: CardRank.ace,
          title: 'Make it pass',
          subtitle: '${_clip(failure.command, 22)} exits ${failure.exitCode}',
          prompt:
              'The command `${failure.command}` exits with ${failure.exitCode}. '
              'Find the root cause, fix it, and run `${failure.command}` again '
              'to confirm it passes.\n\nIts output ended with:\n```\n'
              '${_tail(failure.output, 3000)}\n```',
          emoji: '🔥',
          iconId: 'bug',
          chips: 60,
          source: CardSource.repo,
        ),
      );
    }
    if (!repo.isGitRepo) return out;

    if (repo.conflicted.isNotEmpty) {
      final n = repo.conflicted.length;
      out.add(
        PromptCard(
          id: 'repo_conflicts',
          suit: CardSuit.spades,
          rank: CardRank.ace,
          title: 'Untangle the merge',
          subtitle: n == 1 ? _base(repo.conflicted.first) : '$n files conflict',
          prompt:
              'These files have merge conflicts: ${repo.conflicted.join(', ')}. '
              'Resolve each one so both sides keep their intent, remove every '
              'conflict marker, and run the tests.',
          emoji: '⚔️',
          iconId: 'git_merge',
          chips: 60,
          source: CardSource.repo,
        ),
      );
    }

    if (repo.todos.isNotEmpty) {
      final first = repo.todos.first;
      final list = repo.todos
          .map((t) => '- ${t.file}:${t.line}  ${t.text}')
          .join('\n');
      out.add(
        PromptCard(
          id: 'repo_todo',
          suit: CardSuit.spades,
          rank: CardRank.queen,
          title: repo.todos.length == 1
              ? 'Finish the TODO'
              : 'Finish ${repo.todos.length} TODOs',
          subtitle: '${_base(first.file)}:${first.line}',
          prompt:
              'I left these TODOs in my uncommitted changes:\n$list\n\n'
              'Do them properly, starting with the first. Remove each TODO '
              'once it is done.',
          emoji: '📌',
          iconId: 'push_pin',
          chips: 45,
          source: CardSource.repo,
        ),
      );
    }

    if (repo.hasChanges) {
      final testsTouched = repo.changedFiles.any(_isTest);
      final sources = repo.changedFiles.where(_isSource).toList();
      if (!testsTouched && sources.isNotEmpty) {
        out.add(
          PromptCard(
            id: 'repo_cover',
            suit: CardSuit.diamonds,
            rank: CardRank.queen,
            title: 'Cover the change',
            subtitle: sources.length == 1
                ? '${_base(sources.first)} has no test'
                : '${sources.length} files, no tests',
            prompt:
                'These files changed but no tests did: '
                '${sources.take(12).join(', ')}. Add focused tests for the new '
                'behavior and run them.',
            emoji: '🧪',
            iconId: 'flask',
            role: CardRole.verify,
            chips: 45,
            source: CardSource.repo,
          ),
        );
      }
      out.add(
        PromptCard(
          id: 'repo_review',
          suit: CardSuit.diamonds,
          rank: CardRank.king,
          title: 'Review my change',
          subtitle: repo.shortSummary.replaceFirst(' · ', '\n'),
          prompt:
              'Review my uncommitted changes (`git diff HEAD`) like a strict '
              'reviewer: correctness, edge cases, naming, anything missing. '
              'List issues by severity, then fix the clear ones.',
          emoji: '🔍',
          iconId: 'magnifying_glass',
          role: CardRole.verify,
          chips: 45,
          source: CardSource.repo,
        ),
      );
    }

    if (repo.bigFiles.isNotEmpty) {
      final big = repo.bigFiles.first;
      out.add(
        PromptCard(
          id: 'repo_split',
          suit: CardSuit.hearts,
          rank: CardRank.jack,
          title: 'Split a big file',
          // The file on one line, its size on the next: a long name never
          // breaks mid-word.
          subtitle:
              '${_clip(_base(big.path).replaceFirst(RegExp(r'\.\w+$'), ''), 16)}'
              '\n${big.lines} lines',
          prompt:
              '`${big.path}` is ${big.lines} lines. Split it into cohesive '
              'pieces without changing behavior, and keep the public API the '
              'same.',
          emoji: '✂️',
          iconId: 'scissors',
          chips: 40,
          source: CardSource.repo,
        ),
      );
    }

    if (!repo.hasChanges && (repo.ahead ?? 0) > 0) {
      final n = repo.ahead!;
      out.add(
        PromptCard(
          id: 'repo_ship',
          suit: CardSuit.hearts,
          rank: CardRank.king,
          title: 'Open a pull request',
          subtitle: n == 1 ? '1 commit not pushed' : '$n commits not pushed',
          prompt:
              'Push this branch and open a pull request. Write a clear title '
              'and a description of what the $n new commit${n == 1 ? '' : 's'} '
              'change and how to test them.',
          emoji: '🚀',
          iconId: 'git_pull_request',
          chips: 40,
          source: CardSource.repo,
        ),
      );
    }
    return out;
  }

  /// Follow-ups to what the agent just did.
  static List<PromptCard> lootCards(
    TurnReport report,
    RepoSnapshot repo, {
    required String lastPrompt,
    required int turn,
  }) {
    final out = <PromptCard>[];
    PromptCard loot(
      String kind, {
      required CardSuit suit,
      required String title,
      required String subtitle,
      required String prompt,
      CardRole role = CardRole.action,
      String iconId = 'lightning',
    }) => PromptCard(
      id: 'loot_${kind}_$turn',
      suit: suit,
      rank: CardRank.king,
      title: title,
      subtitle: subtitle,
      prompt: prompt,
      emoji: '✨',
      iconId: iconId,
      role: role,
      type: CardType.suggested,
      chips: 45,
      isFoil: true,
      source: CardSource.loot,
    );

    if (report.failedTitles.isNotEmpty) {
      final what = report.failedTitles.last;
      out.add(
        loot(
          'fix',
          suit: CardSuit.spades,
          title: 'Fix what broke',
          subtitle: '${_clip(what, 24)} failed',
          prompt:
              'In your last turn, `$what` failed. Find out why, fix it, and '
              'run it again to confirm.',
          iconId: 'bug',
        ),
      );
    }
    if (report.askedQuestion) {
      out.add(
        loot(
          'yes',
          suit: CardSuit.special,
          title: 'Yes, go ahead',
          subtitle: 'It asked you something',
          prompt: 'Yes, go ahead with what you proposed.',
          iconId: 'check_circle',
        ),
      );
    }
    if (report.edits > 0 && !report.verified) {
      out.add(
        loot(
          'prove',
          suit: CardSuit.diamonds,
          title: 'Prove it works',
          subtitle: report.edits == 1
              ? 'Edited a file, checked nothing'
              : 'Edited ${report.edits} files, checked nothing',
          prompt:
              'You changed code but did not check it. Run the tests and the '
              'analyzer for what you touched, and fix anything that fails.',
          role: CardRole.verify,
          iconId: 'flask',
        ),
      );
    }
    if (report.edits > 0) {
      out.add(
        loot(
          'review',
          suit: CardSuit.diamonds,
          title: 'Second look',
          subtitle: repo.hasChanges
              ? repo.shortSummary.replaceFirst(' · ', '\n')
              : 'Fresh eyes on it',
          prompt:
              'Review the change you just made as if someone else wrote it. '
              'Look for bugs, missed cases, and anything you would push back '
              'on, then fix what you find.',
          role: CardRole.verify,
          iconId: 'magnifying_glass',
        ),
      );
    }
    if (report.verified && repo.hasChanges) {
      out.add(
        loot(
          'commit',
          suit: CardSuit.hearts,
          title: 'Commit it',
          subtitle: 'Checks passed · ${repo.diffStat}',
          prompt:
              'Commit the current changes with a short conventional commit '
              'message that says why, not just what.',
          iconId: 'git_commit',
        ),
      );
    }
    if (!report.didWork && report.lastAgentText.isNotEmpty) {
      out.add(
        loot(
          'doit',
          suit: CardSuit.spades,
          title: 'Now build it',
          subtitle: 'Turn the answer into code',
          prompt: 'Good. Now implement what you described, end to end.',
          iconId: 'hammer',
        ),
      );
      out.add(
        PromptCard.repeat(
          lastPrompt: lastPrompt,
          variation: RepeatVariation.deeper,
        ).copyWith(id: 'loot_deeper_$turn'),
      );
    }
    if (out.isEmpty) {
      out.add(
        PromptCard.repeat(
          lastPrompt: lastPrompt,
          variation: RepeatVariation.critique,
        ).copyWith(id: 'loot_critique_$turn'),
      );
    }
    return out.take(maxLiveCards).toList();
  }

  /// Goals worth chasing right now, most pressing first.
  static List<TableGoal> goalOptions(
    RepoSnapshot repo, {
    FailedCommand? failure,
  }) {
    final head = repo.head;
    final out = <TableGoal>[];
    if (repo.conflicted.isNotEmpty) {
      out.add(
        TableGoal(
          id: 'goal_merge',
          title: 'Untangle the merge',
          why: '${repo.conflicted.length} files in conflict',
          startHead: head,
          startBranch: repo.branch,
          checks: const [
            GoalCheck(GoalCheckKind.resolve, 'Conflicts gone'),
            GoalCheck(GoalCheckKind.verify, 'Checks pass'),
            GoalCheck(GoalCheckKind.commit, 'Committed'),
          ],
        ),
      );
    }
    if (failure != null) {
      out.add(
        TableGoal(
          id: 'goal_fix_${failure.command.hashCode}',
          title: 'Make ${_clip(failure.command, 28)} pass',
          why: 'It exits ${failure.exitCode}',
          startHead: head,
          startBranch: repo.branch,
          command: failure.command,
          checks: const [
            GoalCheck(GoalCheckKind.fixCommand, 'It passes'),
            GoalCheck(GoalCheckKind.commit, 'Committed'),
          ],
        ),
      );
    }
    if (repo.hasChanges) {
      out.add(
        TableGoal(
          id: 'goal_land',
          title: 'Review, check and commit',
          why: repo.shortSummary,
          startHead: head,
          startBranch: repo.branch,
          checks: const [
            GoalCheck(GoalCheckKind.review, 'Reviewed'),
            GoalCheck(GoalCheckKind.verify, 'Checks pass'),
            GoalCheck(GoalCheckKind.commit, 'Committed'),
          ],
        ),
      );
    }
    if ((repo.ahead ?? 0) > 0) {
      out.add(
        TableGoal(
          id: 'goal_ship',
          title: 'Ship the branch',
          why: '${repo.ahead} commits not pushed',
          startHead: head,
          startBranch: repo.branch,
          checks: const [
            GoalCheck(GoalCheckKind.review, 'Reviewed'),
            GoalCheck(GoalCheckKind.push, 'Pushed'),
          ],
        ),
      );
    }
    out.add(
      TableGoal(
        id: 'goal_small',
        title: 'Ship one small thing',
        why: 'A clean tree is a good place to start',
        startHead: head,
        startBranch: repo.branch,
        checks: const [
          GoalCheck(GoalCheckKind.play, 'Play a hand'),
          GoalCheck(GoalCheckKind.verify, 'Checks pass'),
          GoalCheck(GoalCheckKind.commit, 'Committed'),
        ],
      ),
    );
    return out;
  }

  /// Ticks a goal's checks from the repository as it is now.
  static TableGoal checkRepo(TableGoal goal, RepoSnapshot repo) {
    var g = goal;
    if (!repo.isGitRepo || repo.branch != goal.startBranch) return g;
    if (repo.head != null && repo.head != goal.startHead && repo.headIsCommit) {
      g = g.mark(GoalCheckKind.commit);
    }
    if (repo.conflicted.isEmpty) g = g.mark(GoalCheckKind.resolve);
    if (repo.ahead == 0) g = g.mark(GoalCheckKind.push);
    return g;
  }

  /// Ticks a goal's checks from a finished play.
  static TableGoal checkTurn(
    TableGoal goal,
    TurnReport report, {
    required List<PromptCard> played,
    required bool ok,
    bool goalTurn = false,
  }) {
    if (!ok) return goal;
    var g = goal.mark(GoalCheckKind.play);
    final reviewed = played.any(
      (c) =>
          c.role == CardRole.verify && c.title.toLowerCase().contains('review'),
    );
    if ((goalTurn && _reviewResult.hasMatch(report.lastAgentText)) ||
        reviewed ||
        played.any((c) => c.title == 'Second look')) {
      g = g.mark(GoalCheckKind.review);
    }
    if (report.verified) g = g.mark(GoalCheckKind.verify);
    if (goal.command case final cmd?) {
      if (report.passedCommands.any((t) => toolCommand(t) == cmd)) {
        g = g.mark(GoalCheckKind.fixCommand);
      }
    }
    return g;
  }

  /// Ticks a goal's checks from a command the user ran in the terminal.
  static TableGoal checkShell(TableGoal goal, String command, int exitCode) {
    if (exitCode != 0) return goal;
    var g = goal;
    if (looksLikeVerification(command)) g = g.mark(GoalCheckKind.verify);
    if (goal.command == command) g = g.mark(GoalCheckKind.fixCommand);
    if (RegExp(r'^git\s+push\b').hasMatch(command)) {
      g = g.mark(GoalCheckKind.push);
    }
    return g;
  }

  /// The habits a play shows, as Joker ids.
  static Set<String> habitsIn(String text) => {
    for (final h in habits)
      if (h.pattern.hasMatch(text)) h.jokerId,
  };

  /// A Joker worth offering, if a habit crossed its threshold. Declining
  /// pushes the next offer for that Joker out by another threshold.
  static JokerHabit? jokerToOffer({
    required Map<String, int> habitCounts,
    required Set<String> owned,
    required Map<String, int> declinedAt,
  }) {
    for (final h in habits) {
      if (owned.contains(h.jokerId)) continue;
      final count = habitCounts[h.jokerId] ?? 0;
      final bar = (declinedAt[h.jokerId] ?? 0) + h.threshold;
      if (count >= bar) return h;
    }
    return null;
  }

  /// A skill as a foil card.
  static PromptCard skillCard(SkillInfo skill) => PromptCard(
    id: 'skill_${skill.name}',
    suit: CardSuit.special,
    rank: CardRank.ace,
    title: _titleCase(skill.name),
    subtitle: _clip(skill.description, 70),
    prompt:
        'Use the "${skill.name}" skill for this: read ${skill.path} first and '
        'follow it.',
    emoji: '🪄',
    iconId: 'sparkle',
    role: CardRole.action,
    chips: 55,
    isFoil: true,
    source: CardSource.skill,
  );

  static bool _isTest(String path) {
    final p = path.toLowerCase();
    return p.contains('/test/') ||
        p.startsWith('test/') ||
        p.contains('__tests__') ||
        p.contains('_test.') ||
        p.contains('.test.') ||
        p.contains('.spec.') ||
        p.contains('/tests/');
  }

  static bool _isSource(String path) =>
      RegExp(
        r'\.(dart|ts|tsx|js|jsx|py|go|rs|kt|swift|java|rb|c|cc|cpp|h|cs)$',
      ).hasMatch(path) &&
      !_isTest(path) &&
      !path.endsWith('.g.dart');

  static String _base(String path) => path.split('/').last;

  static String _clip(String s, int max) {
    final one = s.replaceAll('\n', ' ').trim();
    return one.length <= max ? one : '${one.substring(0, max - 1)}…';
  }

  static String _tail(String s, int max) =>
      s.length <= max ? s.trimRight() : '…${s.substring(s.length - max)}';

  static String _titleCase(String slug) => slug
      .split(RegExp(r'[-_\s]+'))
      .where((w) => w.isNotEmpty)
      .map((w) => w[0].toUpperCase() + w.substring(1))
      .join(' ');
}

/// "4m 12s", "2h 05m", "3d 15h": how long a goal has been running.
String formatGoalTime(Duration d) {
  if (d.inDays > 0) return '${d.inDays}d ${d.inHours % 24}h';
  if (d.inHours > 0) {
    return '${d.inHours}h ${(d.inMinutes % 60).toString().padLeft(2, '0')}m';
  }
  if (d.inMinutes > 0) return '${d.inMinutes}m ${d.inSeconds % 60}s';
  return '${d.inSeconds}s';
}
