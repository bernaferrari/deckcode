import 'check_command.dart' show checkKey;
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

part 'play_queue.dart';
part 'table_goals.dart';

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

/// A short notice shown over the table.
enum MomentKind { goalCleared, ruleOn }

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

/// A Joker the table is offering, and why.
class JokerOffer {
  final JokerCard joker;
  final String reason;

  const JokerOffer(this.joker, this.reason);
}

/// Everything the table shows for one session.
class CardTableState {
  final String activeDeckId;
  final List<PromptCard> hand;
  final List<String> selectedCardIds;

  /// What sits in each play slot, left to right; gaps are null. Selected
  /// cards play in this order.
  final List<String?> slotIds;
  final List<JokerCard> jokers;
  final List<PlayedCardStep> playedSteps;
  final bool isExecuting;
  final String selectedAgentId; // 'demo', 'local', or AgentConfig.id
  final RepoSnapshot repoSnapshot;
  final List<QueuedPlay> queue;

  /// The steps of the current workflow that have not finished.
  final QueuedPlay? running;

  /// Stopping a turn holds the queue until the user resumes it.
  final bool queuePaused;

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
    this.isExecuting = false,
    this.selectedAgentId = 'demo',
    this.repoSnapshot = const RepoSnapshot(),
    this.queue = const [],
    this.queuePaused = false,
    this.running,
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

  List<JokerCard> get activeJokers => jokers.where((j) => j.isActive).toList();

  WorkflowPlan get plan => WorkflowPlan.of(selectedCards);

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
    bool? isExecuting,
    String? selectedAgentId,
    RepoSnapshot? repoSnapshot,
    List<QueuedPlay>? queue,
    bool? queuePaused,
    QueuedPlay? running,
    bool clearRunning = false,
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
    final nextProgress = progress ?? this.progress;
    return CardTableState(
      activeDeckId: activeDeckId ?? this.activeDeckId,
      hand: hand ?? this.hand,
      selectedCardIds: slots.whereType<String>().toList(),
      slotIds: slots,
      jokers: jokers ?? this.jokers,
      playedSteps: clearPlayed ? const [] : (playedSteps ?? this.playedSteps),
      isExecuting: isExecuting ?? this.isExecuting,
      selectedAgentId: selectedAgentId ?? this.selectedAgentId,
      repoSnapshot: repoSnapshot ?? this.repoSnapshot,
      queue: queue ?? this.queue,
      running: clearRunning ? null : (running ?? this.running),
      queuePaused:
          (queue ?? this.queue).isNotEmpty && (queuePaused ?? this.queuePaused),
      goalRun: clearGoalRun ? null : (goalRun ?? this.goalRun),
      freshCardIds: freshCardIds ?? this.freshCardIds,
      goal: clearGoal ? null : goal ?? this.goal,
      moment: clearMoment ? null : (moment ?? this.moment),
      jokerOffer: clearOffer ? null : (jokerOffer ?? this.jokerOffer),
      progress: nextProgress,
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

class CardTableNotifier extends Notifier<CardTableState>
    with _PlayQueue, _TableGoals {
  @override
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

  @override
  bool get _open => ref.mounted && workspace.isOpen(ref.read(terminalProvider));

  @override
  TableProgress get _progress => ref.read(tableProgressProvider);

  int _momentId = 0;

  /// Follow-ups dealt from the last turn; they stay until the next one.
  List<PromptCard> _loot = const [];

  /// Suggestions put away or already sent. One comes back if what it says
  /// changes.
  final _dismissed = <String>{};

  /// Cards brought in from the full deck, a saved workflow or the terminal.
  List<PromptCard> _added = const [];

  /// Deck cards put away until the cards are reset.
  final _away = <String>{};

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
              old.running != next.running ||
              old.isExecuting != next.isExecuting)) {
        ref
            .read(terminalProvider.notifier)
            .setWorkspaceActivity(
              workspace.id,
              pending: PendingWork(
                slots: next.slotCards,
                queue: next.queue,
                running: next.running,
              ),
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
          _layOut();
        }
      },
    );
    ref.listen(tableProgressProvider, (previous, progress) {
      state = state.copyWith(progress: progress, jokers: _jokersFor(progress));
      if (previous?.pins != progress.pins && progress.pins.isNotEmpty) {
        _layOut();
      }
    });
    Future.microtask(reload);
    final session = ref
        .read(terminalProvider)
        .sessions
        .where((s) => s.id == workspace.id)
        .firstOrNull;
    final pending = session?.pending ?? const PendingWork();
    final staged = pending.slots.whereType<PromptCard>().toList();
    final ids = staged.map((c) => c.id).toSet();
    _added = staged;
    return CardTableState(
      activeDeckId: initialDeck.id,
      hand: [
        ...staged,
        ...deckOrder(initialDeck).where((c) => !ids.contains(c.id)),
      ].take(Dealer.handSize).toList(),
      jokers: _jokersFor(const TableProgress()),
      selectedAgentId: session?.selectedAgentId ?? 'demo',
    ).copyWith(
      slotIds: staged.isEmpty ? null : pending.slots.map((c) => c?.id).toList(),
      queue: pending.queue,
      queuePaused: pending.queue.isNotEmpty,
    );
  }

  @override
  String? get _workingDirectory => workspace.directory;

  /// Reads saved progress, the skills on disk, the project's rules file,
  /// and the repo, then lays out the cards.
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
    if (state.jokerOffer != null || !_progress.suggestRules) return;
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
        MomentKind.ruleOn,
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

  @override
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

  @override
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
    state = state.copyWith(repoSnapshot: snapshot);
    _layOut();
    _setGoal(goal);
  }

  /// Says what Git Diff and Git Status would attach right now.
  PromptCard _describe(PromptCard card) {
    final repo = state.repoSnapshot;
    return switch (card.id) {
      'clubs_diff' => card.copyWith(
        subtitle: switch (repo.unstagedStat) {
          final stat? when stat.isNotEmpty => stat.split(',').first,
          _ when repo.stagedFileCount > 0 => 'Only staged · use Staged Diff',
          _ => 'Attach unstaged diff',
        },
      ),
      'clubs_status' => card.copyWith(
        subtitle: repo.hasChanges
            ? '${repo.changedFileCount} changed'
            : 'Attach modified files',
      ),
      _ => card,
    };
  }

  /// Up to three suggestions from the repository and the last turn.
  List<PromptCard> _suggestions() {
    final repoCards = Dealer.repoCards(
      state.repoSnapshot,
      failure: state.failure,
    ).where((c) => !_dismissed.contains(_dismissKey(c)));
    bool urgent(PromptCard c) =>
        c.id == 'repo_fail' || c.id == 'repo_conflicts';
    final hasReview = _loot.any((c) => c.id.startsWith('loot_review_'));
    final live = <PromptCard>[];
    for (final c in [
      ...repoCards.where(urgent),
      ..._loot,
      ...repoCards.where(
        (c) => !urgent(c) && (!hasReview || c.id != 'repo_review'),
      ),
    ]) {
      if (live.length >= Dealer.maxLiveCards) break;
      if (live.every((l) => l.id != c.id)) live.add(c);
    }
    return live;
  }

  /// Lays the cards out: suggestions first, then pinned and added cards,
  /// then the starter deck in its own order. The same project state always
  /// gives the same cards in the same places.
  void _layOut() {
    final before = {for (final c in state.hand) c.id: c};
    final selected = state.selectedCardIds.toSet();
    final pins = state.progress.pins;
    final builtIn = {for (final c in fullDeck) c.id: c};
    final hand = <String, PromptCard>{};
    // A refresh must never rewrite a prompt already on the table.
    void add(PromptCard card) => hand.putIfAbsent(
      card.id,
      () => selected.contains(card.id)
          ? before[card.id] ?? card
          : _describe(card),
    );

    // What must stay in reach whatever else there is room for.
    final kept = {...selected, ...pins, ..._added.map((c) => c.id)};
    for (final card in _suggestions()) {
      if (selected.contains(card.id) ||
          {...kept, ...hand.keys}.length < Dealer.maxHandSize) {
        add(card);
      }
    }
    for (final card in state.hand) {
      if (_isLive(card) && selected.contains(card.id)) add(card);
    }
    for (final id in pins) {
      if (builtIn[id] case final card?) add(card);
    }
    _added.forEach(add);
    // Leave room for selected deck cards, then fill up in deck order.
    var room = Dealer.handSize - {...hand.keys, ...selected}.length;
    for (final card in deckOrder(state.activeDeck)) {
      if (hand.containsKey(card.id)) continue;
      if (selected.contains(card.id)) {
        add(card);
      } else if (room > 0 && !_away.contains(card.id)) {
        add(card);
        room--;
      }
    }

    final cards = hand.values.toList();
    final same =
        cards.length == state.hand.length &&
        cards.indexed.every((e) {
          final old = state.hand[e.$1];
          return old.id == e.$2.id &&
              old.subtitle == e.$2.subtitle &&
              old.prompt == e.$2.prompt;
        });
    if (same) return;
    state = state.copyWith(
      hand: cards,
      freshCardIds: {
        ...state.freshCardIds.where(hand.containsKey),
        for (final c in cards)
          if (!before.containsKey(c.id) && _isLive(c)) c.id,
      },
    );
  }

  bool _isLive(PromptCard c) =>
      c.source == CardSource.repo || c.source == CardSource.loot;

  void togglePin(String id) {
    if (!fullDeck.any((c) => c.id == id)) return;
    final pins = {..._progress.pins};
    if (!pins.remove(id)) {
      if (pins.length >= 2) return;
      pins.add(id);
      _away.remove(id);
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

  /// Puts [cards] in the slots in order, and the ones they replace back.
  void _stage(List<PromptCard> cards) {
    final ids = cards.map((c) => c.id).toSet();
    _away.removeAll(ids);
    state = state.copyWith(
      hand: [...cards, ...state.hand.where((c) => !ids.contains(c.id))],
      slotIds: [
        ...ids,
        ...List<String?>.filled(maxSelectable - ids.length, null),
      ],
    );
    _keepAdded(cards.where((c) => !_isLive(c)));
    _layOut();
  }

  /// Remembers cards from outside the starter deck, newest first, dropping
  /// the oldest unselected ones once the hand is full.
  void _keepAdded(Iterable<PromptCard> cards) {
    final ids = cards.map((c) => c.id).toSet();
    final selected = state.selectedCardIds.toSet();
    final next = [...cards, ..._added.where((c) => !ids.contains(c.id))];
    while ({
          ...selected,
          ...state.progress.pins,
          ...next.map((c) => c.id),
        }.length >
        Dealer.maxHandSize) {
      final out = next.lastIndexWhere(
        (c) =>
            !selected.contains(c.id) &&
            !ids.contains(c.id) &&
            !state.progress.pins.contains(c.id),
      );
      if (out < 0) break;
      next.removeAt(out);
    }
    _added = next;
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
    _away.clear();
    state = state.copyWith(activeDeckId: deck.id, selectedCardIds: const []);
    _layOut();
  }

  /// Brings back every card that was put away and drops the added ones.
  void resetCards() {
    final selected = state.selectedCardIds.toSet();
    _away.clear();
    _dismissed.clear();
    _added = _added.where((c) => selected.contains(c.id)).toList();
    _layOut();
  }

  /// Every card that could be pulled into the hand: the deck, then skills.
  List<PromptCard> get catalog => [
    ..._progress.forged.values,
    ...fullDeck,
    for (final s in _skills) Dealer.skillCard(s),
  ];

  /// Adds any card from the full deck to the ones in reach.
  void pullCard(PromptCard card) {
    if (state.hand.any((c) => c.id == card.id)) {
      markSeen(card.id);
      return;
    }
    _away.remove(card.id);
    if (_isLive(card)) {
      state = state.copyWith(hand: [card, ...state.hand]);
    } else {
      _keepAdded([card]);
      _layOut();
    }
    state = state.copyWith(freshCardIds: {...state.freshCardIds, card.id});
  }

  /// Takes a card out of reach until the cards are reset. It stays in the
  /// full deck.
  bool putAway(String cardId) {
    if (state.progress.pins.contains(cardId)) return false;
    final card = state.hand.where((c) => c.id == cardId).firstOrNull;
    if (card == null) return false;
    if (_isLive(card)) {
      _dismissed.add(_dismissKey(card));
      _loot = _loot.where((c) => c.id != cardId).toList();
    }
    _away.add(cardId);
    _added = _added.where((c) => c.id != cardId).toList();
    state = state.copyWith(
      slotIds: [for (final id in state.slotIds) id == cardId ? null : id],
    );
    _layOut();
    return true;
  }

  void markSeen(String cardId) {
    if (!state.freshCardIds.contains(cardId)) return;
    state = state.copyWith(
      freshCardIds: {...state.freshCardIds}..remove(cardId),
    );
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

  static final checkoutCards = [
    for (final id in ['clubs_diff', 'spades_fix', 'diamonds_tests'])
      fullDeck.firstWhere((card) => card.id == id),
  ];

  @override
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
    // Cards go back where they were, ready to run again. Suggestions that
    // were sent, and cards only a saved workflow brought in, are done.
    final sent = selected.map((c) => c.id).toSet();
    _loot = _loot.where((c) => !sent.contains(c.id)).toList();
    _added = [
      for (final c in _added)
        if (!sent.contains(c.id) || c.source != CardSource.deck) c,
    ];
    _dismissed.addAll(
      selected.where((c) => c.source == CardSource.repo).map(_dismissKey),
    );
    state = state.copyWith(selectedCardIds: const []);
    _layOut();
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

  @override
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

  /// Suggests follow-ups to what the agent did, ticks the goal, and may
  /// offer a house rule.
  @override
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
    if (state.failure case final failure?
        when !demo &&
            ok &&
            report.passedCommands.contains(checkKey(failure.command))) {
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
    _layOut();
    if (demo) return;
    if (state.goal case final goal?) {
      _setGoal(
        GoalEngine.checkTurn(
          goal,
          report,
          ok: ok,
          changedFiles: state.repoSnapshot.changedFiles,
        ),
      );
    }
    _maybeOfferJoker();
    _continueGoal(report, ok: ok);
    if (!ok || !state.repoSnapshot.isGitRepo) refreshRepoRadar();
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
