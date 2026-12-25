part of 'deck_browser.dart';

class _Grid extends StatelessWidget {
  final List<PromptCard> cards;
  final bool grouped;
  final Set<String> inHand;
  final Set<String> discarded;
  final ValueChanged<PromptCard> onPull;
  final ValueChanged<PromptCard>? onDragOut;
  final ValueChanged<PromptCard?> onHover;
  final List<String> query;

  const _Grid({
    this.query = const [],
    required this.cards,
    required this.grouped,
    required this.inHand,
    required this.discarded,
    required this.onPull,
    this.onDragOut,
    required this.onHover,
  });

  static const _order = [
    CardSuit.clubs,
    CardSuit.spades,
    CardSuit.diamonds,
    CardSuit.hearts,
    CardSuit.special,
  ];

  Widget _wrap(List<PromptCard> list, {int startIndex = 0}) => Wrap(
    spacing: 14,
    runSpacing: 18,
    children: [
      for (final (i, c) in list.indexed)
        _DeckCard(
          key: ValueKey(c.id),
          card: c,
          index: startIndex + i,
          inHand: inHand.contains(c.id),
          discarded: discarded.contains(c.id),
          onTap: () => onPull(c),
          onDragOut: onDragOut == null ? null : () => onDragOut!(c),
          onHover: (h) => onHover(h ? c : null),
          query: query,
        ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final children = <Widget>[];
    if (grouped) {
      var index = 0;
      for (final suit in _order) {
        final group = cards.where((c) => c.suit == suit).toList();
        if (group.isEmpty) continue;
        children
          ..add(_SectionLabel(suit: suit, count: group.length))
          ..add(_wrap(group, startIndex: index))
          ..add(const SizedBox(height: 22));
        index += group.length;
      }
    } else {
      children.add(_wrap(cards));
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(28, 14, 28, 20),
      children: children,
    );
  }
}

class _SectionLabel extends StatelessWidget {
  final CardSuit suit;
  final int count;
  const _SectionLabel({required this.suit, required this.count});

  @override
  Widget build(BuildContext context) {
    final label = suit == CardSuit.special
        ? 'Skills & wildcards'
        : CardVisuals.suitRole(suit);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          if (suit != CardSuit.special) ...[
            SuitPip(
              suit: suit,
              size: 12,
              color: suit == CardSuit.diamonds || suit == CardSuit.hearts
                  ? CardVisuals.alarm
                  : CardVisuals.chalk,
            ),
            const SizedBox(width: 8),
          ],
          Text(
            label.toUpperCase(),
            style: AppType.sans(
              size: 10.5,
              weight: FontWeight.w700,
              letterSpacing: 1.6,
              color: CardVisuals.chalkMuted,
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '$count',
            style: AppType.mono(size: 10.5, color: CardVisuals.chalkFaint),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Container(
              height: 1,
              color: CardVisuals.chalk.withValues(alpha: 0.08),
            ),
          ),
        ],
      ),
    );
  }
}

/// One card in the spread. It deals in with a small stagger and lifts when
/// hovered.
class _DeckCard extends StatefulWidget {
  final PromptCard card;
  final int index;
  final bool inHand;
  final bool discarded;
  final VoidCallback onTap;
  final VoidCallback? onDragOut;
  final ValueChanged<bool> onHover;

  /// The search words, marked in the card's title.
  final List<String> query;

  const _DeckCard({
    super.key,
    required this.card,
    required this.index,
    required this.inHand,
    required this.discarded,
    required this.onTap,
    this.onDragOut,
    required this.onHover,
    this.query = const [],
  });

  @override
  State<_DeckCard> createState() => _DeckCardState();
}

class _DeckCardState extends State<_DeckCard> {
  bool _hovered = false;
  final _cardKey = GlobalKey();

  @override
  Widget build(BuildContext context) {
    // Where the card is now, said under it rather than stamped on its face.
    final status = widget.inHand
        ? 'In your hand'
        : widget.discarded
        ? 'Out till reshuffle'
        : null;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 260 + math.min(widget.index, 18) * 22),
      curve: Curves.easeOutCubic,
      builder: (context, v, child) {
        final local = ((v - 0.3) / 0.7).clamp(0.0, 1.0);
        return Opacity(
          opacity: local,
          child: Transform.translate(
            offset: Offset(0, (1 - local) * 18),
            child: child,
          ),
        );
      },
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) {
          setState(() => _hovered = true);
          widget.onHover(true);
        },
        onExit: (_) {
          setState(() => _hovered = false);
          widget.onHover(false);
        },
        // Opaque: the card face inside ignores the pointer, so the tile
        // itself must take the tap.
        child: DeckButton(
          label: widget.card.title,
          onFocusChange: (focused) {
            if (focused) widget.onHover(true);
          },
          onTap: () {
            // Where the card sits, so it can fly from here to the table.
            final box = _cardKey.currentContext?.findRenderObject();
            if (box is RenderBox && box.attached) {
              CardAnchors.launchFrom(
                widget.card.id,
                box.localToGlobal(Offset.zero) & box.size,
              );
            }
            widget.onTap();
          },
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedSlide(
                offset: Offset(0, _hovered ? -0.04 : 0),
                duration: const Duration(milliseconds: 160),
                curve: Curves.easeOutCubic,
                child: AnimatedOpacity(
                  opacity: widget.discarded && !_hovered ? 0.4 : 1,
                  duration: const Duration(milliseconds: 160),
                  child: Container(
                    key: _cardKey,
                    foregroundDecoration: widget.inHand
                        ? BoxDecoration(
                            borderRadius: BorderRadius.circular(
                              CardVisuals.cardRadius,
                            ),
                            border: Border.all(
                              color: CardVisuals.gold,
                              width: 1.5,
                            ),
                          )
                        : null,
                    // Drag it out like any card in the hand: the deck gets
                    // out of the way and the table takes it.
                    child: TableDraggable(
                      data: CardDrag(widget.card.id),
                      enabled: widget.onDragOut != null,
                      ghost: false,
                      feedback: PlayingCard(card: widget.card, compact: true),
                      onDragStarted: widget.onDragOut,
                      // The face ignores the pointer; this box takes the
                      // press so the drag can start.
                      child: DecoratedBox(
                        decoration: const BoxDecoration(
                          color: Colors.transparent,
                        ),
                        child: IgnorePointer(
                          child: PlayingCard(
                            card: widget.card,
                            compact: true,
                            showRole: false,
                            isHovered: _hovered,
                            highlight: widget.query,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              SizedBox(
                height: 14,
                child: status == null
                    ? null
                    : Text(
                        status,
                        style: AppType.sans(
                          size: 10.5,
                          weight: widget.inHand
                              ? FontWeight.w600
                              : FontWeight.w400,
                          color: widget.inHand
                              ? CardVisuals.gold
                              : CardVisuals.chalkFaint,
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
