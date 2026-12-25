part of 'deck_browser.dart';

/// The card under the pointer, read in full: what it is, where it sits,
/// and the whole prompt it hands the agent.
class _Reader extends StatelessWidget {
  final PromptCard? card;
  final bool inHand;
  final bool discarded;
  final String query;
  final bool hasResults;
  const _Reader({
    required this.query,
    required this.hasResults,
    required this.card,
    required this.inHand,
    required this.discarded,
  });

  static const width = 292.0;

  @override
  Widget build(BuildContext context) {
    final card = this.card;
    return Container(
      width: width,
      margin: const EdgeInsets.fromLTRB(0, 14, 20, 20),
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(CardVisuals.popoverRadius),
        border: Border.all(color: CardVisuals.panelEdge),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: card == null ? const _ReaderEmpty() : _content(card)),
          Divider(color: CardVisuals.rule, height: 24),
          if (hasResults) ...[
            Text(
              query.isEmpty
                  ? 'Click to select · drag onto the table'
                  : 'Select a card to add it without sending.',
              style: AppType.sans(size: 11.5, color: CardVisuals.chalkFaint),
            ),
            const SizedBox(height: 6),
          ],
          _DeckShortcuts(query: query, hasResults: hasResults),
        ],
      ),
    );
  }

  Widget _content(PromptCard card) {
    final skill = card.source == CardSource.skill;
    final red = card.suit == CardSuit.diamonds || card.suit == CardSuit.hearts;
    final status = inHand
        ? 'In your hand'
        : discarded
        ? 'Discarded'
        : 'In the deck';
    return Column(
      key: ValueKey(card.id),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            if (card.suit != CardSuit.special) ...[
              SuitPip(
                suit: card.suit,
                size: 11,
                color: red ? CardVisuals.alarm : CardVisuals.chalk,
              ),
              const SizedBox(width: 7),
            ],
            Text(
              (skill ? 'Skill' : CardVisuals.suitRole(card.suit)).toUpperCase(),
              style: AppType.sans(
                size: 10,
                weight: FontWeight.w700,
                letterSpacing: 1.5,
                color: CardVisuals.chalkMuted,
              ),
            ),
            const Spacer(),
          ],
        ),
        const SizedBox(height: 12),
        Text(
          card.title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: AppType.serif(
            size: 21,
            weight: FontWeight.w600,
            color: CardVisuals.chalk,
            height: 1.15,
          ),
        ),
        if (card.subtitle.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(
            card.subtitle,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: AppType.sans(size: 12.5, color: CardVisuals.chalkMuted),
          ),
        ],
        const SizedBox(height: 10),
        Text(
          status,
          style: AppType.sans(
            size: 11.5,
            weight: inHand ? FontWeight.w600 : FontWeight.w400,
            color: inHand ? CardVisuals.gold : CardVisuals.chalkFaint,
          ),
        ),
        const SizedBox(height: 14),
        Container(height: 1, color: CardVisuals.rule),
        const SizedBox(height: 12),
        Text(
          'PROMPT',
          style: AppType.sans(
            size: 9.5,
            weight: FontWeight.w700,
            letterSpacing: 1.4,
            color: CardVisuals.chalkFaint,
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: ShaderMask(
            // Fade the last lines rather than cutting a sentence in half.
            shaderCallback: (r) => const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              stops: [0.85, 1],
              colors: [Colors.white, Colors.transparent],
            ).createShader(r),
            blendMode: BlendMode.dstIn,
            child: SingleChildScrollView(
              padding: const EdgeInsets.only(bottom: 24),
              child: SelectableText(
                card.prompt.trim(),
                style: AppType.mono(
                  size: 11.5,
                  color: CardVisuals.chalk.withValues(alpha: 0.8),
                  height: 1.55,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _ReaderEmpty extends StatelessWidget {
  const _ReaderEmpty();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Transform.rotate(
            angle: -0.08,
            child: Container(
              width: 58,
              height: 82,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(CardVisuals.cardRadius),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.35),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              clipBehavior: Clip.antiAlias,
              child: CustomPaint(painter: CardBackPainter()),
            ),
          ),
          const SizedBox(height: 18),
          Text(
            'Hover a card to see its prompt',
            style: AppType.serif(
              size: 16,
              weight: FontWeight.w600,
              color: CardVisuals.chalkMuted,
            ),
          ),
        ],
      ),
    );
  }
}
