import 'dart:math';

/// Card suits representing different prompt categories
enum CardSuit {
  spades, // Code tasks (fix, refactor, explain)
  hearts, // Creative (write, generate, brainstorm)
  diamonds, // Analysis (review, optimize, debug)
  clubs, // Context (add files, git, folder)
  special, // Meta actions (repeat, queue, custom)
}

/// Card type for different behaviors
enum CardType {
  static, // Pre-defined prompts
  suggested, // LLM-suggested based on context
  repeat, // "Do it again" variants
  custom, // User-created
  meta, // Queue control, settings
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
        return 'Creative';
      case CardSuit.diamonds:
        return 'Analysis';
      case CardSuit.clubs:
        return 'Context';
      case CardSuit.special:
        return 'Action';
    }
  }

  bool get isRed => this == CardSuit.hearts || this == CardSuit.diamonds;
  bool get isSpecial => this == CardSuit.special;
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
  final String prompt;
  final String emoji;
  final CardType type;
  final int repeatCount;
  final RepeatVariation? variation;
  final String? reason; // Why this card was suggested

  const PromptCard({
    required this.id,
    required this.suit,
    required this.rank,
    required this.title,
    required this.prompt,
    required this.emoji,
    this.type = CardType.static,
    this.repeatCount = 1,
    this.variation,
    this.reason,
  });

  /// Create a repeat card based on a previous prompt
  factory PromptCard.repeat({
    required String lastPrompt,
    RepeatVariation variation = RepeatVariation.same,
    int repeatCount = 1,
  }) {
    final (title, emoji, suffix) = switch (variation) {
      RepeatVariation.same => ('Again', '🔄', ''),
      RepeatVariation.deeper => (
        'Deeper',
        '🔍',
        '\n\nGo deeper on this. Explain more details.',
      ),
      RepeatVariation.different => (
        'Different',
        '🔀',
        '\n\nTry a completely different approach.',
      ),
      RepeatVariation.critique => (
        'Critique',
        '🤔',
        '\n\nCritique your previous response. What could be better?',
      ),
    };

    return PromptCard(
      id: 'repeat_${variation.name}_${DateTime.now().millisecondsSinceEpoch}',
      suit: CardSuit.special,
      rank: CardRank.ace,
      title: repeatCount > 1 ? '$title ×$repeatCount' : title,
      prompt: '$lastPrompt$suffix',
      emoji: emoji,
      type: CardType.repeat,
      repeatCount: repeatCount,
      variation: variation,
    );
  }

  /// Create a suggested card from LLM analysis
  factory PromptCard.suggested({
    required String action,
    required String reason,
    required String prompt,
    String? emoji,
  }) {
    return PromptCard(
      id: 'suggested_${action}_${DateTime.now().millisecondsSinceEpoch}',
      suit: CardSuit.special,
      rank: CardRank.king,
      title: action,
      prompt: prompt,
      emoji: emoji ?? '💡',
      type: CardType.suggested,
      reason: reason,
    );
  }

  /// Create a custom user card
  factory PromptCard.custom({
    required String title,
    required String prompt,
    required String emoji,
    CardSuit suit = CardSuit.hearts,
  }) {
    return PromptCard(
      id: 'custom_${DateTime.now().millisecondsSinceEpoch}',
      suit: suit,
      rank: CardRank.queen,
      title: title,
      prompt: prompt,
      emoji: emoji,
      type: CardType.custom,
    );
  }

  PromptCard copyWith({
    String? id,
    CardSuit? suit,
    CardRank? rank,
    String? title,
    String? prompt,
    String? emoji,
    CardType? type,
    int? repeatCount,
    RepeatVariation? variation,
    String? reason,
  }) {
    return PromptCard(
      id: id ?? this.id,
      suit: suit ?? this.suit,
      rank: rank ?? this.rank,
      title: title ?? this.title,
      prompt: prompt ?? this.prompt,
      emoji: emoji ?? this.emoji,
      type: type ?? this.type,
      repeatCount: repeatCount ?? this.repeatCount,
      variation: variation ?? this.variation,
      reason: reason ?? this.reason,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) || other is PromptCard && other.id == id;

  @override
  int get hashCode => id.hashCode;
}

/// The full deck of prompt cards
final List<PromptCard> fullDeck = [
  // ♠ SPADES - Code Tasks
  const PromptCard(
    id: 'spades_2',
    suit: CardSuit.spades,
    rank: CardRank.two,
    title: 'Quick Fix',
    prompt: 'Fix this small bug: ',
    emoji: '🔧',
  ),
  const PromptCard(
    id: 'spades_3',
    suit: CardSuit.spades,
    rank: CardRank.three,
    title: 'Add Comments',
    prompt: 'Add helpful comments to this code',
    emoji: '💬',
  ),
  const PromptCard(
    id: 'spades_5',
    suit: CardSuit.spades,
    rank: CardRank.five,
    title: 'Refactor',
    prompt: 'Refactor this code for better readability',
    emoji: '♻️',
  ),
  const PromptCard(
    id: 'spades_7',
    suit: CardSuit.spades,
    rank: CardRank.seven,
    title: 'Add Tests',
    prompt: 'Write unit tests for this code',
    emoji: '🧪',
  ),
  const PromptCard(
    id: 'spades_10',
    suit: CardSuit.spades,
    rank: CardRank.ten,
    title: 'Explain Code',
    prompt: 'Explain how this code works step by step',
    emoji: '📚',
  ),
  const PromptCard(
    id: 'spades_j',
    suit: CardSuit.spades,
    rank: CardRank.jack,
    title: 'Type Safety',
    prompt: 'Add proper type annotations and null safety',
    emoji: '🛡️',
  ),
  const PromptCard(
    id: 'spades_q',
    suit: CardSuit.spades,
    rank: CardRank.queen,
    title: 'Error Handling',
    prompt: 'Add proper error handling and edge cases',
    emoji: '⚠️',
  ),
  const PromptCard(
    id: 'spades_k',
    suit: CardSuit.spades,
    rank: CardRank.king,
    title: 'Optimization',
    prompt: 'Optimize this code for performance',
    emoji: '⚡',
  ),
  const PromptCard(
    id: 'spades_a',
    suit: CardSuit.spades,
    rank: CardRank.ace,
    title: 'Architecture',
    prompt: 'Suggest a better architecture for this feature',
    emoji: '🏗️',
  ),

  // ♥ HEARTS - Creative
  const PromptCard(
    id: 'hearts_2',
    suit: CardSuit.hearts,
    rank: CardRank.two,
    title: 'Name It',
    prompt: 'Suggest better names for these variables/functions',
    emoji: '🏷️',
  ),
  const PromptCard(
    id: 'hearts_5',
    suit: CardSuit.hearts,
    rank: CardRank.five,
    title: 'Write Docs',
    prompt: 'Write documentation for this API',
    emoji: '📝',
  ),
  const PromptCard(
    id: 'hearts_7',
    suit: CardSuit.hearts,
    rank: CardRank.seven,
    title: 'Brainstorm',
    prompt: 'Brainstorm 5 ways to improve this',
    emoji: '💡',
  ),
  const PromptCard(
    id: 'hearts_10',
    suit: CardSuit.hearts,
    rank: CardRank.ten,
    title: 'New Feature',
    prompt: 'Help me design a new feature for ',
    emoji: '✨',
  ),
  const PromptCard(
    id: 'hearts_q',
    suit: CardSuit.hearts,
    rank: CardRank.queen,
    title: 'UI Design',
    prompt: 'Suggest UI/UX improvements for this screen',
    emoji: '🎨',
  ),
  const PromptCard(
    id: 'hearts_a',
    suit: CardSuit.hearts,
    rank: CardRank.ace,
    title: 'Wild Card',
    prompt: 'Surprise me with something creative!',
    emoji: '🎲',
  ),

  // ♦ DIAMONDS - Analysis
  const PromptCard(
    id: 'diamonds_2',
    suit: CardSuit.diamonds,
    rank: CardRank.two,
    title: 'Find Bugs',
    prompt: 'Find potential bugs in this code',
    emoji: '🐛',
  ),
  const PromptCard(
    id: 'diamonds_5',
    suit: CardSuit.diamonds,
    rank: CardRank.five,
    title: 'Security',
    prompt: 'Check this code for security vulnerabilities',
    emoji: '🔒',
  ),
  const PromptCard(
    id: 'diamonds_7',
    suit: CardSuit.diamonds,
    rank: CardRank.seven,
    title: 'Code Review',
    prompt: '/review',
    emoji: '🔍',
  ),
  const PromptCard(
    id: 'diamonds_10',
    suit: CardSuit.diamonds,
    rank: CardRank.ten,
    title: 'Memory Check',
    prompt: 'Check for memory leaks and resource issues',
    emoji: '🧠',
  ),
  const PromptCard(
    id: 'diamonds_k',
    suit: CardSuit.diamonds,
    rank: CardRank.king,
    title: 'Deep Dive',
    prompt: 'Do a thorough analysis of this entire file',
    emoji: '🔬',
  ),
  const PromptCard(
    id: 'diamonds_a',
    suit: CardSuit.diamonds,
    rank: CardRank.ace,
    title: 'Full Audit',
    prompt: 'Perform a complete code quality audit',
    emoji: '📊',
  ),

  // ♣ CLUBS - Context
  const PromptCard(
    id: 'clubs_2',
    suit: CardSuit.clubs,
    rank: CardRank.two,
    title: 'Add File',
    prompt: '@',
    emoji: '📄',
  ),
  const PromptCard(
    id: 'clubs_5',
    suit: CardSuit.clubs,
    rank: CardRank.five,
    title: 'Add Folder',
    prompt: '@folder:lib ',
    emoji: '📁',
  ),
  const PromptCard(
    id: 'clubs_7',
    suit: CardSuit.clubs,
    rank: CardRank.seven,
    title: 'Git Diff',
    prompt: '@git ',
    emoji: '🔀',
  ),
  const PromptCard(
    id: 'clubs_10',
    suit: CardSuit.clubs,
    rank: CardRank.ten,
    title: 'Git Status',
    prompt: '@git:status ',
    emoji: '📋',
  ),
  const PromptCard(
    id: 'clubs_k',
    suit: CardSuit.clubs,
    rank: CardRank.king,
    title: 'Summarize',
    prompt: '/compact',
    emoji: '📦',
  ),
  const PromptCard(
    id: 'clubs_a',
    suit: CardSuit.clubs,
    rank: CardRank.ace,
    title: 'Full Context',
    prompt: '@folder:. @git:status ',
    emoji: '🌐',
  ),
];

/// Shuffle and draw cards from the deck
class CardDeck {
  final List<PromptCard> _cards;
  final Random _random = Random();

  CardDeck() : _cards = List.from(fullDeck);

  void shuffle() => _cards.shuffle(_random);

  List<PromptCard> draw(int count) {
    shuffle();
    return _cards.take(count).toList();
  }

  List<PromptCard> drawBySuit(CardSuit suit, int count) {
    final filtered = _cards.where((c) => c.suit == suit).toList();
    filtered.shuffle(_random);
    return filtered.take(count).toList();
  }
}
