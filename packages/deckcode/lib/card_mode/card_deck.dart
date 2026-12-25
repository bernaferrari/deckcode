import 'turn_report.dart' show reviewInstruction;

/// Card suits representing distinct developer prompt archetypes
enum CardSuit {
  spades, // Code tasks (fix, refactor, optimize, architect)
  hearts, // Craft & Design (UI polish, docs, naming, feature spec)
  diamonds, // Analysis & Verify (bugs, security, review, tests)
  clubs, // Context (git diff, git status, files, folder)
  special, // Reactive / Meta actions (repeat, follow-up, custom)
}

/// Functional role of a card when compiling a multi-card hand
enum CardRole {
  context, // Attaches files/git state to every action in the hand
  action, // Primary coding / craft step executed sequentially
  verify, // Review / test / security verification step
  reactive, // Dynamically spawned from the last turn or repo state
}

/// Card type for different behaviors
enum CardType {
  static, // Pre-defined deck cards
  suggested, // Context-reactive follow-up cards
  repeat, // "Do it again" variants
  custom, // User-forged cards
  meta, // Queue control / meta actions
}

/// Where a card came from, printed on its face.
enum CardSource {
  deck, // The starter deck
  repo, // Dealt from what the repository looks like right now
  loot, // Dealt from what the agent just did
  skill, // An agent skill found on disk
  forged, // Made by the user
}

/// Variation for repeat cards
enum RepeatVariation {
  same, // Exact same prompt
  deeper, // Go deeper on this
  different, // Try different approach
  critique, // Critique previous response
}

extension CardSuitX on CardSuit {
  String get symbol {
    switch (this) {
      case CardSuit.spades:
        return '♠';
      case CardSuit.hearts:
        return '♥';
      case CardSuit.diamonds:
        return '♦';
      case CardSuit.clubs:
        return '♣';
      case CardSuit.special:
        return '★';
    }
  }

  String get name {
    switch (this) {
      case CardSuit.spades:
        return 'Code';
      case CardSuit.hearts:
        return 'Craft';
      case CardSuit.diamonds:
        return 'Verify';
      case CardSuit.clubs:
        return 'Context';
      case CardSuit.special:
        return 'Reactive';
    }
  }

  bool get isRed => this == CardSuit.hearts || this == CardSuit.diamonds;
  bool get isSpecial => this == CardSuit.special;
}

extension CardRoleX on CardRole {
  String get label {
    switch (this) {
      case CardRole.context:
        return 'CONTEXT';
      case CardRole.action:
        return 'ACTION';
      case CardRole.verify:
        return 'VERIFY';
      case CardRole.reactive:
        return 'LIVE';
    }
  }
}

/// A prompt card in the deck
class PromptCard {
  final String id;
  final CardSuit suit;
  final String title;
  final String subtitle;
  final String prompt;
  final String emoji;
  final String iconId;
  final CardRole role;
  final CardType type;
  final int repeatCount;
  final RepeatVariation? variation;
  final String? reason;
  final CardSource source;

  const PromptCard({
    required this.id,
    required this.suit,
    required this.title,
    required this.prompt,
    required this.emoji,
    this.subtitle = '',
    this.iconId = 'sparkle',
    this.role = CardRole.action,
    this.type = CardType.static,
    this.repeatCount = 1,
    this.variation,
    this.reason,
    this.source = CardSource.deck,
  });

  /// Create a repeat card based on a previous prompt
  factory PromptCard.repeat({
    required String lastPrompt,
    RepeatVariation variation = RepeatVariation.same,
    int repeatCount = 1,
  }) {
    final (title, subtitle, emoji, iconId, suffix) = switch (variation) {
      RepeatVariation.same => (
        'Run Again',
        'Re-run last move',
        '🔄',
        'repeat',
        '',
      ),
      RepeatVariation.deeper => (
        'Go Deeper',
        'Expand edge cases',
        '🔍',
        'magnifying_glass',
        '\n\nGo deeper on this. Unpack edge cases and concrete details.',
      ),
      RepeatVariation.different => (
        'Alt Approach',
        'Rethink strategy',
        '🔀',
        'shuffle',
        '\n\nTry a fundamentally different, simpler approach to this problem.',
      ),
      RepeatVariation.critique => (
        'Self-Critique',
        'Challenge last output',
        '🤔',
        'scales',
        '\n\nCritique your previous response ruthlessly. What could break or be cleaner?',
      ),
    };

    return PromptCard(
      id: 'repeat_${variation.name}_${DateTime.now().millisecondsSinceEpoch}',
      suit: CardSuit.special,
      title: repeatCount > 1 ? '$title ×$repeatCount' : title,
      subtitle: subtitle,
      prompt: '$lastPrompt$suffix',
      emoji: emoji,
      iconId: iconId,
      role: CardRole.reactive,
      type: CardType.repeat,
      repeatCount: repeatCount,
      variation: variation,
      source: CardSource.loot,
    );
  }

  /// Create a custom user-forged card
  factory PromptCard.custom({
    required String title,
    required String prompt,
    required String emoji,
    String subtitle = 'Custom move',
    String iconId = 'wand',
    CardSuit suit = CardSuit.hearts,
    CardRole? role,
  }) {
    final inferredRole =
        role ??
        switch (suit) {
          CardSuit.clubs => CardRole.context,
          CardSuit.diamonds => CardRole.verify,
          CardSuit.special => CardRole.reactive,
          _ => CardRole.action,
        };

    return PromptCard(
      id: 'custom_${DateTime.now().microsecondsSinceEpoch}',
      suit: suit,
      title: title,
      subtitle: subtitle,
      prompt: prompt,
      emoji: emoji,
      iconId: iconId,
      role: inferredRole,
      type: CardType.custom,
      source: CardSource.forged,
    );
  }

  PromptCard copyWith({
    String? id,
    CardSuit? suit,
    String? title,
    String? subtitle,
    String? prompt,
    String? emoji,
    String? iconId,
    CardRole? role,
    CardType? type,
    int? repeatCount,
    RepeatVariation? variation,
    String? reason,
    CardSource? source,
  }) {
    return PromptCard(
      id: id ?? this.id,
      suit: suit ?? this.suit,
      title: title ?? this.title,
      subtitle: subtitle ?? this.subtitle,
      prompt: prompt ?? this.prompt,
      emoji: emoji ?? this.emoji,
      iconId: iconId ?? this.iconId,
      role: role ?? this.role,
      type: type ?? this.type,
      repeatCount: repeatCount ?? this.repeatCount,
      variation: variation ?? this.variation,
      reason: reason ?? this.reason,
      source: source ?? this.source,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) || other is PromptCard && other.id == id;

  @override
  int get hashCode => id.hashCode;
}

/// A house rule: a standing instruction added to every request while on.
class JokerCard {
  final String id;
  final String name;
  final String tagline;
  final String rulePrompt;
  final String iconId;
  final int accentColorValue;
  final bool isActive;

  const JokerCard({
    required this.id,
    required this.name,
    required this.tagline,
    required this.rulePrompt,
    required this.iconId,
    required this.accentColorValue,
    this.isActive = false,
  });

  JokerCard copyWith({bool? isActive}) {
    return JokerCard(
      id: id,
      name: name,
      tagline: tagline,
      rulePrompt: rulePrompt,
      iconId: iconId,
      accentColorValue: accentColorValue,
      isActive: isActive ?? this.isActive,
    );
  }
}

/// Default collectible Jokers pinned in the top rail
const List<JokerCard> defaultJokers = [
  JokerCard(
    id: 'joker_tdd',
    name: 'Strict TDD',
    tagline: 'Failing test before any implementation',
    rulePrompt:
        'Follow strict TDD: write or update a failing test first, then implement the smallest change to pass it.',
    iconId: 'flask',
    accentColorValue: 0xFFF59E0B,
    isActive: true,
  ),
  JokerCard(
    id: 'joker_min_diff',
    name: 'Minimal Diff',
    tagline: 'Smallest patch, zero drive-by edits',
    rulePrompt:
        'Keep the diff strictly minimal. Do not refactor unrelated code or reformat untouched files.',
    iconId: 'scissors',
    accentColorValue: 0xFF10B981,
    isActive: true,
  ),
  JokerCard(
    id: 'joker_staff_rigor',
    name: 'Staff Rigor',
    tagline: 'Call out edge cases & tradeoffs',
    rulePrompt:
        'Think like a staff engineer: explicitly call out edge cases, failure modes, and architectural tradeoffs.',
    iconId: 'crown',
    accentColorValue: 0xFFA855F7,
    isActive: false,
  ),
  JokerCard(
    id: 'joker_zero_deps',
    name: 'Zero New Deps',
    tagline: 'Use only existing packages & stdlib',
    rulePrompt:
        'Do not add new third-party dependencies. Solve the problem cleanly using existing packages and standard libraries.',
    iconId: 'shield_check',
    accentColorValue: 0xFF3B82F6,
    isActive: false,
  ),
  JokerCard(
    id: 'joker_verify',
    name: 'Auto-Verify',
    tagline: 'Run analyzer & tests before finishing',
    rulePrompt:
        'Before concluding, run static analysis and relevant tests and report exact pass/fail evidence.',
    iconId: 'check_circle',
    accentColorValue: 0xFFF43F5E,
    isActive: false,
  ),
];

/// Curated deck preset
class StarterDeck {
  final String id;
  final String name;
  final String subtitle;
  final String iconId;
  final List<String> cardIds;

  const StarterDeck({
    required this.id,
    required this.name,
    required this.subtitle,
    required this.iconId,
    required this.cardIds,
  });
}

/// The full catalog of developer prompt cards
final List<PromptCard> fullDeck = [
  // ♣ CLUBS — Context Cards (fold into Action cards in a combo)
  const PromptCard(
    id: 'clubs_diff',
    suit: CardSuit.clubs,
    title: 'Git Diff',
    subtitle: 'Attach unstaged diff',
    prompt: '@git',
    emoji: '🔀',
    iconId: 'git_diff',
    role: CardRole.context,
  ),
  const PromptCard(
    id: 'clubs_status',
    suit: CardSuit.clubs,
    title: 'Git Status',
    subtitle: 'Attach modified files',
    prompt: '@git:status',
    emoji: '📋',
    iconId: 'git_branch',
    role: CardRole.context,
  ),
  const PromptCard(
    id: 'clubs_staged',
    suit: CardSuit.clubs,
    title: 'Staged Diff',
    subtitle: 'Inspect staged patch',
    prompt: '@git:staged',
    emoji: '📦',
    iconId: 'package',
    role: CardRole.context,
  ),
  const PromptCard(
    id: 'clubs_log',
    suit: CardSuit.clubs,
    title: 'Recent Log',
    subtitle: 'Last 10 commits',
    prompt: '@git:log',
    emoji: '🕒',
    iconId: 'clock_counter',
    role: CardRole.context,
  ),
  const PromptCard(
    id: 'clubs_lib',
    suit: CardSuit.clubs,
    title: 'Lib Tree',
    subtitle: 'Map the source tree',
    prompt: '@folder:lib',
    emoji: '📁',
    iconId: 'folder_open',
    role: CardRole.context,
  ),

  // ♠ SPADES — Code Execution Cards
  const PromptCard(
    id: 'spades_fix',
    suit: CardSuit.spades,
    title: 'Patch Bug',
    subtitle: 'Root-cause & fix',
    prompt:
        'Identify the root cause of any bug in the current changes and apply a clean, minimal fix.',
    emoji: '🔧',
    iconId: 'wrench',
    role: CardRole.action,
  ),
  const PromptCard(
    id: 'spades_refactor',
    suit: CardSuit.spades,
    title: 'Clean Refactor',
    subtitle: 'Simplify cleanly',
    prompt:
        'Refactor this code for clarity and cohesion without changing external behavior.',
    emoji: '♻️',
    iconId: 'arrows_clockwise',
    role: CardRole.action,
  ),
  const PromptCard(
    id: 'spades_perf',
    suit: CardSuit.spades,
    title: 'Optimize Hotpath',
    subtitle: 'Cut rebuilds',
    prompt:
        'Profile and optimize the main performance bottlenecks, allocations, and unnecessary rebuilds.',
    emoji: '⚡',
    iconId: 'lightning',
    role: CardRole.action,
  ),
  const PromptCard(
    id: 'spades_errors',
    suit: CardSuit.spades,
    title: 'Harden Errors',
    subtitle: 'Nulls & guards',
    prompt:
        'Audit error handling, null safety, and failure states. Add clean recovery and boundary checks.',
    emoji: '🛡️',
    iconId: 'shield_warning',
    role: CardRole.action,
  ),
  const PromptCard(
    id: 'spades_arch',
    suit: CardSuit.spades,
    title: 'Extract Module',
    subtitle: 'Split at a clean seam',
    prompt:
        'Identify tightly coupled logic and propose a cleaner module boundary with a small, testable interface.',
    emoji: '🏗️',
    iconId: 'cube',
    role: CardRole.action,
  ),

  // ♦ DIAMONDS — Verify & Analysis Cards
  const PromptCard(
    id: 'diamonds_tests',
    suit: CardSuit.diamonds,
    title: 'Add Tests',
    subtitle: 'Unit & edge cases',
    prompt:
        'Write focused unit tests covering the core behavior and key edge cases, then verify they pass.',
    emoji: '🧪',
    iconId: 'flask',
    role: CardRole.verify,
  ),
  const PromptCard(
    id: 'diamonds_bugs',
    suit: CardSuit.diamonds,
    title: 'Find Bugs',
    subtitle: 'Races & edge cases',
    prompt:
        'Review the code for subtle bugs, race conditions, state desyncs, and unhandled edge cases.',
    emoji: '🐛',
    iconId: 'bug',
    role: CardRole.verify,
  ),
  const PromptCard(
    id: 'diamonds_review',
    suit: CardSuit.diamonds,
    title: 'Staff Review',
    subtitle: 'Line-by-line audit',
    prompt:
        'Review the current changes for correctness, regressions and missing tests. Cite files and lines for each finding.',
    emoji: '🔍',
    iconId: 'magnifying_glass',
    role: CardRole.verify,
  ),
  const PromptCard(
    id: 'diamonds_security',
    suit: CardSuit.diamonds,
    title: 'Security Scan',
    subtitle: 'I/O & secrets',
    prompt:
        'Audit this code for security vulnerabilities: shell injection, path traversal, secret leaks, and unsafe parsing.',
    emoji: '🔒',
    iconId: 'lock_key',
    role: CardRole.verify,
  ),
  const PromptCard(
    id: 'diamonds_memory',
    suit: CardSuit.diamonds,
    title: 'Leak Check',
    subtitle: 'Streams & timers',
    prompt:
        'Check for undisposed controllers, stream subscriptions, timers, or memory leaks.',
    emoji: '🧠',
    iconId: 'cpu',
    role: CardRole.verify,
  ),

  // ♥ HEARTS — Craft, UX & Shipping Cards
  const PromptCard(
    id: 'hearts_ui',
    suit: CardSuit.hearts,
    title: 'Polish UI',
    subtitle: 'Motion & feel',
    prompt:
        'Audit the UI for visual hierarchy, motion timing, spacing consistency, and tactile polish, then refine it.',
    emoji: '🎨',
    iconId: 'sparkle',
    role: CardRole.action,
  ),
  const PromptCard(
    id: 'hearts_pr',
    suit: CardSuit.hearts,
    title: 'Draft PR Note',
    subtitle: 'Summary & checks',
    prompt:
        'Draft a clear, concise pull request summary covering what changed, why, and how it was verified.',
    emoji: '📝',
    iconId: 'git_pull_request',
    role: CardRole.action,
  ),
  const PromptCard(
    id: 'hearts_names',
    suit: CardSuit.hearts,
    title: 'Sharpen Names',
    subtitle: 'Clearer names',
    prompt:
        'Suggest clearer, more idiomatic names for confusing functions, classes, and state fields.',
    emoji: '🏷️',
    iconId: 'tag',
    role: CardRole.action,
  ),
  const PromptCard(
    id: 'hearts_compact',
    suit: CardSuit.hearts,
    title: 'Compact Context',
    subtitle: 'Distill key decisions',
    prompt:
        'Summarize our conversation so far, preserving key decisions and open tasks.',
    emoji: '📦',
    iconId: 'stack',
    role: CardRole.action,
  ),
];

/// Built-in starter decks users can switch in one click
const List<StarterDeck> starterDecks = [
  StarterDeck(
    id: 'ship_safe',
    name: 'Everyday',
    subtitle: 'Balanced context, patching, tests & staff review',
    iconId: 'rocket',
    cardIds: [
      'clubs_diff',
      'spades_fix',
      'diamonds_bugs',
      'diamonds_tests',
      'diamonds_review',
      'spades_refactor',
      'hearts_pr',
    ],
  ),
  StarterDeck(
    id: 'bug_hunt',
    name: 'Bug hunt',
    subtitle: 'Isolate regressions, memory leaks & harden errors',
    iconId: 'bug',
    cardIds: [
      'clubs_diff',
      'clubs_status',
      'diamonds_bugs',
      'spades_fix',
      'diamonds_memory',
      'spades_errors',
      'diamonds_tests',
    ],
  ),
  StarterDeck(
    id: 'pr_rescue',
    name: 'Pull request',
    subtitle: 'Audit staged changes, security scan & draft PR',
    iconId: 'shield_check',
    cardIds: [
      'clubs_staged',
      'clubs_log',
      'diamonds_review',
      'diamonds_security',
      'spades_errors',
      'diamonds_tests',
      'hearts_pr',
    ],
  ),
  StarterDeck(
    id: 'flutter_craft',
    name: 'Flutter',
    subtitle: '120fps polish, rebuild audits, leaks & widget craft',
    iconId: 'sparkle',
    cardIds: [
      'clubs_lib',
      'hearts_ui',
      'spades_perf',
      'diamonds_memory',
      'spades_refactor',
      'diamonds_tests',
      'hearts_names',
    ],
  ),
];

/// What a set of cards sends: shared context, then one request per action.
class WorkflowPlan {
  final List<PromptCard> contextCards;
  final List<PromptCard> actionCards;

  /// Steps of the same workflow that already ran, when it resumes part way.
  final List<PromptCard> finished;

  const WorkflowPlan({
    this.contextCards = const [],
    this.actionCards = const [],
    this.finished = const [],
  });

  factory WorkflowPlan.of(
    List<PromptCard> cards, {
    List<PromptCard> finished = const [],
  }) => WorkflowPlan(
    contextCards: [
      for (final c in cards)
        if (c.role == CardRole.context) c,
    ],
    actionCards: [
      for (final c in cards)
        if (c.role != CardRole.context) c,
    ],
    finished: finished,
  );

  /// Context on its own is still one request: read it and report.
  List<PromptCard> get steps =>
      actionCards.isNotEmpty ? actionCards : contextCards.take(1).toList();

  int get stepCount => steps.length;

  /// The last change has no check after it.
  bool get needsCheck {
    final change = actionCards.lastIndexWhere(changesCode);
    return change >= 0 && !actionCards.skip(change + 1).any(runsChecks);
  }

  /// The steps that ran before [step], oldest first.
  List<PromptCard> before(PromptCard step) => [
    ...finished,
    ...actionCards.takeWhile((c) => c.id != step.id),
  ];

  String request(
    PromptCard step,
    List<JokerCard> rules, {
    String? note,
    bool shell = false,
  }) {
    if (shell) return step.prompt.trim();
    return [
      compileStepPrompt(
        stepCard: step,
        contextCards: contextCards,
        activeJokers: rules,
        previous: before(step),
      ),
      if (note != null && note.trim().isNotEmpty)
        'A note from me: ${note.trim()}',
    ].join('\n\n');
  }
}

/// The card expects the agent to edit files.
bool changesCode(PromptCard card) =>
    card.role != CardRole.context &&
    card.id != 'spades_arch' &&
    (card.suit == CardSuit.spades || card.id == 'hearts_ui');

final _asksForCheck = RegExp(
  r'\b(?:tests?|lint(?:er)?|analy[sz]er?|type-?check)\b',
  caseSensitive: false,
);

/// The card runs something that can pass or fail, rather than reading. A
/// card of your own counts when its prompt asks for a test or analyzer.
bool runsChecks(PromptCard card) =>
    card.role == CardRole.verify &&
    stepPhase(card) == 3 &&
    _asksForCheck.hasMatch(card.prompt);

/// The card looks for problems and reports them.
bool findsProblems(PromptCard card) =>
    card.role == CardRole.verify && !runsChecks(card);

/// Ties a step to the ones before it, so a fix works on what the review
/// found instead of starting a new search.
String? stepHandoff(PromptCard step, List<PromptCard> previous) {
  if (previous.isEmpty) return null;
  final last = previous.last;
  final change = previous.lastWhere(changesCode, orElse: () => last);
  if (changesCode(step)) {
    // Every review since the last change, not only the latest one.
    final reports = previous
        .skip(changesCode(change) ? previous.indexOf(change) + 1 : 0)
        .where(findsProblems)
        .map((c) => '"${c.title}"');
    if (reports.isNotEmpty) {
      return 'This continues the workflow. Work from the problems reported '
          'in ${reports.join(' and ')} above: confirm each one, then fix it. '
          'If there were none, say so and change nothing.';
    }
  }
  if (step.role == CardRole.verify && changesCode(change)) {
    return 'This continues the workflow. Check the changes made in '
        '"${change.title}" above.';
  }
  return 'This continues the workflow. Build on the result of '
      '"${last.title}" above.';
}

/// Where a card naturally falls in a run of work, lowest first: gather
/// context, find what's wrong, change the code, test it, review it, write it
/// up. Picking cards by tap lays them out in this order, so a workflow
/// never reads "Patch Bug, then Find Bugs".
int stepPhase(PromptCard card) {
  const byId = {
    'hearts_compact': 0,
    'diamonds_bugs': 1,
    'diamonds_security': 1,
    'diamonds_memory': 1,
    'diamonds_tests': 3,
    'diamonds_review': 4,
    'repo_auth': 1,
    'repo_api': 1,
    'repo_review': 4,
    'hearts_pr': 5,
  };
  if (byId[card.id] case final phase?) return phase;
  if (card.id.startsWith('loot_review_')) return 4;
  return switch (card.role) {
    CardRole.context => 0,
    CardRole.action || CardRole.reactive => 2,
    CardRole.verify => 3,
  };
}

/// Compile the prompt for one step: shared context, house rules, the
/// handoff from earlier steps, then the card itself.
String compileStepPrompt({
  required PromptCard stepCard,
  required List<PromptCard> contextCards,
  required List<JokerCard> activeJokers,
  List<PromptCard> previous = const [],
}) {
  final parts = <String>[];

  // Context tokens like @git / @folder:lib are parsed by TerminalProvider
  if (contextCards.isNotEmpty) {
    final contextTokens = contextCards
        .map((c) => c.prompt.trim())
        .where((p) => p.isNotEmpty)
        .toSet()
        .join(' ');
    if (contextTokens.isNotEmpty) {
      parts.add(contextTokens);
    }
  }

  if (activeJokers.isNotEmpty) {
    final names = activeJokers.map((j) => j.name).join(', ');
    final rules = activeJokers
        .map((j) => '- ${j.name}: ${j.rulePrompt}')
        .join('\n');
    parts.add('[HOUSE RULES: $names]\nFollow these throughout:\n$rules');
  }

  if (stepCard.role == CardRole.context) {
    if (!contextCards.any((c) => c.prompt.trim() == stepCard.prompt.trim())) {
      parts.add(stepCard.prompt.trim());
    }
    parts.add(
      'Inspect this context and summarize the most important observations and next steps.',
    );
  } else {
    if (stepHandoff(stepCard, previous) case final handoff?) parts.add(handoff);
    parts.add(stepCard.prompt.trim());
    if (stepCard.id == 'diamonds_review' ||
        stepCard.id == 'repo_review' ||
        stepCard.id.startsWith('loot_review_')) {
      parts.add(reviewInstruction);
    }
  }

  return parts.join('\n\n');
}

/// Every built-in card, with [deck]'s own cards first. The order never
/// changes, so the same deck always looks the same.
List<PromptCard> deckOrder(StarterDeck deck) {
  final byId = {for (final c in fullDeck) c.id: c};
  final cards = [for (final id in deck.cardIds) ?byId[id]];
  return [...cards, ...fullDeck.where((c) => !cards.contains(c))];
}
