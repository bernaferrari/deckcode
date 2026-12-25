part of 'table_provider.dart';

/// Owns the live connection, pending plays and turn cancellation for one
/// session. The table updates suggestions and goals at turn boundaries.
mixin _PlayQueue on Notifier<CardTableState> {
  SessionWorkspace get workspace;
  bool get _open;
  String? get _workingDirectory;
  Future<void> refreshRepoRadar();
  void pauseGoal({String? because});
  void dismissPractice();
  void _noticeHabits(QueuedPlay play);
  void _afterTurn(
    QueuedPlay play, {
    required int since,
    required bool ok,
    required int turn,
  });

  Future<bool>? _connecting;
  String? _connectingTo;

  /// Bumped by every run and every interrupt, so a run that was stopped or
  /// steered away from can tell it no longer owns the table.
  int _turn = 0;

  /// Connects the selected agent ahead of the first play, so its models and
  /// settings can be picked before anything is sent.
  Future<void> warmUp(AgentConfig? agent) async {
    if (state.isExecuting || state.selectedAgentId == 'local') return;
    try {
      await _ensureAgentConnected(agent);
    } catch (_) {
      // Connecting again on the first play reports the error properly.
    }
  }

  Future<bool> _ensureAgentConnected(
    AgentConfig? customAgent, {
    String? agentId,
  }) {
    if (!_open) return Future.value(false);
    final target = agentId ?? state.selectedAgentId;
    final session = ref
        .read(terminalProvider)
        .sessions
        .firstWhere((s) => s.id == workspace.id);
    if (session.isConnected && session.acpAgentKey == target) {
      return Future.value(true);
    }
    if (_connectingTo == target && _connecting != null) return _connecting!;
    _connectingTo = target;
    final attempt = _connectTo(target, customAgent);
    _connecting = attempt;
    return attempt.whenComplete(() {
      if (identical(_connecting, attempt)) {
        _connecting = null;
        _connectingTo = null;
      }
    });
  }

  Future<bool> _connectTo(String id, AgentConfig? customAgent) async {
    final terminal = ref.read(terminalProvider.notifier);
    if (id == 'local' || id == 'demo') {
      await terminal.connect(
        id,
        sessionId: workspace.id,
        displayName: id == 'demo' ? 'Demo agent' : null,
      );
    } else if (customAgent != null && customAgent.id == id) {
      await terminal.connectAgent(customAgent, sessionId: workspace.id);
    } else {
      return false;
    }
    if (!_open) return false;
    final session = ref
        .read(terminalProvider)
        .sessions
        .firstWhere((s) => s.id == workspace.id);
    return session.isConnected && session.acpAgentKey == id;
  }

  TurnReport _reportSince(int since) {
    final history = ref
        .read(terminalProvider)
        .sessions
        .firstWhere((s) => s.id == workspace.id)
        .history;
    return TurnReport.fromHistory(history, since: since);
  }

  int get _historyLength {
    final terminal = ref.read(terminalProvider);
    return terminal.sessions
            .where((s) => s.id == workspace.id)
            .firstOrNull
            ?.history
            .length ??
        0;
  }

  Future<void> _dispatch(QueuedPlay play, {required bool steer}) async {
    if (!_open) return;
    ref.read(terminalProvider.notifier).nameFirstPlay(workspace.id, play.label);
    // A paused queue only holds existing work. Replies must be able to
    // reach the agent without resuming a hand that needs a decision.
    if (!state.isExecuting) return _run(play);
    if (steer) return _steer(play);
    state = state.copyWith(queue: [...state.queue, play]);
  }

  /// Sends a queued play now, interrupting the current turn if there is one.
  Future<void> sendQueuedNow(String id) async {
    final play = state.queue.where((p) => p.id == id).firstOrNull;
    if (play == null ||
        play.agentId != state.selectedAgentId ||
        _wrongBranch(play)) {
      return;
    }
    state = state.copyWith(
      queue: state.queue.where((p) => p.id != id).toList(),
    );
    if (state.isExecuting) return _steer(play);
    return _run(play);
  }

  void removeQueued(String id) {
    if (state.queue.any((p) => p.id == id && p.isGoal)) {
      pauseGoal(because: 'Removed from the queue');
      return;
    }
    state = state.copyWith(
      queue: state.queue.where((p) => p.id != id).toList(),
    );
  }

  void resumeQueue() {
    state = state.copyWith(queuePaused: false);
    _playNextQueued();
  }

  /// Stops the agent. Anything queued waits until [resumeQueue].
  Future<void> cancelExecution() async {
    pauseGoal(because: 'You stopped it');
    _holdRest();
    state = state.copyWith(queuePaused: state.queue.isNotEmpty);
    await _interrupt();
  }

  /// Puts the unfinished steps of the current workflow at the front of the
  /// paused queue. [afterCurrent] drops the step a new message replaces.
  void _holdRest({bool afterCurrent = false}) {
    final running = state.running;
    if (running == null) return;
    final rest = afterCurrent
        ? _rest(running, WorkflowPlan.of(running.cards), 1)
        : running;
    state = state.copyWith(clearRunning: true);
    if (rest != null) _keepUnsent(rest);
  }

  /// [play] from step [from] on, or null when nothing is left.
  QueuedPlay? _rest(QueuedPlay play, WorkflowPlan plan, int from) {
    final steps = plan.steps;
    if (from >= steps.length) return null;
    if (from == 0) return play;
    return QueuedPlay(
      id: play.id,
      branch: play.branch,
      cards: [...plan.contextCards, ...steps.skip(from)],
      finished: [...play.finished, ...steps.take(from)],
      jokers: play.jokers,
      note: play.note,
      agent: play.agent,
      agentId: play.agentId,
      savedAgentName: play.savedAgentName,
    );
  }

  Future<void> _steer(QueuedPlay play) async {
    _holdRest(afterCurrent: true);
    if (await _interrupt()) await _run(play, steered: true);
  }

  Future<bool> _interrupt() async {
    final turn = ++_turn;
    _connecting = null;
    _connectingTo = null;
    await ref
        .read(terminalProvider.notifier)
        .cancelActive(sessionId: workspace.id);
    if (!_open || turn != _turn) return false;
    state = state.copyWith(
      isExecuting: false,
      playedSteps: [
        for (final step in state.playedSteps)
          step.status == CardExecutionStatus.running ||
                  step.status == CardExecutionStatus.pending
              ? step.copyWith(
                  status: CardExecutionStatus.failed,
                  resultBadge: 'STOPPED',
                )
              : step,
      ],
    );
    return true;
  }

  String? get _checkout {
    if (state.selectedAgentId == 'demo') return null;
    final repo = state.repoSnapshot;
    return repo.branch == 'HEAD' ? 'HEAD@${repo.head}' : repo.branch;
  }

  bool _wrongBranch(QueuedPlay play) =>
      play.branch != null && play.branch != _checkout;

  Future<bool> _stillOnBranch(QueuedPlay play) async {
    if (play.branch == null) return true;
    final dir = _workingDirectory;
    if (dir == null) return !_wrongBranch(play);
    return await RepoRadar.checkout(dir) == play.branch;
  }

  AgentConfig? _agentFor(QueuedPlay play) {
    if ((play.savedAgentName == null && play.agent == null) ||
        play.agentId == 'demo') {
      return play.agent;
    }
    return ref
        .read(settingsProvider)
        .enabledAgents
        .where((a) => a.id == play.agentId)
        .firstOrNull;
  }

  void _playNextQueued() {
    if (state.isExecuting || state.queuePaused || state.queue.isEmpty) return;
    final next = state.queue.first;
    if (next.agentId != state.selectedAgentId || _wrongBranch(next)) {
      state = state.copyWith(queuePaused: true);
      return;
    }
    state = state.copyWith(queue: state.queue.sublist(1));
    _run(next);
  }

  static const _steerPreamble =
      'I interrupted your previous turn on purpose. Keep anything it already '
      'did that still helps, and now do this instead:\n\n';

  Future<void> _run(QueuedPlay play, {bool steered = false}) async {
    if (play.agentId != 'demo' &&
        (play.agent != null || play.savedAgentName != null) &&
        _agentFor(play) == null) {
      _keepUnsent(play);
      pauseGoal(because: 'Enable the agent in Settings');
      return;
    }
    final turn = ++_turn;
    bool current() => _open && turn == _turn;
    if (play.id.startsWith('checkout_')) {
      dismissPractice();
    } else if (play.agentId != 'demo') {
      _noticeHabits(play);
    }
    final since = _historyLength;
    var ok = false;
    try {
      ok = play.text != null
          ? await _runPrompt(play, steered: steered, current: current)
          : await _runHand(play, steered: steered, current: current);
      if (current() &&
          ok &&
          play.agentId != 'demo' &&
          _workingDirectory != null &&
          state.repoSnapshot.isGitRepo) {
        await refreshRepoRadar();
      }
    } finally {
      if (current()) {
        state = state.copyWith(isExecuting: false, clearRunning: true);
        _afterTurn(play, since: since, ok: ok, turn: turn);
        if (!ok && state.queue.isNotEmpty) {
          state = state.copyWith(queuePaused: true);
        } else {
          _playNextQueued();
        }
      }
    }
  }

  Future<bool> _runHand(
    QueuedPlay play, {
    required bool steered,
    required bool Function() current,
  }) async {
    final activeJokers = play.jokers;
    final plan = WorkflowPlan.of(play.cards, finished: play.finished);
    final stepsToRun = plan.steps;

    state = state.copyWith(
      isExecuting: true,
      playedSteps: [
        for (final c in stepsToRun)
          PlayedCardStep(card: c, status: CardExecutionStatus.pending),
      ],
    );

    final connected = await _ensureAgentConnected(
      _agentFor(play),
      agentId: play.agentId,
    );
    if (!current()) return false;
    if (!connected) {
      _keepUnsent(play);
      for (var i = 0; i < stepsToRun.length; i++) {
        _updateStep(
          i,
          (s) => s.copyWith(
            status: CardExecutionStatus.failed,
            resultBadge: 'NO AGENT',
          ),
        );
      }
      return false;
    }
    final terminal = ref.read(terminalProvider.notifier);
    final shell = play.agentId == 'local';
    for (int i = 0; i < stepsToRun.length; i++) {
      if (!current()) return false;

      if (play.branch != null && !await _stillOnBranch(play)) {
        if (!current()) return false;
        _keepUnsent(_rest(play, plan, i)!);
        await refreshRepoRadar();
        return false;
      }
      if (!current()) return false;
      final stepCard = stepsToRun[i];
      // One request can simply be sent again. A workflow keeps its place.
      final rest = _rest(play, plan, i);
      final multi = stepsToRun.length + play.finished.length > 1;
      if (multi && !play.id.startsWith('checkout_')) {
        state = state.copyWith(running: rest);
      }
      final stopwatch = Stopwatch()..start();
      _updateStep(
        i,
        (s) => s.copyWith(
          status: CardExecutionStatus.running,
          resultBadge: 'RUNNING',
        ),
      );

      final compiledPrompt = plan.request(
        stepCard,
        activeJokers,
        note: play.note,
        shell: shell,
      );

      final displayParts = <String>[
        if (steered && i == 0) 'Steer',
        stepCard.title,
        if (plan.contextCards.isNotEmpty && stepCard.role != CardRole.context)
          'with ${plan.contextCards.map((c) => c.title).join(', ')}',
      ];
      final display = play.note == null
          ? displayParts.join('  ·  ')
          : '${displayParts.join('  ·  ')}\n${play.note}';

      final stepStart = _historyLength;
      final ok = await terminal.submitCommand(
        steered && i == 0 && !shell
            ? '$_steerPreamble$compiledPrompt'
            : compiledPrompt,
        sessionId: workspace.id,
        activeRules: activeJokers.length,
        displayText: display,
        hand: PlayedHand(
          name: stepCard.title,
          card: stepCard.title,
          demo: play.agentId == 'demo',
          check: runsChecks(stepCard),
        ),
      );
      stopwatch.stop();
      if (!current()) return false;
      final report = _reportSince(stepStart);
      // A test step that shows no passing test has not done its job.
      final unchecked = !shell && runsChecks(stepCard) && !report.verified;
      final passed = ok && !report.checkFailed && !unchecked;
      final secs = (stopwatch.elapsedMilliseconds / 1000).toStringAsFixed(1);
      _updateStep(
        i,
        (s) => s.copyWith(
          status: passed
              ? CardExecutionStatus.completed
              : CardExecutionStatus.failed,
          elapsed: stopwatch.elapsed,
          resultBadge: passed
              ? '${secs}s'
              : ok && !report.checkFailed
              ? 'NO CHECK'
              : 'FAIL',
        ),
      );
      if (!ok) {
        _holdRest();
        return false;
      }
      if (i + 1 < stepsToRun.length && !shell) {
        if (report.askedQuestion || !passed) {
          _keepUnsent(_rest(play, plan, i + 1)!);
          state = state.copyWith(
            clearRunning: true,
            playedSteps: state.playedSteps.take(i + 1).toList(),
          );
          return true;
        }
      }
    }

    return true;
  }

  Future<bool> _runPrompt(
    QueuedPlay play, {
    required bool steered,
    required bool Function() current,
  }) async {
    final trimmed = play.text!;
    final wildcard = PromptCard(
      id: 'wildcard_${DateTime.now().millisecondsSinceEpoch}',
      suit: CardSuit.special,
      title: switch (play.displayText ?? trimmed) {
        final t when t.length > 18 => '${t.substring(0, 18)}…',
        final t => t,
      },
      subtitle: 'Wildcard prompt',
      prompt: trimmed,
      emoji: '🃏',
      iconId: 'wand',
      role: CardRole.action,
    );

    final activeJokers = play.jokers;
    state = state.copyWith(
      isExecuting: true,
      playedSteps: [
        PlayedCardStep(
          card: wildcard,
          status: CardExecutionStatus.running,
          resultBadge: 'RUNNING',
        ),
      ],
    );

    final stopwatch = Stopwatch()..start();
    var ok = await _ensureAgentConnected(
      _agentFor(play),
      agentId: play.agentId,
    );
    if (!current()) return false;
    final shell = play.agentId == 'local';
    if (ok && play.branch != null && !await _stillOnBranch(play)) {
      if (!current()) return false;
      ok = false;
      await refreshRepoRadar();
    }
    if (!current()) return false;
    if (!ok) _keepUnsent(play);
    if (ok) {
      final slashCommand = RegExp(r'^/[\w-]+(?:\s|$)').hasMatch(trimmed);
      final compiled = shell || slashCommand
          ? trimmed
          : compileStepPrompt(
              stepCard: wildcard,
              contextCards: const [],
              activeJokers: activeJokers,
            );
      ok = await ref
          .read(terminalProvider.notifier)
          .submitCommand(
            steered && !shell && !slashCommand
                ? '$_steerPreamble$compiled'
                : compiled,
            sessionId: workspace.id,
            activeRules: slashCommand ? 0 : activeJokers.length,
            displayText: [
              if (steered) 'Steer',
              play.displayText ?? trimmed,
            ].join('  ·  '),
          );
    }
    stopwatch.stop();
    if (!current()) return false;
    final secs = (stopwatch.elapsedMilliseconds / 1000).toStringAsFixed(1);
    _updateStep(
      0,
      (s) => s.copyWith(
        status: ok ? CardExecutionStatus.completed : CardExecutionStatus.failed,
        elapsed: stopwatch.elapsed,
        resultBadge: ok ? '${secs}s' : 'FAIL',
      ),
    );
    if (!ok) return false;
    return true;
  }

  /// Nothing reached the agent. Keep the original prompt, cards, and note
  /// ahead of later work so Resume can retry after the connection is fixed.
  void _keepUnsent(QueuedPlay play) {
    if (play.isGoal) return; // The goal already has its own Resume action.
    state = state.copyWith(queue: [play, ...state.queue], queuePaused: true);
  }

  void _updateStep(int index, PlayedCardStep Function(PlayedCardStep) update) {
    if (index < 0 || index >= state.playedSteps.length) return;
    final steps = [...state.playedSteps];
    steps[index] = update(steps[index]);
    state = state.copyWith(playedSteps: steps);
  }
}
