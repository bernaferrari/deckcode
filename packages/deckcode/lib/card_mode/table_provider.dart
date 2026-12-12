import '../app/settings_provider.dart';
import 'pending_work.dart';
export 'pending_work.dart';
import 'package:path/path.dart' as p;
import '../terminal/session_workspace.dart';
import 'hand_suggestion.dart';

import 'package:flutter/foundation.dart' show visibleForTesting, listEquals;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:acp_client/acp_client.dart';
import 'package:deckcode/card_mode/card_deck.dart';
import 'package:deckcode/card_mode/dealer.dart';
import 'package:deckcode/card_mode/playing_card.dart';
import 'package:deckcode/card_mode/repo_radar.dart';
import 'package:deckcode/card_mode/shell_provider.dart';
import 'package:deckcode/card_mode/table_progress.dart';
import 'package:deckcode/terminal/models/chat_message.dart'
    show PlayedHand, UserMessage;
import 'package:deckcode/terminal/terminal_provider.dart';

/// Represents a card currently placed on the Play Mat
class PlayedCardStep {
  final PromptCard card;
  final CardExecutionStatus status;
  final Duration? elapsed;
  final String? resultBadge;

  const PlayedCardStep({
    required this.card,
    this.status = CardExecutionStatus.pending,
    this.elapsed,
    this.resultBadge,
  });

  PlayedCardStep copyWith({
    CardExecutionStatus? status,
    Duration? elapsed,
    String? resultBadge,
  }) {
    return PlayedCardStep(
      card: card,
      status: status ?? this.status,
      elapsed: elapsed ?? this.elapsed,
      resultBadge: resultBadge ?? this.resultBadge,
    );
  }
}

/// Something worth a moment of celebration on the table.
enum MomentKind { goalCleared, combo, jokerEarned }

class TableMoment {
  final int id;
  final MomentKind kind;
  final String title;
  final String detail;

  const TableMoment({
    required this.id,
    required this.kind,
    required this.title,
    required this.detail,
  });
}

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

/// A Joker the table is offering, and why.
class JokerOffer {
  final JokerCard joker;
  final String reason;

  const JokerOffer(this.joker, this.reason);
}

/// Complete state of the Balatro-style Card Table
class CardTableState {
  final String activeDeckId;
  final List<PromptCard> hand;
  final List<String> selectedCardIds;

  /// What sits in each play slot, left to right; gaps are null. Selected
  /// cards play in this order.
  final List<String?> slotIds;
  final List<JokerCard> jokers;
  final List<PlayedCardStep> playedSteps;
  final List<PromptCard> playedContextCards;
  final String? lastComboName;
  final double? lastComboMultiplier;
  final bool isExecuting;
  final int handsPlayed;
  final String selectedAgentId; // 'demo', 'local', or AgentConfig.id
  final RepoSnapshot repoSnapshot;
  final List<QueuedPlay> queue;

  /// Stopping a turn holds the queue until the user resumes it.
  final bool queuePaused;

  /// Deck cards thrown away since the last reshuffle. They come back when
  /// the draw pile runs out.
  final List<String> discardPile;

  /// Times the discard pile went back into the deck.
  final int reshuffles;
  final GoalRun? goalRun;

  /// Cards dealt since the player last touched the hand.
  final Set<String> freshCardIds;
  final TableGoal? goal;
  final TableMoment? moment;
  final JokerOffer? jokerOffer;
  final TableProgress progress;
  final FailedCommand? failure;

  const CardTableState({
    this.activeDeckId = 'ship_safe',
    this.hand = const [],
    this.selectedCardIds = const [],
    this.slotIds = const [null, null, null, null],
    this.jokers = const [],
    this.playedSteps = const [],
    this.playedContextCards = const [],
    this.lastComboName,
    this.lastComboMultiplier,
    this.isExecuting = false,
    this.handsPlayed = 0,
    this.selectedAgentId = 'demo',
    this.repoSnapshot = const RepoSnapshot(),
    this.queue = const [],
    this.queuePaused = false,
    this.discardPile = const [],
    this.reshuffles = 0,
    this.goalRun,
    this.freshCardIds = const {},
    this.goal,
    this.moment,
    this.jokerOffer,
    this.progress = const TableProgress(),
    this.failure,
  });

  /// The hand without the cards laid out on the table.
  List<PromptCard> get handInReach => [
    for (final c in hand)
      if (!selectedCardIds.contains(c.id)) c,
  ];

  List<PromptCard?> get slotCards {
    final byId = {for (final c in hand) c.id: c};
    return [for (final id in slotIds) id == null ? null : byId[id]];
  }

  List<PromptCard> get selectedCards {
    final byId = {for (final c in hand) c.id: c};
    return selectedCardIds
        .map((id) => byId[id])
        .whereType<PromptCard>()
        .toList();
  }

  /// Cards left to draw before the discard pile is shuffled back in.
  int get deckLeft {
    final out = {...discardPile, for (final c in hand) c.id};
    return fullDeck.where((c) => !out.contains(c.id)).length;
  }

  List<JokerCard> get activeJokers => jokers.where((j) => j.isActive).toList();

  HandCombo get currentCombo => ComboDetector.evaluate(selectedCards);

  ComboUpgrade? get currentUpgrade => ComboDetector.upgrade(selectedCards);

  StarterDeck get activeDeck => starterDecks.firstWhere(
    (d) => d.id == activeDeckId,
    orElse: () => starterDecks.first,
  );

  CardTableState copyWith({
    String? activeDeckId,
    List<PromptCard>? hand,
    List<String>? selectedCardIds,
    List<String?>? slotIds,
    List<JokerCard>? jokers,
    List<PlayedCardStep>? playedSteps,
    List<PromptCard>? playedContextCards,
    String? lastComboName,
    double? lastComboMultiplier,
    bool? isExecuting,
    int? handsPlayed,
    String? selectedAgentId,
    RepoSnapshot? repoSnapshot,
    List<QueuedPlay>? queue,
    bool? queuePaused,
    List<String>? discardPile,
    int? reshuffles,
    GoalRun? goalRun,
    bool clearGoalRun = false,
    Set<String>? freshCardIds,
    TableGoal? goal,
    bool clearGoal = false,
    TableMoment? moment,
    JokerOffer? jokerOffer,
    TableProgress? progress,
    FailedCommand? failure,
    bool clearPlayed = false,
    bool clearMoment = false,
    bool clearOffer = false,
    bool clearFailure = false,
  }) {
    final slots =
        slotIds ??
        (selectedCardIds == null
            ? this.slotIds
            : _fitSlots(this.slotIds, selectedCardIds));
    return CardTableState(
      activeDeckId: activeDeckId ?? this.activeDeckId,
      hand: hand ?? this.hand,
      selectedCardIds: slots.whereType<String>().toList(),
      slotIds: slots,
      jokers: jokers ?? this.jokers,
      playedSteps: clearPlayed ? const [] : (playedSteps ?? this.playedSteps),
      playedContextCards: clearPlayed
          ? const []
          : (playedContextCards ?? this.playedContextCards),
      lastComboName: clearPlayed ? null : (lastComboName ?? this.lastComboName),
      lastComboMultiplier: clearPlayed
          ? null
          : (lastComboMultiplier ?? this.lastComboMultiplier),
      isExecuting: isExecuting ?? this.isExecuting,
      handsPlayed: handsPlayed ?? this.handsPlayed,
      selectedAgentId: selectedAgentId ?? this.selectedAgentId,
      repoSnapshot: repoSnapshot ?? this.repoSnapshot,
      queue: queue ?? this.queue,
      queuePaused:
          (queue ?? this.queue).isNotEmpty && (queuePaused ?? this.queuePaused),
      discardPile: discardPile ?? this.discardPile,
      reshuffles: reshuffles ?? this.reshuffles,
      goalRun: clearGoalRun ? null : (goalRun ?? this.goalRun),
      freshCardIds: freshCardIds ?? this.freshCardIds,
      goal: clearGoal ? null : goal ?? this.goal,
      moment: clearMoment ? null : (moment ?? this.moment),
      jokerOffer: clearOffer ? null : (jokerOffer ?? this.jokerOffer),
      progress: progress ?? this.progress,
      failure: clearFailure ? null : (failure ?? this.failure),
    );
  }

  /// Keeps cards that stay selected where they were and puts new ones in the
  /// first open slots.
  static List<String?> _fitSlots(List<String?> old, List<String> ids) {
    final slots = [
      for (var i = 0; i < CardTableNotifier.maxSelectable; i++)
        i < old.length && ids.contains(old[i]) ? old[i] : null,
    ];
    for (final id in ids) {
      if (slots.contains(id)) continue;
      final free = slots.indexOf(null);
      if (free == -1) break;
      slots[free] = id;
    }
    return slots;
  }
}

class CardTableNotifier extends Notifier<CardTableState> {
  final SessionWorkspace workspace;
  String get draft =>
      ref
          .read(terminalProvider)
          .sessions
          .where((s) => s.id == workspace.id)
          .firstOrNull
          ?.draft ??
      '';
  set draft(String text) =>
      ref.read(terminalProvider.notifier).setDraft(workspace.id, text);
  CardTableNotifier(this.workspace);

  Future<bool>? _connecting;
  String? _connectingTo;
  bool get _open => ref.mounted && workspace.isOpen(ref.read(terminalProvider));

  TableProgress get _progress => ref.read(tableProgressProvider);

  /// Bumped by every run and every interrupt, so a run that was stopped or
  /// steered away from can tell it no longer owns the table.
  int _turn = 0;
  int _momentId = 0;

  /// Follow-ups dealt from the last turn; they stay until the next one.
  List<PromptCard> _loot = const [];

  /// Live cards the player threw away or played. One comes back if what it
  /// says changes.
  final _dismissed = <String>{};

  static String _dismissKey(PromptCard c) => '${c.id}|${c.subtitle}';
  List<SkillInfo> _skills = const [];
  String? _rulesFile;
  bool _loaded = false;
  Future<void>? _reloadInFlight;

  static const int maxSelectable = 4;

  @override
  CardTableState build() {
    final initialDeck = starterDecks.first;
    workspace.retainWhileOpen(ref);
    listenSelf((old, next) {
      if (old != null &&
          (!listEquals(old.slotIds, next.slotIds) ||
              old.queue != next.queue ||
              old.isExecuting != next.isExecuting)) {
        ref
            .read(terminalProvider.notifier)
            .setWorkspaceActivity(
              workspace.id,
              pending: PendingWork(slots: next.slotCards, queue: next.queue),
              agentRunning: next.isExecuting,
            );
      }
    });
    ref.listen(sessionShellProvider(workspace), _onShellChanged);
    // A folder selected from the picker can reuse a blank, already open table.
    ref.listen(
      terminalProvider.select(
        (terminal) => terminal.sessions
            .where((s) => s.id == workspace.id)
            .firstOrNull
            ?.selectedAgentId,
      ),
      (_, id) {
        if (id != null && state.selectedAgentId != id) {
          pauseGoal(because: 'Agent changed');
          _loot = const [];
          state = state.copyWith(
            selectedAgentId: id,
            queuePaused: state.queue.isNotEmpty,
          );
          _dealLive();
        }
      },
    );
    ref.listen(tableProgressProvider, (previous, progress) {
      state = state.copyWith(progress: progress, jokers: _jokersFor(progress));
      if (previous?.pins != progress.pins && progress.pins.isNotEmpty) {
        _dealLive();
      }
    });
    Future.microtask(reload);
    final deckCards = CardDeck().drawForDeck(initialDeck, count: 7);
    final session = ref
        .read(terminalProvider)
        .sessions
        .where((s) => s.id == workspace.id)
        .firstOrNull;
    final pending = session?.pending ?? const PendingWork();
    final staged = pending.slots.whereType<PromptCard>().toList();
    final ids = staged.map((c) => c.id).toSet();
    return CardTableState(
      activeDeckId: initialDeck.id,
      hand: [
        ...staged,
        ...deckCards.where((c) => !ids.contains(c.id)),
      ].take(Dealer.handSize).toList(),
      jokers: _jokersFor(const TableProgress()),
      selectedAgentId: session?.selectedAgentId ?? 'demo',
    ).copyWith(
      slotIds: staged.isEmpty ? null : pending.slots.map((c) => c?.id).toList(),
      queue: pending.queue,
      queuePaused: pending.queue.isNotEmpty,
    );
  }

  String? get _workingDirectory => workspace.directory;

  /// Reads saved progress, the skills on disk, the project's rules file,
  /// and the repo, then deals.
  Future<void> reload() => _reloadInFlight ??= _loadTable().whenComplete(
    () => _reloadInFlight = null,
  );

  Future<void> _loadTable() async {
    if (!_open) return;
    final dir = _workingDirectory;
    final (_, skills, rules) = await (
      ref.read(tableProgressProvider.notifier).ready,
      SkillLibrary.scan(dir),
      SkillLibrary.rulesFile(dir),
    ).wait;
    if (!_open) return;
    final progress = ref.read(tableProgressProvider);
    final remembered = progress.projectDecks[dir];
    if (!_loaded &&
        remembered != null &&
        state.selectedCards.isEmpty &&
        !state.isExecuting &&
        starterDecks.any((d) => d.id == remembered)) {
      selectDeck(remembered, remember: false);
    }
    _skills = skills;
    _rulesFile = rules;
    if (!_loaded) {
      final history = ref
          .read(terminalProvider)
          .sessions
          .firstWhere((s) => s.id == workspace.id)
          .history;
      final last = history.whereType<UserMessage>().lastOrNull;
      if (last != null &&
          DateTime.now().difference(last.timestamp).inHours >= 8 &&
          state.selectedAgentId != 'demo') {
        _loot = [
          const PromptCard(
            id: 'loot_return',
            suit: CardSuit.clubs,
            rank: CardRank.ace,
            title: 'Pick up here',
            subtitle: 'Resume this session',
            prompt:
                'Summarize where we stopped in this session. Compare the current working tree with the last changes, identify unfinished work and suggest one next step. Do not make edits.',
            emoji: '📖',
            source: CardSource.loot,
          ),
        ];
      }
    }
    _loaded = true;
    state = state.copyWith(progress: progress, jokers: _jokersFor(progress));
    _offerHouseRules();
    if (state.jokerOffer == null) _maybeOfferJoker();
    await refreshRepoRadar();
  }

  // ---------------------------------------------------------------------------
  // Jokers

  JokerCard? get _houseRules => _rulesFile == null
      ? null
      : JokerCard(
          id: 'joker_house',
          name: 'House Rules',
          tagline: 'Follow this project\'s $_rulesFile',
          rulePrompt:
              'Follow the conventions in this project\'s $_rulesFile. Read it '
              'first if you have not already.',
          iconId: 'book_open',
          accentColorValue: 0xFF0EA5E9,
          isActive: true,
        );

  List<JokerCard> _catalog() => [...defaultJokers, ?_houseRules];

  List<JokerCard> _jokersFor(TableProgress progress) {
    return [
      for (final j in _catalog())
        j.copyWith(
          isActive:
              progress.ownedJokers.contains(j.id) &&
              !progress.offJokers.contains(j.id),
        ),
    ];
  }

  void _offerHouseRules() {
    final house = _houseRules;
    if (house == null) return;
    final p = _progress;
    if (p.ownedJokers.contains(house.id) ||
        p.declinedAt.containsKey(house.id)) {
      return;
    }
    _grant(house, 'This project has a $_rulesFile');
  }

  void _maybeOfferJoker() {
    if (state.jokerOffer != null) return;
    final p = _progress;
    final habit = Dealer.jokerToOffer(
      habitCounts: p.habits,
      owned: p.ownedJokers,
      declinedAt: p.declinedAt,
    );
    if (habit == null) return;
    final joker = _catalog().where((j) => j.id == habit.jokerId).firstOrNull;
    if (joker == null) return;
    _grant(joker, habit.reason);
  }

  /// Remember a suggestion switched off so
  /// it never changes a prompt without the player's say, and is announced
  /// (as [CardTableState.jokerOffer]) with a way to turn it on.
  void _grant(JokerCard joker, String reason) {
    final progress = _progress.copyWith(
      ownedJokers: {..._progress.ownedJokers, joker.id},
      offJokers: {..._progress.offJokers, joker.id},
    );
    state = state.copyWith(
      progress: progress,
      jokers: _jokersFor(progress),
      jokerOffer: JokerOffer(joker, reason),
    );
    ref.read(tableProgressProvider.notifier).replace(progress);
  }

  /// Turns the suggested rule on, and closes its announcement.
  void acceptJokerOffer() {
    final offer = state.jokerOffer;
    if (offer == null) return;
    final joker = state.jokers.where((j) => j.id == offer.joker.id).firstOrNull;
    if (joker != null && !joker.isActive) toggleJoker(joker.id);
    state = state.copyWith(
      clearOffer: true,
      moment: _moment(
        MomentKind.jokerEarned,
        '${offer.joker.name} is on',
        offer.joker.tagline,
      ),
    );
  }

  /// Closes the announcement; the rule stays in the house rules, off.
  void declineJokerOffer() {
    if (state.jokerOffer == null) return;
    state = state.copyWith(clearOffer: true);
  }

  void toggleJoker(String jokerId) {
    final updated = state.jokers
        .map((j) => j.id == jokerId ? j.copyWith(isActive: !j.isActive) : j)
        .toList();
    final on = updated.where((j) => j.id == jokerId).firstOrNull?.isActive;
    final off = {..._progress.offJokers};
    if (on == true) {
      off.remove(jokerId);
    } else if (on == false) {
      off.add(jokerId);
    }
    final progress = _progress.copyWith(
      ownedJokers: {..._progress.ownedJokers, jokerId},
      offJokers: off,
    );
    state = state.copyWith(jokers: updated, progress: progress);
    ref.read(tableProgressProvider.notifier).replace(progress);
  }

  TableMoment _moment(MomentKind kind, String title, String detail) =>
      TableMoment(id: ++_momentId, kind: kind, title: title, detail: detail);

  void dismissMoment(int id) {
    if (state.moment?.id == id) state = state.copyWith(clearMoment: true);
  }

  // ---------------------------------------------------------------------------
  // The hand

  Future<List<String>> listBranches() => RepoRadar.branches(_workingDirectory);

  /// Returns why the switch failed, or null.
  Future<String?> switchBranch(String branch) async {
    if (state.selectedAgentId == 'demo') {
      return 'Branch switching is disabled in Demo.';
    }
    final root = state.repoSnapshot.root ?? _workingDirectory;
    if (root == null) return 'Open a project folder first.';
    bool inside(String? path) =>
        path != null && (path == root || p.isWithin(root, path));
    final affected = <CardTableNotifier>{this};
    for (final session in ref.read(terminalProvider).sessions) {
      final key = (id: session.id, directory: session.workingDirectory);
      final provider = sessionTableProvider(key);
      final table = ref.read(provider.exists) ? ref.read(provider) : null;
      final shared =
          key == workspace ||
          session.workingDirectory == _workingDirectory ||
          (table?.repoSnapshot.root == null
              ? inside(key.directory)
              : table?.repoSnapshot.root == root);
      if (shared && table != null) {
        if (table.isExecuting) {
          return 'Wait for the agent in this project to finish first.';
        }
        affected.add(ref.read(provider.notifier));
      }
      final shell = sessionShellProvider(key);
      if (ref.read(shell.exists)) {
        final terminal = ref.read(shell);
        if (terminal.isRunning && (shared || inside(terminal.cwd))) {
          return 'Wait for the terminal command in this project to finish first.';
        }
      }
    }
    final error = await RepoRadar.switchTo(_workingDirectory, branch);
    if (error == null) {
      await Future.wait([
        for (final table in affected)
          if (table._open) table.refreshRepoRadar(),
      ]);
    }
    return error;
  }

  @visibleForTesting
  void debugSetRepo(RepoSnapshot repo) => _applyRepo(repo);

  int _scan = 0;

  Future<void> refreshRepoRadar() async {
    final scan = ++_scan;
    // A fresh window must not inherit the repository that launched the app.
    final directory = _workingDirectory;
    final snapshot = directory == null
        ? const RepoSnapshot()
        : await RepoRadar.inspect(directory);
    if (!_open || scan != _scan) return;
    _applyRepo(snapshot);
  }

  void _applyRepo(RepoSnapshot snapshot) {
    var goal = state.goal;
    if (goal != null &&
        (!snapshot.isGitRepo || snapshot.branch != goal.startBranch)) {
      stopGoal();
      goal = null;
    }
    if (goal?.id == 'goal_ship' && goal?.startHead != snapshot.head) {
      stopGoal();
      goal = null;
    }
    final previous = state.repoSnapshot;
    if (goal != null &&
        previous.changeSignature != null &&
        previous.changeSignature != snapshot.changeSignature &&
        (previous.head == snapshot.head || snapshot.hasChanges)) {
      goal = GoalEngine.invalidateChanges(goal);
      _loot = const [];
    }
    if (goal != null &&
        state.goalRun == null &&
        goal.doneCount == 0 &&
        !GoalEngine.goalOptions(
          snapshot,
          failure: state.failure,
        ).any((g) => g.id == goal!.id) &&
        previous.head == snapshot.head) {
      goal = null;
    }
    if (goal == null) {
      goal = _nextGoal(snapshot);
    } else {
      goal = GoalEngine.checkRepo(goal, snapshot);
    }
    final enriched = [
      for (final card in state.hand)
        switch (card.id) {
          'clubs_diff' => card.copyWith(
            subtitle: switch (snapshot.unstagedStat) {
              final stat? when stat.isNotEmpty => stat.split(',').first,
              _ when snapshot.stagedFileCount > 0 =>
                'Only staged · use Staged Diff',
              _ => 'Attach unstaged diff',
            },
          ),
          'clubs_status' => card.copyWith(
            subtitle: snapshot.hasChanges
                ? '${snapshot.changedFileCount} changed'
                : 'Attach modified files',
          ),
          _ => card,
        },
    ];
    state = state.copyWith(repoSnapshot: snapshot, hand: enriched);
    _dealLive();
    _setGoal(goal);
  }

  /// Suggested cards are printed with a fixed rank, so three of them could
  /// all be K♦. No two cards of a suit share a rank in a real hand: a live
  /// card that collides takes the next free one down (and keeps it after).
  List<PromptCard> _distinctRanks(
    List<PromptCard> hand,
    Map<String, PromptCard> before,
  ) {
    const order = [
      CardRank.king,
      CardRank.queen,
      CardRank.jack,
      CardRank.ten,
      CardRank.nine,
      CardRank.eight,
      CardRank.seven,
      CardRank.six,
      CardRank.five,
      CardRank.four,
      CardRank.three,
      CardRank.two,
    ];
    final taken = <(CardSuit, CardRank)>{
      for (final c in hand)
        if (!_isLive(c)) (c.suit, c.rank),
    };
    return [
      for (final c in hand)
        if (!_isLive(c))
          c
        else
          () {
            final kept = before[c.id]?.rank ?? c.rank;
            var rank = kept;
            if (taken.contains((c.suit, rank))) {
              rank = order.firstWhere(
                (r) => !taken.contains((c.suit, r)),
                orElse: () => kept,
              );
            }
            taken.add((c.suit, rank));
            return rank == c.rank ? c : c.copyWith(rank: rank);
          }(),
    ];
  }

  /// Puts the current loot and repo cards at the front of the hand.
  void _dealLive() {
    final repoCards = Dealer.repoCards(
      state.repoSnapshot,
      failure: state.failure,
    ).where((c) => !_dismissed.contains(_dismissKey(c)));
    final live = <PromptCard>[];
    final urgent = repoCards.where(
      (card) => card.id == 'repo_fail' || card.id == 'repo_conflicts',
    );
    final hasReview = _loot.any((card) => card.id.startsWith('loot_review_'));
    for (final c in [
      ...urgent,
      ..._loot,
      ...repoCards.where((c) => !hasReview || c.id != 'repo_review'),
    ]) {
      if (live.length >= Dealer.maxLiveCards) break;
      if (!state.selectedCardIds.contains(c.id) &&
          {
                ...state.selectedCardIds,
                ...state.progress.pins,
                ...live.map((c) => c.id),
              }.length >=
              Dealer.maxHandSize) {
        continue;
      }
      if (live.every((l) => l.id != c.id)) live.add(c);
    }

    final selected = state.selectedCardIds.toSet();
    final before = {for (final c in state.hand) c.id: c};
    final liveIds = live.map((c) => c.id).toSet();
    final keptLive = state.hand.where(
      (c) => _isLive(c) && selected.contains(c.id) && !liveIds.contains(c.id),
    );
    final pins = state.progress.pins;
    final rest = [
      for (final id in pins)
        before[id] ?? fullDeck.firstWhere((c) => c.id == id),
      for (final card in state.hand)
        if (!_isLive(card) && !pins.contains(card.id)) card,
    ];

    // A radar refresh must never rewrite a prompt already on the table.
    var hand = [
      for (final card in live)
        if (selected.contains(card.id)) before[card.id] ?? card else card,
      ...keptLive,
      ...rest,
    ];
    // Over size: drop unselected deck cards from the end.
    for (
      var i = hand.length - 1;
      hand.length > Dealer.handSize && i >= 0;
      i--
    ) {
      final c = hand[i];
      if (!_isLive(c) && !selected.contains(c.id) && !pins.contains(c.id)) {
        _toDiscardPile([c]);
        hand.removeAt(i);
      }
    }
    if (hand.length < Dealer.handSize) {
      hand = [...hand, ..._draw(Dealer.handSize - hand.length, hand)];
    }
    hand = _distinctRanks(hand, before);

    final changed =
        hand.length != state.hand.length ||
        hand.indexed.any((e) {
          final old = before[e.$2.id];
          return state.hand[e.$1].id != e.$2.id ||
              old == null ||
              old.subtitle != e.$2.subtitle ||
              old.prompt != e.$2.prompt;
        });
    if (!changed) return;
    final fresh = {
      ...state.freshCardIds,
      for (final c in hand)
        if (!before.containsKey(c.id) && _isLive(c)) c.id,
    }..removeWhere((id) => hand.every((c) => c.id != id));
    state = state.copyWith(hand: hand, freshCardIds: fresh);
  }

  bool _isLive(PromptCard c) =>
      c.source == CardSource.repo || c.source == CardSource.loot;

  /// Deck cards (and now and then a skill) not already in [hand] or
  /// [exclude].
  List<PromptCard> _draw(
    int count,
    List<PromptCard> hand, {
    Set<String> exclude = const {},
  }) {
    if (count <= 0) return const [];
    _reshuffleIfShort(count);
    final inHand = {
      ...hand.map((c) => c.id),
      ...exclude,
      ...state.discardPile,
      ..._burned,
    };
    final out = <PromptCard>[];

    // Refill in the chosen deck's order, followed by the catalog.
    // Skills remain searchable without displacing a familiar card.
    final candidates = CardDeck()
        .drawForDeck(state.activeDeck, count: fullDeck.length)
        .where((c) => !inHand.contains(c.id))
        .toList();
    final hasContext = hand.any((c) => c.role == CardRole.context);
    if (!hasContext) {
      final ctx = candidates
          .where((c) => c.role == CardRole.context)
          .firstOrNull;
      if (ctx != null && out.length < count) {
        out.add(ctx);
        candidates.remove(ctx);
      }
    }
    for (final c in candidates) {
      if (out.length >= count) break;
      out.add(c);
    }
    return out;
  }

  void togglePin(String id) {
    if (!fullDeck.any((c) => c.id == id)) return;
    final pins = {..._progress.pins};
    if (!pins.remove(id)) {
      if (pins.length >= 2) return;
      pins.add(id);
      _burned.remove(id);
      state = state.copyWith(discardPile: [...state.discardPile]..remove(id));
    }
    ref
        .read(tableProgressProvider.notifier)
        .replace(_progress.copyWith(pins: pins));
  }

  void saveHand(String name, List<PromptCard> cards) {
    final key = name.trim();
    if (key.isEmpty ||
        cards.isEmpty ||
        cards.length > maxSelectable ||
        cards.any(
          (c) => c.source != CardSource.deck && c.source != CardSource.forged,
        )) {
      return;
    }
    ref
        .read(tableProgressProvider.notifier)
        .replace(
          _progress.copyWith(
            savedHands: {
              ..._progress.savedHands,
              key: List.unmodifiable(cards),
            },
          ),
        );
  }

  void forgetHand(String name) {
    ref
        .read(tableProgressProvider.notifier)
        .replace(
          _progress.copyWith(
            savedHands: {..._progress.savedHands}..remove(name),
            recentHands: {..._progress.recentHands}
              ..removeWhere((_, saved) => saved == name),
            favorites: {..._progress.favorites}..remove(name),
          ),
        );
  }

  void restoreHand(String name) {
    final cards = _progress.savedHands[name];
    if (cards == null) return;
    _stage(cards);
  }

  HandSuggestion? get suggestion {
    if (state.isExecuting ||
        state.selectedAgentId == 'local' ||
        state.selectedCardIds.isNotEmpty ||
        state.queuePaused) {
      return null;
    }
    final recent = _progress.recentHands[_workingDirectory];
    return HandSuggestion.choose(
      repo: state.repoSnapshot,
      hand: state.hand,
      goal: state.goal,
      recentName: recent,
      recentCards: _progress.savedHands[recent],
    );
  }

  void stageSuggestion() {
    final choice = suggestion;
    if (choice != null) _stage(choice.cards);
  }

  void _stage(List<PromptCard> cards) {
    final ids = cards.map((c) => c.id).toSet();
    final others = state.hand.where((c) => !ids.contains(c.id));
    final retained = [
      ...others.where((c) => state.progress.pins.contains(c.id)),
      ...others.where((c) => !state.progress.pins.contains(c.id)),
    ];
    final hand = [
      ...cards,
      ...retained.take(Dealer.maxHandSize - cards.length),
    ];
    _burned.removeAll(ids);
    state = state.copyWith(
      hand: hand,
      slotIds: [
        ...ids,
        ...List<String?>.filled(maxSelectable - ids.length, null),
      ],
      discardPile: state.discardPile.where((id) => !ids.contains(id)).toList(),
    );
  }

  void selectDeck(String deckId, {bool remember = true}) {
    final deck = starterDecks.firstWhere(
      (d) => d.id == deckId,
      orElse: () => starterDecks.first,
    );
    final dir = _workingDirectory;
    if (remember && dir != null) {
      ref
          .read(tableProgressProvider.notifier)
          .replace(
            _progress.copyWith(
              projectDecks: {..._progress.projectDecks, dir: deck.id},
            ),
          );
    }
    final live = state.hand
        .where((c) => _isLive(c) || state.progress.pins.contains(c.id))
        .toList();
    final deckCards = CardDeck()
        .drawForDeck(deck, count: fullDeck.length)
        .where((c) => !live.contains(c))
        .take((Dealer.handSize - live.length).clamp(0, Dealer.handSize));
    state = state.copyWith(
      activeDeckId: deck.id,
      hand: [...live, ...deckCards],
      selectedCardIds: const [],
    );
  }

  /// Throws every unpicked card that is not live onto the discard pile and
  /// deals new ones.
  bool redrawHand() {
    final selected = state.selectedCardIds.toSet();
    final keep = state.hand
        .where(
          (c) =>
              _isLive(c) ||
              selected.contains(c.id) ||
              state.progress.pins.contains(c.id),
        )
        .toList();
    final thrown = state.hand.where((c) => !keep.contains(c)).toList();
    if (thrown.isEmpty) return false;
    _toDiscardPile(thrown);
    final drawn = _draw(Dealer.handSize - keep.length, keep);
    state = state.copyWith(
      hand: [...keep, ...drawn],
      freshCardIds: {...state.freshCardIds, ...drawn.map((c) => c.id)},
    );
    return true;
  }

  /// Puts thrown-away deck cards on the discard pile.
  /// Cards burned this session: never drawn again, never shuffled back.
  final _burned = <String>{};

  void _toDiscardPile(Iterable<PromptCard> cards) {
    final deckIds = {for (final c in fullDeck) c.id};
    final ids = cards
        .map((c) => c.id)
        .where(
          (id) => deckIds.contains(id) && !state.progress.pins.contains(id),
        );
    if (ids.isEmpty) return;
    state = state.copyWith(
      discardPile: {...state.discardPile, ...ids}.toList(),
    );
  }

  /// Shuffles the discard pile back into the deck when fewer than [needed]
  /// cards are left to draw.
  void _reshuffleIfShort(int needed) {
    if (needed <= 0 || state.deckLeft >= needed) return;
    // Burned cards stay out; only the rest goes back in.
    if (state.discardPile.every(_burned.contains)) return;
    state = state.copyWith(
      discardPile: [..._burned],
      reshuffles: state.reshuffles + 1,
    );
  }

  /// Every card that could be pulled into the hand: the deck, then skills.
  List<PromptCard> get catalog => [
    ..._progress.forged.values,
    ...fullDeck,
    for (final s in _skills) Dealer.skillCard(s),
  ];

  /// Takes any card into the hand, straight from the deck. A full hand
  /// throws its last unpicked deck card away to make room.
  void pullCard(PromptCard card) {
    if (state.hand.any((c) => c.id == card.id)) {
      markSeen(card.id);
      return;
    }
    final selected = state.selectedCardIds.toSet();
    var hand = [...state.hand, card];
    if (hand.length > Dealer.maxHandSize) {
      final out = hand.lastIndexWhere(
        (c) =>
            c.id != card.id &&
            !_isLive(c) &&
            !selected.contains(c.id) &&
            !state.progress.pins.contains(c.id),
      );
      if (out != -1) {
        _toDiscardPile([hand[out]]);
        hand = [...hand]..removeAt(out);
      }
    }
    state = state.copyWith(
      hand: hand,
      discardPile: state.discardPile.where((id) => id != card.id).toList(),
      freshCardIds: {...state.freshCardIds, card.id},
    );
  }

  /// Swaps one card for a new one.
  bool discardCard(String cardId) {
    if (state.progress.pins.contains(cardId)) return false;
    final index = state.hand.indexWhere((c) => c.id == cardId);
    if (index == -1) return false;
    final card = state.hand[index];
    if (_isLive(card)) {
      _dismissed.add(_dismissKey(card));
      _loot = _loot.where((c) => c.id != cardId).toList();
    }
    // Burned: out for the session (it sits in the discard pile, which never
    // gives burned cards back).
    _burned.add(card.id);
    _toDiscardPile([card]);
    final hand = [...state.hand]..removeAt(index);
    final drawn = _draw(1, hand);
    if (drawn.isNotEmpty) hand.insert(index, drawn.first);
    state = state.copyWith(
      hand: hand,
      slotIds: [for (final id in state.slotIds) id == cardId ? null : id],
      freshCardIds: {
        ...state.freshCardIds.where((id) => id != cardId),
        ...drawn.map((c) => c.id),
      },
    );
    return true;
  }

  void markSeen(String cardId) {
    if (!state.freshCardIds.contains(cardId)) return;
    state = state.copyWith(
      freshCardIds: {...state.freshCardIds}..remove(cardId),
    );
  }

  void sortHandBySuit() {
    const suitOrder = {
      CardSuit.special: 0,
      CardSuit.clubs: 1,
      CardSuit.spades: 2,
      CardSuit.diamonds: 3,
      CardSuit.hearts: 4,
    };
    final sorted = [...state.hand]
      ..sort((a, b) {
        final sCmp = (suitOrder[a.suit] ?? 9).compareTo(suitOrder[b.suit] ?? 9);
        if (sCmp != 0) return sCmp;
        return b.rank.value.compareTo(a.rank.value);
      });
    state = state.copyWith(hand: sorted);
  }

  void toggleCardSelection(String cardId) {
    final slots = [...state.slotIds];
    if (slots.contains(cardId)) {
      slots[slots.indexOf(cardId)] = null;
      state = state.copyWith(slotIds: slots);
      return;
    }
    final byId = {for (final c in state.hand) c.id: c};
    final card = byId[cardId];
    if (card == null) return;
    // Cards already down keep their order; the new one goes where it belongs
    // in the run of work (look, find, fix, test, review, ship).
    final laid = slots.whereType<String>().toList();
    if (laid.length >= maxSelectable) return;
    final phase = stepPhase(card);
    final at = laid.indexWhere((id) {
      final other = byId[id];
      return other != null && stepPhase(other) > phase;
    });
    laid.insert(at == -1 ? laid.length : at, cardId);
    state = state.copyWith(
      slotIds: [
        for (var i = 0; i < slots.length; i++) i < laid.length ? laid[i] : null,
      ],
      freshCardIds: {...state.freshCardIds}..remove(cardId),
    );
  }

  /// Puts a card in slot [index]. A card already there trades places with
  /// it: into the moved card's old slot, or back into the hand when the new
  /// card came from there. A null [index] takes the first open slot.
  void placeCard(String cardId, [int? index]) {
    final slots = [...state.slotIds];
    final from = slots.indexOf(cardId);
    if (index == null && from < 0 && !slots.contains(null)) return;
    final target =
        index ??
        (from != -1
            ? from
            : (slots.contains(null) ? slots.indexOf(null) : slots.length - 1));
    if (target < 0 || target >= slots.length) return;
    final occupant = slots[target];
    slots[target] = cardId;
    if (occupant != null && occupant != cardId) {
      // From the hand, the card it replaces goes back to the hand.
      if (from != -1) slots[from] = occupant;
    } else if (from != -1 && from != target) {
      slots[from] = null;
    }
    state = state.copyWith(
      slotIds: slots,
      freshCardIds: {...state.freshCardIds}..remove(cardId),
    );
  }

  void returnCard(String cardId) {
    if (!state.selectedCardIds.contains(cardId)) return;
    state = state.copyWith(
      selectedCardIds: [...state.selectedCardIds]..remove(cardId),
    );
  }

  void clearSelection() {
    state = state.copyWith(selectedCardIds: const []);
  }

  void selectAgent(String agentId) {
    ref.read(terminalProvider.notifier).selectAgent(workspace.id, agentId);
  }

  void clearPlayZone() {
    if (state.isExecuting) return;
    state = state.copyWith(clearPlayed: true);
  }

  /// Stage terminal context for review without saving output in the deck.
  bool stageShellEntry(ShellEntry entry, {bool fix = false}) {
    final cmd = entry.command;
    final cards = [
      PromptCard(
        id: 'shell_${entry.id}',
        title: cmd.length > 22 ? '\$ ${cmd.substring(0, 21)}…' : '\$ $cmd',
        prompt: shellEntryAsContext(entry),
        suit: CardSuit.clubs,
        role: CardRole.context,
        source: CardSource.repo,
        rank: CardRank.queen,
        emoji: '💻',
        subtitle: entry.failed
            ? 'Terminal · exit ${entry.exitCode}'
            : 'Terminal output',
      ),
      if (fix)
        PromptCard(
          id: 'shell_fix_${entry.id}',
          title: 'Make it pass',
          prompt:
              'Find the cause of the failed command in the terminal output, '
              'fix it, and rerun the command to confirm.',
          suit: CardSuit.spades,
          rank: CardRank.queen,
          role: CardRole.action,
          source: CardSource.repo,
          emoji: '🔧',
          subtitle: 'Fix the failing command',
        ),
    ];
    final selected = state.selectedCardIds.toSet();
    if ({...selected, ...cards.map((c) => c.id)}.length > maxSelectable) {
      return false;
    }
    for (final card in cards) {
      if (selected.contains(card.id)) continue;
      pullCard(card);
      toggleCardSelection(card.id);
    }
    return true;
  }

  void forgeCustomCard({
    required String title,
    required String prompt,
    required CardSuit suit,
    String subtitle = 'Custom move',
    String emoji = '✨',
  }) {
    final custom = PromptCard.custom(
      title: title.trim(),
      subtitle: subtitle,
      prompt: prompt.trim(),
      emoji: emoji,
      suit: suit,
    );

    ref
        .read(tableProgressProvider.notifier)
        .replace(
          _progress.copyWith(forged: {..._progress.forged, custom.id: custom}),
        );
    pullCard(custom);
    final selected = [...state.selectedCardIds];
    if (selected.length < maxSelectable) {
      selected.add(custom.id);
    }

    state = state.copyWith(selectedCardIds: selected);
  }

  // ---------------------------------------------------------------------------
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
  // The terminal

  void _onShellChanged(ShellState? previous, ShellState next) {
    final entry = next.entries.lastOrNull;
    if (entry == null || entry.isRunning) return;
    final before = previous?.entries.where((e) => e.id == entry.id).firstOrNull;
    if (before != null && !before.isRunning) return;

    if (entry.failed) {
      state = state.copyWith(
        failure: FailedCommand(
          command: entry.command,
          exitCode: entry.exitCode!,
          output: entry.output,
        ),
      );
    } else if (state.failure?.command == entry.command) {
      state = state.copyWith(clearFailure: true);
    }
    if (state.goal case final goal?) {
      state = state.copyWith(
        goal: GoalEngine.checkShell(goal, entry.command, entry.exitCode!),
      );
    }
    if (_loaded) refreshRepoRadar();
  }

  // ---------------------------------------------------------------------------
  // Playing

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

  static final checkoutCards = [
    for (final id in ['clubs_diff', 'spades_fix', 'diamonds_tests'])
      fullDeck.firstWhere((card) => card.id == id),
  ];

  void dismissPractice() {
    ref
        .read(tableProgressProvider.notifier)
        .replace(_progress.copyWith(practiced: true));
  }

  Future<void> playCheckout() async {
    if (state.selectedAgentId != 'demo' ||
        state.goalRun != null ||
        state.isExecuting ||
        state.queue.isNotEmpty) {
      return;
    }
    await _dispatch(
      QueuedPlay(
        id: 'checkout_${DateTime.now().microsecondsSinceEpoch}',
        cards: checkoutCards,
        note: DemoAgentAdapter.checkoutNote,
      ),
      steer: false,
    );
  }

  /// Plays the selected cards. While the agent is busy the hand joins the
  /// queue, or with [steer] replaces the running turn.
  Future<void> playSelectedHand({
    AgentConfig? resolvedAgent,
    bool steer = false,
    String? note,
  }) async {
    final selected = state.selectedCards;
    if (selected.isEmpty || state.selectedAgentId == 'local') return;
    final trimmedNote = note?.trim();
    final play = QueuedPlay(
      branch: _checkout,
      id: 'play_${DateTime.now().microsecondsSinceEpoch}',
      cards: selected,
      jokers: state.activeJokers,
      note: trimmedNote == null || trimmedNote.isEmpty ? null : trimmedNote,
      agent: resolvedAgent,
      agentId: state.selectedAgentId,
    );
    // Played cards leave the hand; the dealer fills the gaps.
    final playedIds = selected.map((c) => c.id).toSet();
    final remaining = state.hand
        .where(
          (c) =>
              !playedIds.contains(c.id) || state.progress.pins.contains(c.id),
        )
        .toList();
    _loot = _loot.where((c) => !playedIds.contains(c.id)).toList();
    _toDiscardPile(selected);
    _dismissed.addAll(
      selected.where((c) => c.source == CardSource.repo).map(_dismissKey),
    );
    final drawn = _draw(
      Dealer.handSize - remaining.length,
      remaining,
      exclude: playedIds,
    );
    state = state.copyWith(
      selectedCardIds: const [],
      hand: [...remaining, ...drawn],
    );
    await _dispatch(play, steer: steer);
  }

  /// Plays a typed prompt through the active Jokers, like [playSelectedHand].
  Future<void> playCustomPrompt(
    String rawText, {
    AgentConfig? resolvedAgent,
    bool steer = false,
  }) async {
    final trimmed = rawText.trim();
    if (trimmed.isEmpty) return;
    if ((trimmed == '/help' || trimmed == '/new') &&
        state.selectedAgentId != 'local') {
      final session = ref
          .read(terminalProvider)
          .sessions
          .firstWhere((s) => s.id == workspace.id);
      if (!session.agentCommands.contains(trimmed.substring(1))) {
        ref
            .read(terminalProvider.notifier)
            .handleLocalCommand(trimmed, workspace.id);
        return;
      }
    }
    await _dispatch(
      QueuedPlay(
        branch: _checkout,
        id: 'play_${DateTime.now().microsecondsSinceEpoch}',
        text: trimmed,
        jokers: state.activeJokers,
        agent: resolvedAgent,
        agentId: state.selectedAgentId,
      ),
      steer: steer,
    );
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
    state = state.copyWith(queuePaused: state.queue.isNotEmpty);
    await _interrupt();
  }

  Future<void> _steer(QueuedPlay play) async {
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
        state = state.copyWith(isExecuting: false);
        _afterTurn(play, since: since, ok: ok, turn: turn);
        if (!ok && state.queue.isNotEmpty) {
          state = state.copyWith(queuePaused: true);
        } else {
          _playNextQueued();
        }
      }
    }
  }

  void _noticeHabits(QueuedPlay play) {
    final found = Dealer.habitsIn(play.spokenText);
    if (found.isEmpty) return;
    final habits = {..._progress.habits};
    for (final id in found) {
      habits.update(id, (n) => n + 1, ifAbsent: () => 1);
    }
    final progress = _progress.copyWith(habits: habits);
    state = state.copyWith(progress: progress);
    ref.read(tableProgressProvider.notifier).replace(progress);
  }

  /// Deals loot from what the agent did, ticks the goal, and maybe offers a
  /// Joker.
  void _afterTurn(
    QueuedPlay play, {
    required int since,
    required bool ok,
    required int turn,
  }) {
    // A sample run is isolated from the project's goals and saved hands.
    if (play.id.startsWith('checkout_')) return;
    final report = _reportSince(since);
    if ((report.askedQuestion || report.checkFailed) &&
        state.queue.isNotEmpty) {
      state = state.copyWith(queuePaused: true);
    }
    final demo = play.agentId == 'demo';
    if (!demo && ok && report.passedCommands.contains(state.failure?.command)) {
      state = state.copyWith(clearFailure: true);
    }

    if (ok) {
      if (!demo &&
          play.cards.isNotEmpty &&
          !report.askedQuestion &&
          !report.checkFailed) {
        final dir = _workingDirectory;
        final saved = _progress.savedHands.entries
            .where((e) => listEquals(e.value, play.cards))
            .firstOrNull;
        final remember =
            dir != null &&
            saved != null &&
            _progress.recentHands[dir] != saved.key;
        if (remember || report.verified) {
          ref
              .read(tableProgressProvider.notifier)
              .replace(
                _progress.copyWith(
                  verifiedHands:
                      _progress.verifiedHands + (report.verified ? 1 : 0),
                  recentHands: remember
                      ? {..._progress.recentHands, dir: saved.key}
                      : null,
                ),
              );
        }
      }
      if (play.agentId == state.selectedAgentId) {
        _loot = Dealer.lootCards(
          report,
          demo ? const RepoSnapshot() : state.repoSnapshot,
          lastPrompt: play.text ?? play.cards.map((c) => c.prompt).join('\n\n'),
          turn: turn,
        );
      }
    }
    _dealLive();
    if (demo) return;
    if (state.goal case final goal?) {
      _setGoal(GoalEngine.checkTurn(goal, report, ok: ok));
    }
    _maybeOfferJoker();
    _continueGoal(report, ok: ok);
    if (!ok || !state.repoSnapshot.isGitRepo) refreshRepoRadar();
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

  Future<bool> _runHand(
    QueuedPlay play, {
    required bool steered,
    required bool Function() current,
  }) async {
    final handStart = _historyLength;
    final activeJokers = play.jokers;
    final combo = ComboDetector.evaluate(play.cards);
    final stepsToRun = combo.steps;

    state = state.copyWith(
      isExecuting: true,
      playedSteps: [
        for (final c in stepsToRun)
          PlayedCardStep(card: c, status: CardExecutionStatus.pending),
      ],
      playedContextCards: combo.contextCards,
      lastComboName: combo.name,
      lastComboMultiplier: combo.baseMultiplier,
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
        _keepUnsent(
          i == 0
              ? play
              : QueuedPlay(
                  id: play.id,
                  branch: play.branch,
                  cards: [...combo.contextCards, ...stepsToRun.skip(i)],
                  jokers: play.jokers,
                  note: play.note,
                  agent: play.agent,
                  agentId: play.agentId,
                  savedAgentName: play.savedAgentName,
                ),
        );
        await refreshRepoRadar();
        return false;
      }
      if (!current()) return false;
      final stepCard = stepsToRun[i];
      final stopwatch = Stopwatch()..start();
      _updateStep(
        i,
        (s) => s.copyWith(
          status: CardExecutionStatus.running,
          resultBadge: 'RUNNING',
        ),
      );

      final compiledPrompt = combo.request(
        stepCard,
        activeJokers,
        note: play.note,
        shell: shell,
      );

      final displayParts = <String>[
        if (steered && i == 0) 'Steer',
        stepCard.title,
        if (combo.contextCards.isNotEmpty && stepCard.role != CardRole.context)
          'with ${combo.contextCards.map((c) => c.title).join(', ')}',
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
        // Only the final request can earn the planned combination.
        hand: PlayedHand(
          name: combo.name,
          card: stepCard.title,
          demo: play.agentId == 'demo',
          mult: i == stepsToRun.length - 1 ? combo.baseMultiplier : 1,
        ),
      );
      stopwatch.stop();
      if (!current()) return false;
      final report = _reportSince(stepStart);
      final passed = ok && !report.checkFailed;
      final secs = (stopwatch.elapsedMilliseconds / 1000).toStringAsFixed(1);
      _updateStep(
        i,
        (s) => s.copyWith(
          status: passed
              ? CardExecutionStatus.completed
              : CardExecutionStatus.failed,
          elapsed: stopwatch.elapsed,
          resultBadge: passed ? '${secs}s' : 'FAIL',
        ),
      );
      if (!ok) return false;
      if (i + 1 < stepsToRun.length && !shell) {
        if (report.askedQuestion || report.checkFailed) {
          final remaining = QueuedPlay(
            id: play.id,
            branch: play.branch,
            savedAgentName: play.savedAgentName,
            cards: [...combo.contextCards, ...stepsToRun.skip(i + 1)],
            jokers: play.jokers,
            note: play.note,
            agent: play.agent,
            agentId: play.agentId,
          );
          state = state.copyWith(
            queue: [remaining, ...state.queue],
            queuePaused: true,
            playedSteps: state.playedSteps.take(i + 1).toList(),
          );
          return true;
        }
      }
    }

    state = state.copyWith(handsPlayed: state.handsPlayed + 1);
    final result = _reportSince(handStart);
    if (play.agentId != 'demo' &&
        !result.checkFailed &&
        !result.askedQuestion) {
      _discoverCombo(combo.name);
    }
    return true;
  }

  void _discoverCombo(String name) {
    if (!ComboDetector.allNames.contains(name)) return;
    if (_progress.combos.contains(name)) return;
    final progress = _progress.copyWith(combos: {..._progress.combos, name});
    state = state.copyWith(
      progress: progress,
      moment: _moment(
        MomentKind.combo,
        name,
        '${progress.combos.length} of ${ComboDetector.allNames.length} '
        'hands found',
      ),
    );
    ref.read(tableProgressProvider.notifier).replace(progress);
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
      rank: CardRank.ace,
      title: switch (play.displayText ?? trimmed) {
        final t when t.length > 18 => '${t.substring(0, 18)}…',
        final t => t,
      },
      subtitle: 'Wildcard prompt',
      prompt: trimmed,
      emoji: '🃏',
      iconId: 'wand',
      role: CardRole.action,
      isFoil: true,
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
      playedContextCards: const [],
      lastComboName: 'Wildcard Play',
      lastComboMultiplier: 1.0,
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
          : ComboDetector.compileStepPrompt(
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
    state = state.copyWith(handsPlayed: state.handsPlayed + 1);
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

final sessionTableProvider = NotifierProvider.autoDispose
    .family<CardTableNotifier, CardTableState, SessionWorkspace>(
      CardTableNotifier.new,
    );

final cardTableProvider = Provider(
  (ref) => ref.watch(sessionTableProvider(ref.watch(activeWorkspaceProvider))),
);
final cardTableControllerProvider = Provider(
  (ref) => ref.watch(
    sessionTableProvider(ref.watch(activeWorkspaceProvider)).notifier,
  ),
);
