part of 'table_provider.dart';

enum GoalRunStatus { running, paused }

/// A goal the agent is working toward on its own, turn after turn, until
/// its checks clear or the player pauses it.
class GoalRun {
  final String goalId;
  final GoalRunStatus status;

  /// Time spent running before the current stretch.
  final Duration banked;

  /// When the current running stretch began; null while paused.
  final DateTime? since;
  final int turns;
  final String? pausedBecause;

  const GoalRun({
    required this.goalId,
    required this.status,
    this.banked = Duration.zero,
    this.since,
    this.turns = 0,
    this.pausedBecause,
  });

  bool get running => status == GoalRunStatus.running;

  Duration elapsed(DateTime now) =>
      banked + (since == null ? Duration.zero : now.difference(since!));

  GoalRun pause(DateTime now, {String? because}) => GoalRun(
    goalId: goalId,
    status: GoalRunStatus.paused,
    banked: elapsed(now),
    turns: turns,
    pausedBecause: because,
  );

  GoalRun resume(DateTime now) => GoalRun(
    goalId: goalId,
    status: GoalRunStatus.running,
    banked: banked,
    since: now,
  );

  GoalRun withTurn() => GoalRun(
    goalId: goalId,
    status: status,
    banked: banked,
    since: since,
    turns: turns + 1,
    pausedBecause: pausedBecause,
  );
}

/// Chooses and awards goals, and schedules automatic follow-ups through
/// the same queue as user plays.
mixin _TableGoals on _PlayQueue {
  TableProgress get _progress;
  TableMoment _moment(MomentKind kind, String title, String detail);

  // Goals

  TableGoal? _nextGoal(RepoSnapshot repo, {String? after}) {
    final options = GoalEngine.goalOptions(repo, failure: state.failure);
    if (options.isEmpty) return null;
    final next = options.where((g) => g.id != after).firstOrNull;
    return GoalEngine.checkRepo(next ?? options.first, repo);
  }

  /// Shows the next goal that fits the repo right now.
  void swapGoal() {
    if (state.goalRun != null) return;
    final options = GoalEngine.goalOptions(
      state.repoSnapshot,
      failure: state.failure,
    );
    if (options.length < 2) return;
    final at = options.indexWhere((g) => g.id == state.goal?.id);
    final next = options[(at + 1) % options.length];
    state = state.copyWith(
      goal: GoalEngine.checkRepo(next, state.repoSnapshot),
    );
  }

  void _setGoal(TableGoal? goal) {
    state = state.copyWith(
      goal: goal,
      clearGoal: goal == null,
      clearGoalRun: goal == null,
    );
    if (goal != null && goal.cleared && !state.isExecuting) _clearGoal(goal);
  }

  void _clearGoal(TableGoal goal) {
    final progress = _progress.copyWith(
      goalsCleared: _progress.goalsCleared + 1,
    );
    final run = state.goalRun;
    final took = run == null || run.goalId != goal.id
        ? ''
        : ' in ${formatGoalTime(run.elapsed(DateTime.now()))}';
    state = state.copyWith(
      progress: progress,
      clearGoalRun: run?.goalId == goal.id,
      queue: state.queue.where((p) => !p.isGoal).toList(),
      moment: _moment(
        MomentKind.goalCleared,
        'Goal cleared: ${goal.title}',
        'Done$took. Goal ${progress.goalsCleared} of the run.',
      ),
    );
    ref.read(tableProgressProvider.notifier).replace(progress);
    final next = _nextGoal(state.repoSnapshot, after: goal.id);
    state = state.copyWith(goal: next, clearGoal: next == null);
  }

  // ---------------------------------------------------------------------------
  // Goal runs: the agent keeps working toward the goal until it clears.

  AgentConfig? _goalAgent;
  String _goalAgentId = 'demo';
  String get goalAgentId => _goalAgentId;
  String get goalDestination => _goalAgent?.name ?? _goalAgentId;

  QueuedPlay _goalPlay(TableGoal goal, {required bool first}) => QueuedPlay(
    branch: _checkout,
    id: 'goal_${DateTime.now().microsecondsSinceEpoch}',
    text: first ? GoalEngine.goalPrompt(goal) : GoalEngine.goalNudge(goal),
    displayText: first ? 'Goal · ${goal.title}' : 'Keep going · ${goal.title}',
    jokers: state.activeJokers,
    agent: _goalAgent,
    agentId: _goalAgentId,
  );

  /// Hands the goal to the agent and keeps it going after every turn.
  Future<void> startGoal({AgentConfig? resolvedAgent}) async {
    final goal = state.goal;
    if (state.selectedAgentId == 'demo' ||
        state.selectedAgentId == 'local' ||
        goal == null ||
        goal.cleared ||
        state.goalRun != null) {
      return;
    }
    _goalAgent = resolvedAgent;
    _goalAgentId = state.selectedAgentId;
    state = state.copyWith(
      goalRun: GoalRun(
        goalId: goal.id,
        status: GoalRunStatus.running,
        since: DateTime.now(),
        turns: 1,
      ),
    );
    await _dispatch(_goalPlay(goal, first: true), steer: false);
  }

  /// Lets the current turn finish, then stops sending goal turns.
  @override
  void pauseGoal({String? because}) {
    final run = state.goalRun;
    if (run == null || !run.running) return;
    state = state.copyWith(
      goalRun: run.pause(DateTime.now(), because: because),
      queue: state.queue.where((p) => !p.isGoal).toList(),
    );
  }

  Future<void> resumeGoal() async {
    final run = state.goalRun;
    final goal = state.goal;
    if (run == null ||
        run.running ||
        goal == null ||
        state.selectedAgentId != _goalAgentId) {
      return;
    }
    final ready = !state.isExecuting && state.queue.isEmpty;
    final resumed = run.resume(DateTime.now());
    state = state.copyWith(goalRun: ready ? resumed.withTurn() : resumed);
    if (ready) {
      await _dispatch(_goalPlay(goal, first: false), steer: false);
    }
  }

  /// Gives up on the goal. The current turn is left alone.
  void stopGoal() {
    if (state.goalRun == null) return;
    state = state.copyWith(
      clearGoalRun: true,
      queue: state.queue.where((p) => !p.isGoal).toList(),
    );
  }

  void _continueGoal(TurnReport report, {required bool ok}) {
    final run = state.goalRun;
    final goal = state.goal;
    if (run == null || !run.running || goal == null) return;
    if (goal.id != run.goalId || goal.cleared) return;
    if (!ok) return pauseGoal(because: 'The last turn failed');
    if (report.checkFailed) {
      return pauseGoal(because: 'A check failed');
    }
    if (report.askedQuestion) {
      return pauseGoal(because: 'The agent asked you something');
    }
    if (run.turns >= GoalEngine.maxGoalTurns) {
      return pauseGoal(because: 'Paused after ${run.turns} turns');
    }
    if (state.queue.isNotEmpty) return;
    state = state.copyWith(
      goalRun: run.withTurn(),
      queue: [_goalPlay(goal, first: false)],
    );
  }
}
