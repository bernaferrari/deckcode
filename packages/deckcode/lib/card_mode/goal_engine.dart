import 'check_command.dart' show checkKey;
import 'repo_radar.dart';
import 'turn_report.dart';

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

/// One thing a goal needs before it is cleared.
enum GoalCheckKind { play, review, verify, commit, resolve, fixCommand, push }

class GoalCheck {
  final GoalCheckKind kind;
  final String label;
  final bool done;

  const GoalCheck(this.kind, this.label, {this.done = false});
}

/// A short, real objective with checks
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
  final Set<String> failedChecks;

  /// Files in the change when the goal was set.
  final List<String> files;

  const TableGoal({
    required this.id,
    required this.title,
    required this.why,
    required this.checks,
    this.startHead,
    this.startBranch,
    this.command,
    this.failedChecks = const {},
    this.files = const [],
  });

  bool get cleared => checks.every((c) => c.done);
  int get doneCount => checks.where((c) => c.done).length;
  bool needs(GoalCheckKind kind) =>
      checks.any((c) => c.kind == kind && !c.done);

  TableGoal recordCheck(String command, bool passed) {
    if (!checks.any((c) => c.kind == GoalCheckKind.verify)) return this;
    final pending = {...failedChecks};
    if (passed) {
      pending.remove(command);
    } else {
      pending.add(command);
    }
    return _withChecks(
      GoalCheckKind.verify,
      passed && pending.isEmpty,
      pending,
    );
  }

  TableGoal mark(GoalCheckKind kind, [bool done = true]) {
    if (!checks.any((c) => c.kind == kind && c.done != done)) return this;
    return _withChecks(kind, done, failedChecks);
  }

  TableGoal _withChecks(GoalCheckKind kind, bool done, Set<String> failed) {
    return TableGoal(
      failedChecks: failed,
      files: files,
      id: id,
      title: title,
      why: why,
      startHead: startHead,
      startBranch: startBranch,
      command: command,
      checks: [
        for (final c in checks)
          c.kind == kind ? GoalCheck(kind, c.label, done: done) : c,
      ],
    );
  }
}

abstract final class GoalEngine {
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

  /// The first message of a goal run.
  static String goalPrompt(TableGoal goal) => [
    'Goal: ${goal.title}.',
    goal.why,
    if (goal.command case final cmd?) 'The command that has to pass: `$cmd`.',
    if (goal.needs(GoalCheckKind.review)) reviewInstruction,
    if (goal.failedChecks.isNotEmpty)
      'Recheck the failures: ${goal.failedChecks.join(", ")}.',
    'It is done when you have: ${_openChecks(goal)}.',
    'Work toward it in small steps you can verify. After each step, say in '
        'one line what is left. If you need a decision from me, ask and stop.',
  ].join('\n');

  /// What each following turn of a goal run says.
  static String goalNudge(TableGoal goal) => [
    'Keep going on the goal: ${goal.title}.',
    if (goal.needs(GoalCheckKind.review)) reviewInstruction,
    if (goal.failedChecks.isNotEmpty)
      'Recheck the failures: ${goal.failedChecks.join(", ")}.',
    'Still open: ${_openChecks(goal)}.',
    'If you are blocked or need a decision from me, ask and stop.',
  ].join('\n');

  /// Goals worth chasing right now, most pressing first.
  static List<TableGoal> goalOptions(
    RepoSnapshot repo, {
    FailedCommand? failure,
  }) {
    if (!repo.isGitRepo) return const [];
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
          title:
              'Make ${failure.command.length > 28 ? "${failure.command.substring(0, 27)}…" : failure.command} pass',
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
          files: repo.changedFiles,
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
          files: repo.unpushedFiles,
          startHead: head,
          startBranch: repo.branch,
          checks: const [
            GoalCheck(GoalCheckKind.review, 'Reviewed'),
            GoalCheck(GoalCheckKind.push, 'Pushed'),
          ],
        ),
      );
    }
    if (!repo.hasChanges && repo.conflicted.isEmpty) {
      out.add(
        TableGoal(
          id: 'goal_small',
          title: 'Ship one small thing',
          why: 'A clean tree is a good place to start',
          startHead: head,
          startBranch: repo.branch,
          checks: const [
            GoalCheck(GoalCheckKind.play, 'Made a change'),
            GoalCheck(GoalCheckKind.verify, 'Checks pass'),
            GoalCheck(GoalCheckKind.commit, 'Committed'),
          ],
        ),
      );
    }
    return out;
  }

  static TableGoal invalidateChanges(TableGoal goal) => goal
      .mark(GoalCheckKind.review, false)
      .mark(GoalCheckKind.verify, false)
      .mark(GoalCheckKind.fixCommand, false);

  /// Ticks a goal's checks from the repository as it is now.
  static TableGoal checkRepo(TableGoal goal, RepoSnapshot repo) {
    var g = goal;
    if (!repo.isGitRepo || repo.branch != goal.startBranch) return g;
    g = g.mark(
      GoalCheckKind.commit,
      repo.head != null &&
          repo.head != goal.startHead &&
          repo.headIsCommit &&
          !repo.hasChanges,
    );
    g = g.mark(GoalCheckKind.resolve, repo.conflicted.isEmpty);
    return g.mark(
      GoalCheckKind.push,
      repo.ahead == 0 && repo.head != null && repo.head == goal.startHead,
    );
  }

  static TableGoal checkTurn(
    TableGoal goal,
    TurnReport report, {
    required bool ok,
    List<String> changedFiles = const [],
  }) {
    var g = goal;
    if (report.edits > 0) {
      g = invalidateChanges(g);
    }
    for (final command in report.failedCommands.where(looksLikeVerification)) {
      g = g.recordCheck(command, false);
    }
    if (ok) {
      for (final command in report.passedCommands.where(
        looksLikeVerification,
      )) {
        g = g.recordCheck(command, true);
      }
      if (report.verified && g.failedChecks.isEmpty) {
        g = g.mark(GoalCheckKind.verify);
      }
    } else if (report.checks.isNotEmpty) {
      g = g.mark(GoalCheckKind.verify, false);
    }
    if (goal.command case final failing?) {
      final cmd = checkKey(failing);
      if (report.failedCommands.contains(cmd)) {
        g = g.mark(GoalCheckKind.fixCommand, false);
      }
      if (ok && report.passedCommands.contains(cmd)) {
        g = g.mark(GoalCheckKind.fixCommand);
      }
    }
    if (!ok) return g;
    if (report.edits > 0) g = g.mark(GoalCheckKind.play);
    // Reading some other file is not a review of this change.
    if (report.reviewedAny([...goal.files, ...changedFiles])) {
      g = g.mark(GoalCheckKind.review);
    }
    return g;
  }

  static TableGoal checkShell(TableGoal goal, String command, int exitCode) {
    var g = goal;
    if (looksLikeVerification(command)) {
      g = g.recordCheck(checkKey(command), exitCode == 0);
    }
    if (goal.command == command) {
      g = g.mark(GoalCheckKind.fixCommand, exitCode == 0);
    }
    return g;
  }
}
