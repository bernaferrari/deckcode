import 'package:acp_client/acp_client.dart' show AgentConfig;
import 'card_deck.dart';

/// A hand (or a typed prompt) waiting for the agent's current turn to end.
class QueuedPlay {
  final String id;
  final List<PromptCard> cards;
  final List<JokerCard> jokers;

  /// Set for a typed prompt; [cards] is empty then.
  final String? text;

  /// Typed alongside cards; sent with every step of the hand.
  final String? note;

  /// Steps of this workflow that already ran before it paused.
  final List<PromptCard> finished;
  final AgentConfig? agent;
  final String agentId;
  final String? branch;
  final String? savedAgentName;
  bool get recoverable =>
      !isGoal && agentId != 'local' && !cards.any(_terminalCard);

  /// Shown in the transcript and queue instead of [text].
  final String? displayText;

  const QueuedPlay({
    required this.id,
    this.cards = const [],
    this.jokers = const [],
    this.text,
    this.note,
    this.finished = const [],
    this.agent,
    this.agentId = 'demo',
    this.branch,
    this.savedAgentName,
    this.displayText,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'text': text,
    'note': note,
    'agentId': agentId,
    'agentName': destination,
    'branch': branch,
    'displayText': displayText,
    'cards': cards.map(_encode).toList(),
    if (finished.isNotEmpty) 'finished': finished.map(_encode).toList(),
    'rules': [
      for (final j in jokers)
        {'id': j.id, 'name': j.name, 'prompt': j.rulePrompt},
    ],
  };

  factory QueuedPlay.fromJson(Map<String, dynamic> data) => QueuedPlay(
    id: data['id'],
    text: data['text'],
    note: data['note'],
    agentId: data['agentId'],
    savedAgentName: data['agentName'],
    branch: data['branch'],
    displayText: data['displayText'],
    cards: [for (final card in data['cards']) _decode(card)],
    finished: [for (final card in data['finished'] ?? const []) _decode(card)],
    jokers: [
      for (final j in data['rules'])
        JokerCard(
          id: j['id'],
          name: j['name'],
          rulePrompt: j['prompt'],
          isActive: true,
          tagline: '',
          iconId: 'book_open',
          accentColorValue: 0xFF0EA5E9,
        ),
    ],
  );

  bool get isGoal => id.startsWith('goal_');
  String get destination =>
      agent?.name ??
      savedAgentName ??
      (agentId == 'demo' ? 'Demo agent' : agentId);

  String get label =>
      displayText ?? text ?? cards.map((c) => c.title).join('  →  ');

  /// Everything the player said with this play, for noticing habits.
  String get spokenText => [
    ?text,
    ?note,
    for (final c in cards) '${c.title} ${c.prompt}',
  ].join('\n');
}

bool _terminalCard(PromptCard card) => card.id.startsWith('shell_');

/// Store the prepared prompts, never launch commands, agent environment or
/// terminal output. Never restore just part of a hand.
class PendingWork {
  final List<PromptCard?> slots;
  final List<QueuedPlay> queue;

  /// The rest of the workflow the agent is on, so quitting keeps it.
  final QueuedPlay? running;
  const PendingWork({
    this.slots = const [],
    this.queue = const [],
    this.running,
  });
  Iterable<QueuedPlay> get _saved =>
      [?running, ...queue].where((q) => q.recoverable);
  int get selected => slots.whereType<PromptCard>().length;
  bool get canSaveHand =>
      selected > 0 && !slots.whereType<PromptCard>().any(_terminalCard);
  bool get hasSavedWork => canSaveHand || _saved.isNotEmpty;
  Map<String, dynamic> toJson() => {
    if (canSaveHand)
      'slots': [for (final card in slots) card == null ? null : _encode(card)],
    'queue': [for (final q in _saved) q.toJson()],
  };

  factory PendingWork.restore(dynamic data) {
    if (data is! Map) return const PendingWork();
    var slots = <PromptCard?>[];
    final queue = <QueuedPlay>[];
    if (data['slots'] case final List values when values.length == 4) {
      try {
        slots = [
          for (final card in values) card == null ? null : _decode(card),
        ];
      } catch (_) {
        /* Keep the rest of the session if a card is obsolete. */
      }
    }
    if (data['queue'] case final List requests) {
      for (final row in requests) {
        try {
          final play = QueuedPlay.fromJson(row);
          if (play.recoverable &&
              (play.text != null || play.cards.isNotEmpty)) {
            queue.add(play);
          }
        } catch (_) {
          /* One broken request must not hide its siblings. */
        }
      }
    }
    return PendingWork(slots: slots, queue: queue);
  }
}

Map<String, dynamic> _encode(PromptCard c) => {
  'id': c.id,
  'title': c.title,
  'subtitle': c.subtitle,
  'prompt': c.prompt,
  'suit': EnumName(c.suit).name,
  'emoji': c.emoji,
  'icon': c.iconId,
  'role': c.role.name,
  'source': c.source.name,
  'type': c.type.name,
  'reason': c.reason,
  'repeat': c.repeatCount,
  'variation': c.variation?.name,
};

PromptCard _decode(Map<String, dynamic> d) => PromptCard(
  id: d['id'],
  title: d['title'],
  subtitle: d['subtitle'],
  prompt: d['prompt'],
  suit: CardSuit.values.byName(d['suit']),
  emoji: d['emoji'],
  iconId: d['icon'],
  role: CardRole.values.byName(d['role']),
  source: CardSource.values.byName(d['source']),
  type: CardType.values.byName(d['type']),
  reason: d['reason'],
  repeatCount: d['repeat'],
  variation: d['variation'] == null
      ? null
      : RepeatVariation.values.byName(d['variation']),
);
