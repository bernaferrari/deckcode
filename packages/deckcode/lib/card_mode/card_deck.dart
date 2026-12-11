import 'dart:math';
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
      isFoil: true,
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
    rank: CardRank.ace,
    title: 'Git Diff',
    subtitle: 'Attach unstaged diff',
    prompt: '@git',
    emoji: '🔀',
    iconId: 'git_diff',
    role: CardRole.context,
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
  ),
  const PromptCard(
    id: 'clubs_lib',
    suit: CardSuit.clubs,
    rank: CardRank.queen,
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
    rank: CardRank.ace,
    title: 'Patch Bug',
    subtitle: 'Root-cause & fix',
    prompt:
        'Identify the root cause of any bug in the current changes and apply a clean, minimal fix.',
    emoji: '🔧',
    iconId: 'wrench',
    role: CardRole.action,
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
  ),
  const PromptCard(
    id: 'spades_arch',
    suit: CardSuit.spades,
    rank: CardRank.ten,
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
    rank: CardRank.ace,
    title: 'Add Tests',
    subtitle: 'Unit & edge cases',
    prompt:
        'Write focused unit tests covering the core behavior and key edge cases, then verify they pass.',
    emoji: '🧪',
    iconId: 'flask',
    role: CardRole.verify,
    isFoil: true,
  ),
  const PromptCard(
    id: 'diamonds_bugs',
    suit: CardSuit.diamonds,
    rank: CardRank.king,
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
    rank: CardRank.queen,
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
    rank: CardRank.jack,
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
    rank: CardRank.nine,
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
    rank: CardRank.ace,
    title: 'Polish UI',
    subtitle: 'Motion & feel',
    prompt:
        'Audit the UI for visual hierarchy, motion timing, spacing consistency, and tactile polish, then refine it.',
    emoji: '🎨',
    iconId: 'sparkle',
    role: CardRole.action,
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
  ),
  const PromptCard(
    id: 'hearts_names',
    suit: CardSuit.hearts,
    rank: CardRank.eight,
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
    rank: CardRank.ten,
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
    name: 'Balanced Deck',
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
  final List<PromptCard> contextCards;
  final List<PromptCard> actionCards;

  const HandCombo({
    required this.name,
    required this.description,
    required this.baseMultiplier,
    required this.contextCards,
    required this.actionCards,
  });

  bool get hasExecutableSteps =>
      actionCards.isNotEmpty || contextCards.isNotEmpty;
  int get stepCount => actionCards.isNotEmpty
      ? actionCards.length
      : (contextCards.isEmpty ? 0 : 1);

  List<PromptCard> get steps =>
      actionCards.isNotEmpty ? actionCards : contextCards.take(1).toList();

  String request(
    PromptCard step,
    List<JokerCard> rules, {
    String? note,
    bool shell = false,
  }) {
    if (shell) return step.prompt.trim();
    return [
      ComboDetector.compileStepPrompt(
        stepCard: step,
        contextCards: contextCards,
        activeJokers: rules,
      ),
      if (note != null && note.trim().isNotEmpty)
        'A note from me: ${note.trim()}',
    ].join('\n\n');
  }

  /// The multiplier as people say it: ×2, ×2.5.
  String get multLabel {
    final m = baseMultiplier;
    return '×${m == m.roundToDouble() ? m.toStringAsFixed(0) : m.toString()}';
  }
}

/// A card of [suit] would turn the hand into [combo].
class ComboUpgrade {
  final CardSuit suit;
  final HandCombo combo;

  final String title;
  const ComboUpgrade({
    required this.suit,
    required this.combo,
    required this.title,
  });
}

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
    'Hunt & Fix',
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
  static ComboUpgrade? upgrade(List<PromptCard> selectedCards) {
    if (selectedCards.isEmpty || selectedCards.length >= 4) return null;
    final now = evaluate(selectedCards);
    ComboUpgrade? best;
    for (final card in fullDeck) {
      if (selectedCards.any((c) => c.id == card.id)) continue;
      final cards = [...selectedCards];
      final at = cards.indexWhere((c) => stepPhase(c) > stepPhase(card));
      cards.insert(at < 0 ? cards.length : at, card);
      final next = evaluate(cards);
      if (next.name == now.name || next.baseMultiplier <= now.baseMultiplier) {
        continue;
      }
      if (best == null || next.baseMultiplier > best.combo.baseMultiplier) {
        best = ComboUpgrade(suit: card.suit, title: card.title, combo: next);
      }
    }
    return best;
  }

  static HandCombo evaluate(List<PromptCard> selectedCards) {
    final contextCards = selectedCards
        .where((c) => c.role == CardRole.context)
        .toList();
    final actionCards = selectedCards
        .where((c) => c.role != CardRole.context)
        .toList();

    final hasContext = contextCards.isNotEmpty;
    final hasCode = actionCards.any(
      (c) => c.suit == CardSuit.spades && c.id != 'spades_arch',
    );
    final lastChange = actionCards.lastIndexWhere(
      (c) => c.suit == CardSuit.spades || c.id == 'hearts_ui',
    );
    final hasVerify =
        lastChange >= 0 &&
        actionCards.skip(lastChange + 1).any((c) => c.role == CardRole.verify);
    final hasCraft = actionCards.any((c) => c.suit == CardSuit.hearts);
    final hunt = actionCards.indexWhere((c) => c.id == 'diamonds_bugs');
    final fixesBug =
        hunt >= 0 &&
        actionCards.skip(hunt + 1).any((c) => c.id == 'spades_fix');

    if (selectedCards.isEmpty) {
      return HandCombo(
        name: 'Select Cards',
        description: 'Pick 1–4 cards to build a combo hand',
        baseMultiplier: 1.0,
        contextCards: const [],
        actionCards: const [],
      );
    }

    if (hasContext && hasCode && hasVerify && hasCraft) {
      return HandCombo(
        name: 'Full House',
        description: 'Context, code, craft and a check after the change',
        baseMultiplier: 4.0,
        contextCards: contextCards,
        actionCards: actionCards,
      );
    }

    if (hasContext && hasCode && hasVerify) {
      return HandCombo(
        name: 'Safe Ship',
        description: 'Context, a change and a check in one hand',
        baseMultiplier: 3.0,
        contextCards: contextCards,
        actionCards: actionCards,
      );
    }

    if (hasCode && hasVerify) {
      return HandCombo(
        name: 'Build & Check',
        description: 'Makes the change, then checks it',
        baseMultiplier: 2.5,
        contextCards: contextCards,
        actionCards: actionCards,
      );
    }

    if (fixesBug) {
      return HandCombo(
        name: 'Hunt & Fix',
        description: 'Finds bugs and patches them. Add a check next',
        baseMultiplier: 2.25,
        contextCards: contextCards,
        actionCards: actionCards,
      );
    }
    if (hasContext && actionCards.isNotEmpty) {
      return HandCombo(
        name: 'Look First',
        description: 'Reads the code before it acts',
        baseMultiplier: 2.0,
        contextCards: contextCards,
        actionCards: actionCards,
      );
    }

    if (actionCards.length >= 2) {
      final allVerify = actionCards.every((c) => c.role == CardRole.verify);
      return HandCombo(
        name: allVerify ? 'Double Check' : 'Chain',
        description: allVerify
            ? 'Checks the work from multiple angles'
            : '${actionCards.length} steps, one after another',
        baseMultiplier: 1.5 + (actionCards.length - 1) * 0.5,
        contextCards: contextCards,
        actionCards: actionCards,
      );
    }

    if (hasContext && actionCards.isEmpty) {
      return HandCombo(
        name: 'Look Around',
        description: 'Reads and reports. Changes nothing',
        baseMultiplier: 1.0,
        contextCards: contextCards,
        actionCards: actionCards,
      );
    }

    return HandCombo(
      name: 'Solo',
      description: 'One clear move',
      baseMultiplier: 1.0,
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
      parts.add(stepCard.prompt.trim());
      if (stepCard.id == 'diamonds_review' ||
          stepCard.id == 'repo_review' ||
          stepCard.id.startsWith('loot_review_')) {
        parts.add(reviewInstruction);
      }
    }

    return parts.join('\n\n');
  }
}

/// Starter decks are deterministic. Only the extra cards are shuffled.
class CardDeck {
  final Random _random = Random();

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
