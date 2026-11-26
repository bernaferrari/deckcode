import 'dart:math';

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

/// Card rank (2-10, J, Q, K, A)
enum CardRank {
  two,
  three,
  four,
  five,
  six,
  seven,
  eight,
  nine,
  ten,
  jack,
  queen,
  king,
  ace,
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

extension CardRankX on CardRank {
  String get symbol {
    switch (this) {
      case CardRank.two:
        return '2';
      case CardRank.three:
        return '3';
      case CardRank.four:
        return '4';
      case CardRank.five:
        return '5';
      case CardRank.six:
        return '6';
      case CardRank.seven:
        return '7';
      case CardRank.eight:
        return '8';
      case CardRank.nine:
        return '9';
      case CardRank.ten:
        return '10';
      case CardRank.jack:
        return 'J';
      case CardRank.queen:
        return 'Q';
      case CardRank.king:
        return 'K';
      case CardRank.ace:
        return 'A';
    }
  }

  int get value => index + 2;
}

/// A prompt card in the deck
class PromptCard {
  final String id;
  final CardSuit suit;
  final CardRank rank;
  final String title;
  final String subtitle;
  final String prompt;
  final String emoji;
  final String iconId;
  final CardRole role;
  final CardType type;
  final int repeatCount;
  final int chips;
  final bool isFoil;
  final RepeatVariation? variation;
  final String? reason;
  final CardSource source;

  const PromptCard({
    required this.id,
    required this.suit,
    required this.rank,
    required this.title,
    required this.prompt,
    required this.emoji,
    this.subtitle = '',
    this.iconId = 'sparkle',
    this.role = CardRole.action,
    this.type = CardType.static,
    this.repeatCount = 1,
    this.chips = 25,
    this.isFoil = false,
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
      rank: CardRank.ace,
      title: repeatCount > 1 ? '$title ×$repeatCount' : title,
      subtitle: subtitle,
      prompt: '$lastPrompt$suffix',
      emoji: emoji,
      iconId: iconId,
      role: CardRole.reactive,
      type: CardType.repeat,
      repeatCount: repeatCount,
      chips: 40,
      isFoil: true,
      variation: variation,
      source: CardSource.loot,
    );
  }

  /// Create a reactive suggested card from turn/repo analysis
  factory PromptCard.suggested({
    required String action,
    required String reason,
    required String prompt,
    String? emoji,
    String iconId = 'lightning',
    CardSuit suit = CardSuit.special,
    CardRole role = CardRole.reactive,
    CardSource source = CardSource.loot,
  }) {
    return PromptCard(
      id: 'suggested_${action}_${DateTime.now().millisecondsSinceEpoch}',
      suit: suit,
      rank: CardRank.king,
      title: action,
      subtitle: reason,
      prompt: prompt,
      emoji: emoji ?? '⚡',
      iconId: iconId,
      role: role,
      type: CardType.suggested,
      chips: 45,
      isFoil: true,
      reason: reason,
      source: source,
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
      id: 'custom_${DateTime.now().millisecondsSinceEpoch}',
      suit: suit,
      rank: CardRank.queen,
      title: title,
      subtitle: subtitle,
      prompt: prompt,
      emoji: emoji,
      iconId: iconId,
      role: inferredRole,
      type: CardType.custom,
      chips: 50,
      isFoil: true,
      source: CardSource.forged,
    );
  }

  PromptCard copyWith({
    String? id,
    CardSuit? suit,
    CardRank? rank,
    String? title,
    String? subtitle,
    String? prompt,
    String? emoji,
    String? iconId,
    CardRole? role,
    CardType? type,
    int? repeatCount,
    int? chips,
    bool? isFoil,
    RepeatVariation? variation,
    String? reason,
    CardSource? source,
  }) {
    return PromptCard(
      id: id ?? this.id,
      suit: suit ?? this.suit,
      rank: rank ?? this.rank,
      title: title ?? this.title,
      subtitle: subtitle ?? this.subtitle,
      prompt: prompt ?? this.prompt,
      emoji: emoji ?? this.emoji,
      iconId: iconId ?? this.iconId,
      role: role ?? this.role,
      type: type ?? this.type,
      repeatCount: repeatCount ?? this.repeatCount,
      chips: chips ?? this.chips,
      isFoil: isFoil ?? this.isFoil,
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

/// Passive modifier card (Balatro Joker) that applies constraints to every played hand
class JokerCard {
  final String id;
  final String name;
  final String badge;
  final String tagline;
  final String rulePrompt;
  final String iconId;
  final int accentColorValue;
  final bool isActive;

  const JokerCard({
    required this.id,
    required this.name,
    required this.badge,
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
      badge: badge,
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
    badge: '×1.5 TDD',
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
    badge: '+SURGICAL',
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
    badge: '×2 AUDIT',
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
    badge: '0 DEPS',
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
    badge: 'VERIFY ✓',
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
    rank: CardRank.ace,
    title: 'Git Diff',
    subtitle: 'Attach unstaged diff',
    prompt: '@git',
    emoji: '🔀',
    iconId: 'git_diff',
    role: CardRole.context,
    chips: 35,
    isFoil: true,
  ),
  const PromptCard(
    id: 'clubs_status',
    suit: CardSuit.clubs,
    rank: CardRank.ten,
    title: 'Git Status',
    subtitle: 'Attach modified files',
    prompt: '@git:status',
    emoji: '📋',
    iconId: 'git_branch',
    role: CardRole.context,
    chips: 20,
  ),
  const PromptCard(
    id: 'clubs_staged',
    suit: CardSuit.clubs,
    rank: CardRank.king,
    title: 'Staged Diff',
    subtitle: 'Inspect staged patch',
    prompt: '@git:staged',
    emoji: '📦',
    iconId: 'package',
    role: CardRole.context,
    chips: 30,
  ),
  const PromptCard(
    id: 'clubs_log',
    suit: CardSuit.clubs,
    rank: CardRank.seven,
    title: 'Recent Log',
    subtitle: 'Last 10 commits',
    prompt: '@git:log',
    emoji: '🕒',
    iconId: 'clock_counter',
    role: CardRole.context,
    chips: 20,
  ),
  const PromptCard(
    id: 'clubs_lib',
    suit: CardSuit.clubs,
    rank: CardRank.queen,
    title: 'Lib Tree',
    subtitle: 'Attach lib/ snapshot',
    prompt: '@folder:lib',
    emoji: '📁',
    iconId: 'folder_open',
    role: CardRole.context,
    chips: 30,
  ),

  // ♠ SPADES — Code Execution Cards
  const PromptCard(
    id: 'spades_fix',
    suit: CardSuit.spades,
    rank: CardRank.ace,
    title: 'Patch Bug',
    subtitle: 'Root-cause & fix',
    prompt:
        'Identify the root cause of any bug in the current changes and apply a clean, minimal fix.',
    emoji: '🔧',
    iconId: 'wrench',
    role: CardRole.action,
    chips: 50,
    isFoil: true,
  ),
  const PromptCard(
    id: 'spades_refactor',
    suit: CardSuit.spades,
    rank: CardRank.jack,
    title: 'Clean Refactor',
    subtitle: 'Simplify cleanly',
    prompt:
        'Refactor this code for clarity and cohesion without changing external behavior.',
    emoji: '♻️',
    iconId: 'arrows_clockwise',
    role: CardRole.action,
    chips: 35,
  ),
  const PromptCard(
    id: 'spades_perf',
    suit: CardSuit.spades,
    rank: CardRank.king,
    title: 'Optimize Hotpath',
    subtitle: 'Cut rebuilds',
    prompt:
        'Profile and optimize the main performance bottlenecks, allocations, and unnecessary rebuilds.',
    emoji: '⚡',
    iconId: 'lightning',
    role: CardRole.action,
    chips: 45,
  ),
  const PromptCard(
    id: 'spades_errors',
    suit: CardSuit.spades,
    rank: CardRank.queen,
    title: 'Harden Errors',
    subtitle: 'Nulls & guards',
    prompt:
        'Audit error handling, null safety, and failure states. Add clean recovery and boundary checks.',
    emoji: '🛡️',
    iconId: 'shield_warning',
    role: CardRole.action,
    chips: 40,
  ),
  const PromptCard(
    id: 'spades_arch',
    suit: CardSuit.spades,
    rank: CardRank.ten,
    title: 'Extract Module',
    subtitle: 'Clean seam',
    prompt:
        'Identify tightly coupled logic and propose a cleaner module boundary with a small, testable interface.',
    emoji: '🏗️',
    iconId: 'cube',
    role: CardRole.action,
    chips: 40,
  ),

  // ♦ DIAMONDS — Verify & Analysis Cards
  const PromptCard(
    id: 'diamonds_tests',
    suit: CardSuit.diamonds,
    rank: CardRank.ace,
    title: 'Add Tests',
    subtitle: 'Unit & edge cases',
    prompt:
        'Write focused unit tests covering the core behavior and key edge cases, then verify they pass.',
    emoji: '🧪',
    iconId: 'flask',
    role: CardRole.verify,
    chips: 50,
    isFoil: true,
  ),
  const PromptCard(
    id: 'diamonds_bugs',
    suit: CardSuit.diamonds,
    rank: CardRank.king,
    title: 'Find Bugs',
    subtitle: 'Hunt races & edge',
    prompt:
        'Review the code for subtle bugs, race conditions, state desyncs, and unhandled edge cases.',
    emoji: '🐛',
    iconId: 'bug',
    role: CardRole.verify,
    chips: 45,
  ),
  const PromptCard(
    id: 'diamonds_review',
    suit: CardSuit.diamonds,
    rank: CardRank.queen,
    title: 'Staff Review',
    subtitle: 'Line-by-line audit',
    prompt: '/review',
    emoji: '🔍',
    iconId: 'magnifying_glass',
    role: CardRole.verify,
    chips: 40,
  ),
  const PromptCard(
    id: 'diamonds_security',
    suit: CardSuit.diamonds,
    rank: CardRank.jack,
    title: 'Security Scan',
    subtitle: 'I/O & secrets',
    prompt:
        'Audit this code for security vulnerabilities: shell injection, path traversal, secret leaks, and unsafe parsing.',
    emoji: '🔒',
    iconId: 'lock_key',
    role: CardRole.verify,
    chips: 45,
  ),
  const PromptCard(
    id: 'diamonds_memory',
    suit: CardSuit.diamonds,
    rank: CardRank.nine,
    title: 'Leak Check',
    subtitle: 'Streams & timers',
    prompt:
        'Check for undisposed controllers, stream subscriptions, timers, or memory leaks.',
    emoji: '🧠',
    iconId: 'cpu',
    role: CardRole.verify,
    chips: 35,
  ),

  // ♥ HEARTS — Craft, UX & Shipping Cards
  const PromptCard(
    id: 'hearts_ui',
    suit: CardSuit.hearts,
    rank: CardRank.ace,
    title: 'Polish UI',
    subtitle: 'Motion & feel',
    prompt:
        'Audit the UI for visual hierarchy, motion timing, spacing consistency, and tactile polish, then refine it.',
    emoji: '🎨',
    iconId: 'sparkle',
    role: CardRole.action,
    chips: 45,
    isFoil: true,
  ),
  const PromptCard(
    id: 'hearts_pr',
    suit: CardSuit.hearts,
    rank: CardRank.king,
    title: 'Draft PR Note',
    subtitle: 'Summary & checks',
    prompt:
        'Draft a clear, concise pull request summary covering what changed, why, and how it was verified.',
    emoji: '📝',
    iconId: 'git_pull_request',
    role: CardRole.action,
    chips: 30,
  ),
  const PromptCard(
    id: 'hearts_names',
    suit: CardSuit.hearts,
    rank: CardRank.eight,
    title: 'Sharpen Names',
    subtitle: 'Cleaner APIs & symbols',
    prompt:
        'Suggest clearer, more idiomatic names for confusing functions, classes, and state fields.',
    emoji: '🏷️',
    iconId: 'tag',
    role: CardRole.action,
    chips: 25,
  ),
  const PromptCard(
    id: 'hearts_compact',
    suit: CardSuit.hearts,
    rank: CardRank.ten,
    title: 'Compact Context',
    subtitle: 'Distill key decisions',
    prompt: '/compact',
    emoji: '📦',
    iconId: 'stack',
    role: CardRole.action,
    chips: 25,
  ),
];

/// Built-in starter decks users can switch in one click
const List<StarterDeck> starterDecks = [
  StarterDeck(
    id: 'ship_safe',
    name: 'Ship-Safe Deck',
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
    name: 'Bug Hunt Deck',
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
    name: 'PR Rescue Deck',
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
    name: 'Flutter Craft Deck',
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

/// Result of evaluating a selected hand of cards + active Jokers
class HandCombo {
  final String name;
  final String description;
  final double baseMultiplier;
  final double jokerBonus;
  final int chips;
  final List<PromptCard> contextCards;
  final List<PromptCard> actionCards;

  const HandCombo({
    required this.name,
    required this.description,
    required this.baseMultiplier,
    required this.jokerBonus,
    required this.chips,
    required this.contextCards,
    required this.actionCards,
  });

  double get totalMultiplier => baseMultiplier + jokerBonus;
  int get totalScore => (chips * totalMultiplier).round();
  bool get hasExecutableSteps =>
      actionCards.isNotEmpty || contextCards.isNotEmpty;
  int get stepCount =>
      actionCards.isNotEmpty ? actionCards.length : contextCards.length;

  /// The multiplier as people say it: ×2, ×2.5.
  String get multLabel {
    final m = totalMultiplier;
    return '×${m == m.roundToDouble() ? m.toStringAsFixed(0) : m.toStringAsFixed(1)}';
  }
}

/// A card of [suit] would turn the hand into [combo].
class ComboUpgrade {
  final CardSuit suit;
  final HandCombo combo;

  /// Any card at all would do it, so the suit doesn't matter.
  final bool anySuit;
  const ComboUpgrade({
    required this.suit,
    required this.combo,
    this.anySuit = false,
  });
}

/// Evaluates Balatro-style synergies across selected cards and compiles
/// structured prompts for ACP agents.
/// Where a card naturally falls in a run of work, lowest first: gather
/// context, find what's wrong, change the code, test it, review it, write it
/// up. Picking cards by tap lays them out in this order, so a hand never
/// reads "Patch Bug, then Find Bugs".
int stepPhase(PromptCard card) {
  const byId = {
    'hearts_compact': 0,
    'diamonds_bugs': 1,
    'diamonds_security': 1,
    'diamonds_memory': 1,
    'diamonds_tests': 3,
    'diamonds_review': 4,
    'hearts_pr': 5,
  };
  if (byId[card.id] case final phase?) return phase;
  return switch (card.role) {
    CardRole.context => 0,
    CardRole.action || CardRole.reactive => 2,
    CardRole.verify => 3,
  };
}

class ComboDetector {
  /// Every combo a hand can make, best first.
  static const allNames = [
    'Full House',
    'Safe Ship',
    'Build & Check',
    'Look First',
    'Chain',
    'Double Check',
    'Look Around',
    'Solo',
  ];

  /// What the hands were called before, so hands already found still count.
  static const legacyNames = {
    'Royal Pipeline': 'Full House',
    'Ship-Safe Straight': 'Safe Ship',
    'Verified Strike': 'Build & Check',
    'Grounded Play': 'Look First',
    'Chained Sequence': 'Chain',
    'Double Audit': 'Double Check',
    'Context Snapshot': 'Look Around',
    'High Card': 'Solo',
  };

  /// The one card that would most improve this hand, if any would: the
  /// next thing to reach for.
  static ComboUpgrade? upgrade(
    List<PromptCard> selectedCards,
    List<JokerCard> activeJokers,
  ) {
    if (selectedCards.isEmpty || selectedCards.length >= 4) return null;
    final now = evaluate(selectedCards, activeJokers);
    ComboUpgrade? best;
    final names = <String>{};
    for (final suit in const [
      CardSuit.clubs,
      CardSuit.spades,
      CardSuit.diamonds,
      CardSuit.hearts,
    ]) {
      final sample = fullDeck
          .where((c) => c.suit == suit && c.role != CardRole.reactive)
          .firstOrNull;
      if (sample == null) continue;
      final next = evaluate([...selectedCards, sample], activeJokers);
      names.add(next.name);
      if (next.name == now.name || next.baseMultiplier <= now.baseMultiplier) {
        continue;
      }
      if (best == null || next.baseMultiplier > best.combo.baseMultiplier) {
        best = ComboUpgrade(suit: suit, combo: next);
      }
    }
    if (best != null && names.length == 1) {
      return ComboUpgrade(suit: best.suit, combo: best.combo, anySuit: true);
    }
    return best;
  }

  static HandCombo evaluate(
    List<PromptCard> selectedCards,
    List<JokerCard> activeJokers,
  ) {
    final contextCards = selectedCards
        .where((c) => c.role == CardRole.context)
        .toList();
    final actionCards = selectedCards
        .where((c) => c.role != CardRole.context)
        .toList();

    final hasContext = contextCards.isNotEmpty;
    final hasCode = selectedCards.any((c) => c.suit == CardSuit.spades);
    final hasVerify = selectedCards.any(
      (c) => c.suit == CardSuit.diamonds || c.role == CardRole.verify,
    );
    final hasCraft = selectedCards.any((c) => c.suit == CardSuit.hearts);
    final uniqueSuits = selectedCards.map((c) => c.suit).toSet().length;

    final baseChips = selectedCards.fold<int>(0, (sum, c) => sum + c.chips);
    final jokerBonus = activeJokers.length * 0.5;

    if (selectedCards.isEmpty) {
      return HandCombo(
        name: 'Select Cards',
        description: 'Pick 1–4 cards to build a combo hand',
        baseMultiplier: 1.0,
        jokerBonus: jokerBonus,
        chips: 0,
        contextCards: const [],
        actionCards: const [],
      );
    }

    if (selectedCards.length == 4 && uniqueSuits >= 3) {
      return HandCombo(
        name: 'Full House',
        description: 'Looks, builds, checks and polishes in one go',
        baseMultiplier: 4.0,
        jokerBonus: jokerBonus,
        chips: baseChips + 40,
        contextCards: contextCards,
        actionCards: actionCards,
      );
    }

    if (hasContext && hasCode && hasVerify) {
      return HandCombo(
        name: 'Safe Ship',
        description: 'Reads the code, makes the change, then proves it works',
        baseMultiplier: 3.0,
        jokerBonus: jokerBonus,
        chips: baseChips + 30,
        contextCards: contextCards,
        actionCards: actionCards,
      );
    }

    if (hasCode && hasVerify) {
      return HandCombo(
        name: 'Build & Check',
        description: 'Makes the change, then checks it',
        baseMultiplier: 2.5,
        jokerBonus: jokerBonus,
        chips: baseChips + 20,
        contextCards: contextCards,
        actionCards: actionCards,
      );
    }

    if (hasContext && (hasCode || hasVerify || hasCraft)) {
      return HandCombo(
        name: 'Look First',
        description: 'Reads the code before it acts',
        baseMultiplier: 2.0,
        jokerBonus: jokerBonus,
        chips: baseChips + 15,
        contextCards: contextCards,
        actionCards: actionCards,
      );
    }

    if (actionCards.length >= 2) {
      final allVerify = actionCards.every((c) => c.role == CardRole.verify);
      return HandCombo(
        name: allVerify ? 'Double Check' : 'Chain',
        description: allVerify
            ? 'Two checks, back to back'
            : '${actionCards.length} steps, one after another',
        baseMultiplier: 1.5 + (actionCards.length - 1) * 0.5,
        jokerBonus: jokerBonus,
        chips: baseChips + 10,
        contextCards: contextCards,
        actionCards: actionCards,
      );
    }

    if (hasContext && actionCards.isEmpty) {
      return HandCombo(
        name: 'Look Around',
        description: 'Reads and reports. Changes nothing',
        baseMultiplier: 1.0,
        jokerBonus: jokerBonus,
        chips: baseChips,
        contextCards: contextCards,
        actionCards: actionCards,
      );
    }

    return HandCombo(
      name: 'Solo',
      description: 'One clear move',
      baseMultiplier: 1.0,
      jokerBonus: jokerBonus,
      chips: baseChips,
      contextCards: contextCards,
      actionCards: actionCards,
    );
  }

  /// Compile the actual prompt sent to the ACP agent for a single executable step,
  /// fusing shared Context cards and active Joker constraints.
  static String compileStepPrompt({
    required PromptCard stepCard,
    required List<PromptCard> contextCards,
    required List<JokerCard> activeJokers,
  }) {
    final parts = <String>[];

    // Context tokens like @git / @folder:lib are parsed by TerminalProvider
    if (contextCards.isNotEmpty) {
      final contextTokens = contextCards
          .map((c) => c.prompt.trim())
          .where((p) => p.isNotEmpty)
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
      parts.add(
        '${stepCard.prompt.trim()}\nInspect this context and summarize the most important observations and next steps.',
      );
    } else {
      parts.add(stepCard.prompt.trim());
    }

    return parts.join('\n\n');
  }
}

/// Shuffle and draw cards from the deck (kept compatible with existing callers)
class CardDeck {
  final List<PromptCard> _cards;
  final Random _random = Random();

  CardDeck() : _cards = List.from(fullDeck);

  void shuffle() => _cards.shuffle(_random);

  List<PromptCard> draw(int count) {
    shuffle();
    return _cards.take(count).toList();
  }

  List<PromptCard> drawForDeck(StarterDeck deck, {int count = 7}) {
    final byId = {for (final c in fullDeck) c.id: c};
    final cards = deck.cardIds
        .map((id) => byId[id])
        .whereType<PromptCard>()
        .toList();
    if (cards.length >= count) {
      return cards.take(count).toList();
    }
    final remaining = fullDeck.where((c) => !cards.contains(c)).toList()
      ..shuffle(_random);
    return [...cards, ...remaining.take(count - cards.length)];
  }

  List<PromptCard> drawBalanced(int count) {
    final clubs = _cards.where((c) => c.suit == CardSuit.clubs).toList()
      ..shuffle(_random);
    final spades = _cards.where((c) => c.suit == CardSuit.spades).toList()
      ..shuffle(_random);
    final diamonds = _cards.where((c) => c.suit == CardSuit.diamonds).toList()
      ..shuffle(_random);
    final hearts = _cards.where((c) => c.suit == CardSuit.hearts).toList()
      ..shuffle(_random);

    final hand = <PromptCard>[
      if (clubs.isNotEmpty) clubs.first,
      ...spades.take(2),
      ...diamonds.take(2),
      if (hearts.isNotEmpty) hearts.first,
      if (clubs.length > 1) clubs[1],
    ];

    if (hand.length < count) {
      final rest = _cards.where((c) => !hand.contains(c)).toList()
        ..shuffle(_random);
      hand.addAll(rest.take(count - hand.length));
    }

    return hand.take(count).toList();
  }

  List<PromptCard> drawBySuit(CardSuit suit, int count) {
    final filtered = _cards.where((c) => c.suit == suit).toList();
    filtered.shuffle(_random);
    return filtered.take(count).toList();
  }

  /// Export the current hand + active Jokers as a shareable `.deck.yaml` file.
  static String exportDeckYaml({
    required String deckName,
    required List<PromptCard> hand,
    required List<JokerCard> jokers,
  }) {
    String q(String s) =>
        '"${s.replaceAll('\\', '\\\\').replaceAll('"', '\\"').replaceAll('\n', '\\n')}"';
    final buf = StringBuffer()
      ..writeln('# Deckcode workflow deck (.deck.yaml)')
      ..writeln('name: ${q(deckName)}')
      ..writeln('jokers:');
    for (final j in jokers.where((j) => j.isActive)) {
      buf.writeln('  - id: ${j.id}');
      buf.writeln('    name: ${q(j.name)}');
      buf.writeln('    rule: ${q(j.rulePrompt)}');
    }
    buf.writeln('cards:');
    for (final c in hand) {
      buf.writeln('  - id: ${c.id}');
      buf.writeln('    suit: ${c.suit.name}');
      buf.writeln('    title: ${q(c.title)}');
      buf.writeln('    role: ${c.role.name}');
      buf.writeln('    prompt: ${q(c.prompt)}');
    }
    return buf.toString();
  }
}
