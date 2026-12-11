import 'package:deckcode/theme/deck_button.dart';
import 'package:material_ui/material_ui.dart';
import 'package:deckcode/theme/app_type.dart';
import 'card_deck.dart';
import 'card_visuals.dart';

/// Execution state when a card has been played into the Play Zone
enum CardExecutionStatus { idle, pending, running, completed, failed }

/// A prompt card laid out like a printed playing card: corner indices,
/// a centre pip, and the move's name set in the deck's serif.
class PlayingCard extends StatefulWidget {
  final PromptCard card;
  final bool isSelected;
  final bool isHovered;
  final int? selectionOrder;
  final bool compact;
  final VoidCallback? onTap;
  final VoidCallback? onHover;
  final VoidCallback? onHoverExit;
  final double scale;
  final double rotation;

  /// Just dealt and not looked at yet.
  final bool fresh;

  /// Search words to mark in the title (the deck's search).
  final List<String> highlight;

  /// See [CardFace.showRole].
  final bool showRole;

  const PlayingCard({
    super.key,
    required this.card,
    this.isSelected = false,
    this.isHovered = false,
    this.fresh = false,
    this.highlight = const [],
    this.showRole = true,
    this.selectionOrder,
    this.compact = false,
    this.onTap,
    this.onHover,
    this.onHoverExit,
    this.scale = 1.0,
    this.rotation = 0.0,
  });

  static const double standardWidth = 124.0;
  static const double standardHeight = 174.0;
  static const double compactWidth = 106.0;
  static const double compactHeight = 148.0;

  @override
  State<PlayingCard> createState() => _PlayingCardState();
}

class _PlayingCardState extends State<PlayingCard> {
  bool _hover = false;

  /// Where the pointer is over the card, from -1 to 1 on each axis.
  Offset _tilt = Offset.zero;

  @override
  Widget build(BuildContext context) {
    final hovered =
        !MediaQuery.disableAnimationsOf(context) &&
        (widget.isHovered || _hover);
    final lift = widget.isSelected ? 0.8 : (hovered ? 1.0 : 0.0);
    final width = widget.compact
        ? PlayingCard.compactWidth
        : PlayingCard.standardWidth;
    final height = widget.compact
        ? PlayingCard.compactHeight
        : PlayingCard.standardHeight;

    final face = RepaintBoundary(
      child: MouseRegion(
        cursor: widget.onTap != null
            ? SystemMouseCursors.click
            : SystemMouseCursors.basic,
        onEnter: (_) {
          setState(() => _hover = true);
          widget.onHover?.call();
        },
        onHover: (event) {
          final w = widget.compact
              ? PlayingCard.compactWidth
              : PlayingCard.standardWidth;
          final h = widget.compact
              ? PlayingCard.compactHeight
              : PlayingCard.standardHeight;
          final next = Offset(
            (event.localPosition.dx / w * 2 - 1).clamp(-1.0, 1.0),
            (event.localPosition.dy / h * 2 - 1).clamp(-1.0, 1.0),
          );
          if ((next - _tilt).distance > 0.04) setState(() => _tilt = next);
        },
        onExit: (_) {
          setState(() {
            _hover = false;
            _tilt = Offset.zero;
          });
          widget.onHoverExit?.call();
        },
        child: AnimatedRotation(
          turns: widget.rotation / 360,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          child: Transform.scale(
            scale: widget.scale,
            child: TweenAnimationBuilder<Offset>(
              tween: Tween(
                end: hovered && !_reduceMotion(context) ? _tilt : Offset.zero,
              ),
              duration: const Duration(milliseconds: 180),
              curve: Curves.easeOutCubic,
              builder: (context, tilt, child) => Transform(
                alignment: Alignment.center,
                transform: Matrix4.identity()
                  ..setEntry(3, 2, 0.0012)
                  ..rotateX(-tilt.dy * 0.14)
                  ..rotateY(tilt.dx * 0.16),
                child: Stack(
                  children: [
                    child!,
                    if (tilt != Offset.zero)
                      Positioned.fill(
                        child: IgnorePointer(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(
                              CardVisuals.cardRadius,
                            ),
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                gradient: RadialGradient(
                                  center: Alignment(tilt.dx, tilt.dy),
                                  radius: 0.9,
                                  colors: [
                                    Colors.white.withValues(
                                      alpha: 0.22 * tilt.distance.clamp(0, 1),
                                    ),
                                    Colors.white.withValues(alpha: 0),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              child: SizedBox(
                width: width,
                height: height,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    if (widget.fresh)
                      const Positioned.fill(child: _FreshGlow(halo: true)),
                    Positioned.fill(
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 160),
                        curve: Curves.easeOutCubic,
                        decoration: BoxDecoration(
                          color: CardVisuals.stock,
                          borderRadius: BorderRadius.circular(
                            CardVisuals.cardRadius,
                          ),
                          border: Border.all(
                            color: CardVisuals.stockEdge,
                            width: 0.8,
                          ),
                          boxShadow: CardVisuals.cardShadow(lift: lift),
                        ),
                        child: CardFace(
                          card: widget.card,
                          compact: widget.compact,
                          showRole: widget.showRole,
                          highlight: widget.highlight,
                        ),
                      ),
                    ),
                    if (widget.card.source == CardSource.skill)
                      Positioned.fill(
                        child: _FoilSheen(seed: widget.card.id.hashCode),
                      ),
                    if (widget.fresh)
                      const Positioned.fill(child: _FreshGlow(halo: false)),
                    if (widget.selectionOrder != null)
                      Positioned(
                        top: -10,
                        left: 0,
                        right: 0,
                        child: Center(
                          child: _OrderMark(number: widget.selectionOrder!),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    if (widget.onTap == null) return face;
    return DeckButton(
      label: widget.card.title,
      selected: widget.isSelected,
      onTap: widget.onTap,
      child: face,
    );
  }

  static bool _reduceMotion(BuildContext context) =>
      MediaQuery.maybeDisableAnimationsOf(context) ?? false;
}

/// The printed face of a card, sized by its parent.
class CardFace extends StatelessWidget {
  final PromptCard card;
  final bool compact;

  /// Drops the subtitle and role so the face reads at thumbnail sizes.
  final bool minimal;

  /// Prints the role (CONTEXT, CODE…) in the corner. Off where the cards
  /// are already grouped under their role.
  final bool showRole;

  /// Search words to mark in the title.
  final List<String> highlight;

  const CardFace({
    super.key,
    required this.card,
    this.compact = false,
    this.minimal = false,
    this.showRole = true,
    this.highlight = const [],
  });

  /// [text] with every occurrence of [words] marked, like a search hit.
  static TextSpan marked(String text, List<String> words, TextStyle style) {
    final hits = List<bool>.filled(text.length, false);
    final lower = text.toLowerCase();
    for (final w in words) {
      if (w.isEmpty) continue;
      var i = lower.indexOf(w);
      while (i != -1) {
        for (var k = i; k < i + w.length; k++) {
          hits[k] = true;
        }
        i = lower.indexOf(w, i + w.length);
      }
    }
    if (!hits.contains(true)) return TextSpan(text: text, style: style);
    final spans = <TextSpan>[];
    var start = 0;
    for (var i = 1; i <= text.length; i++) {
      if (i == text.length || hits[i] != hits[start]) {
        spans.add(
          TextSpan(
            text: text.substring(start, i),
            style: hits[start]
                ? TextStyle(
                    backgroundColor: CardVisuals.gold.withValues(alpha: 0.45),
                    decoration: TextDecoration.underline,
                    decorationColor: const Color(0xFF8A6A1E),
                    decorationThickness: 2,
                  )
                : null,
          ),
        );
        start = i;
      }
    }
    return TextSpan(style: style, children: spans);
  }

  @override
  Widget build(BuildContext context) {
    final ink = CardVisuals.ink(card.suit);
    final indexSize = minimal ? 13.0 : (compact ? 16.0 : 18.0);
    final pipSize = minimal ? 9.0 : (compact ? 10.0 : 11.0);

    final index = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          card.rank.symbol,
          style: AppType.serif(
            size: indexSize,
            weight: FontWeight.w700,
            color: ink,
            height: 1.0,
          ),
        ),
        const SizedBox(height: 2),
        SuitPip(suit: card.suit, size: pipSize, color: ink),
      ],
    );

    return Stack(
      children: [
        // One index, top left. A second, upside-down one at the foot
        // doubled every rank and pip without telling you anything new.
        Positioned(top: 7, left: 7, child: index),
        // The corner names the suit's role, and under it, in its own ink,
        // where a suggested card came from.
        if (!minimal && (showRole || sourceTag(card.source) != null))
          Positioned(
            top: 9,
            right: 9,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                if (showRole)
                  Text(
                    CardVisuals.suitRole(card.suit).toUpperCase(),
                    style: AppType.sans(
                      size: 9,
                      weight: FontWeight.w600,
                      letterSpacing: 1.1,
                      color: CardVisuals.inkMutedOnStock,
                    ),
                  ),
                if (sourceTag(card.source) case (final label, final color))
                  Padding(
                    padding: EdgeInsets.only(top: showRole ? 3 : 0),
                    child: Text(
                      label,
                      style: AppType.sans(
                        size: 8.5,
                        weight: FontWeight.w700,
                        letterSpacing: 1.1,
                        color: color,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        Positioned.fill(
          child: Padding(
            // Laid out from a fixed line, not centred: the pip and the
            // title's first line sit at the same height on every card,
            // however long the title runs.
            padding: EdgeInsets.fromLTRB(
              minimal ? 6 : 12,
              minimal ? 20 : (compact ? 35 : 42),
              minimal ? 6 : 12,
              minimal ? 20 : 10,
            ),
            child: Column(
              mainAxisAlignment: minimal
                  ? MainAxisAlignment.center
                  : MainAxisAlignment.start,
              children: [
                if (!minimal) ...[
                  if (card.source == CardSource.forged)
                    SizedBox(
                      height: compact ? 20 : 24,
                      child: FittedBox(child: Text(card.emoji)),
                    )
                  else
                    SuitPip(
                      suit: card.suit,
                      size: compact ? 20 : 24,
                      color: ink,
                    ),
                  SizedBox(height: compact ? 8 : 10),
                ],
                Text.rich(
                  marked(
                    card.title,
                    highlight,
                    AppType.serif(
                      size: minimal ? 10.5 : (compact ? 13.5 : 15),
                      weight: FontWeight.w500,
                      color: CardVisuals.inkBlack,
                      height: 1.15,
                    ),
                  ),
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                if (!minimal && card.subtitle.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    card.subtitle,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppType.sans(
                      size: compact ? 10.5 : 11,
                      color: CardVisuals.inkMutedOnStock,
                      height: 1.3,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// The printed tag for a card that did not come from the starter deck.
(String, Color)? sourceTag(CardSource source) => switch (source) {
  CardSource.repo => ('YOUR REPO', const Color(0xFF2E6B4F)),
  CardSource.loot => ('FOLLOW-UP', const Color(0xFFA16207)),
  CardSource.skill => ('SKILL', const Color(0xFF6D28D9)),
  CardSource.forged => ('FORGED', CardVisuals.inkMutedOnStock),
  CardSource.deck => null,
};

/// A slow band of light across a skill card, like a foil print.
///
/// The band is a repeating gradient slid by exactly one repeat per cycle,
/// so the loop has no seam. Each card gets its own speed, angle and start
/// from [seed], so a row of skill cards never shines in step.
class _FoilSheen extends StatefulWidget {
  final int seed;
  const _FoilSheen({required this.seed});

  @override
  State<_FoilSheen> createState() => _FoilSheenState();
}

class _FoilSheenState extends State<_FoilSheen>
    with SingleTickerProviderStateMixin {
  late final int _s = widget.seed & 0x7fffffff;
  late final _c = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: 4200 + (_s % 7) * 380),
  )..repeat();
  // Where in the loop this card starts, how broad its band is, and which
  // of the foil tints it catches. The angle is the same on every card.
  late final double _phase = (_s % 1000) / 1000;
  late final double _width = 0.08 + ((_s ~/ 7) % 5) * 0.025;
  late final (Color, Color) _tint = _tints[(_s ~/ 35) % _tints.length];

  static const _tints = [
    (Color(0xFFB794F4), Color(0xFF81E6D9)), // violet to teal
    (Color(0xFFF6AD55), Color(0xFFF687B3)), // amber to rose
    (Color(0xFF90CDF4), Color(0xFFB794F4)), // sky to violet
    (Color(0xFF9AE6B4), Color(0xFF90CDF4)), // mint to sky
  ];

  // Reduced motion: it holds still.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      _c.stop();
    } else if (!_c.isAnimating) {
      _c.repeat();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // One repeat of the pattern spans this much of the card, corner to
    // corner; the band itself takes up the middle of it.
    const period = Offset(2.6, 2.6 * 0.8);
    final (a, b) = _tint;
    final w = _width;
    return IgnorePointer(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(CardVisuals.cardRadius),
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, _) {
            final v = (_c.value + _phase) % 1;
            final start = const Offset(-1.3, -1.3) + period * v;
            final end = start + period;
            return DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment(start.dx, start.dy),
                  end: Alignment(end.dx, end.dy),
                  tileMode: TileMode.repeated,
                  colors: [
                    Colors.transparent,
                    a.withValues(alpha: 0.18),
                    Colors.white.withValues(alpha: 0.3),
                    b.withValues(alpha: 0.16),
                    Colors.transparent,
                  ],
                  stops: [
                    0.5 - 1.6 * w,
                    0.5 - 0.6 * w,
                    0.5,
                    0.5 + 0.6 * w,
                    0.5 + 1.6 * w,
                  ],
                ),
                border: Border.all(
                  color: const Color(0xFF8B5CF6).withValues(alpha: 0.5),
                  width: 1.2,
                ),
                borderRadius: BorderRadius.circular(CardVisuals.cardRadius),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// A warm ring that breathes on a card the dealer just put in your hand.
class _FreshGlow extends StatefulWidget {
  /// The halo is drawn behind the card; the ring on top of it.
  final bool halo;
  const _FreshGlow({required this.halo});

  @override
  State<_FreshGlow> createState() => _FreshGlowState();
}

class _FreshGlowState extends State<_FreshGlow>
    with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  )..repeat(reverse: true);

  // Reduced motion: it holds still.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      _c.stop();
    } else if (!_c.isAnimating) {
      _c.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) {
          final t = Curves.easeInOut.transform(_c.value);
          return Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(CardVisuals.cardRadius),
              border: widget.halo
                  ? null
                  : Border.all(
                      color: CardVisuals.gold.withValues(alpha: 0.55 + t * 0.4),
                      width: 1.6,
                    ),
              boxShadow: widget.halo
                  ? [
                      BoxShadow(
                        color: CardVisuals.gold.withValues(
                          alpha: 0.25 + t * 0.3,
                        ),
                        blurRadius: 10 + t * 10,
                        spreadRadius: 1 + t * 2,
                      ),
                    ]
                  : null,
            ),
          );
        },
      ),
    );
  }
}

class _OrderMark extends StatelessWidget {
  final int number;

  const _OrderMark({required this.number});

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      key: ValueKey(number),
      tween: Tween(begin: 0.4, end: 1.0),
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutBack,
      builder: (context, s, child) => Transform.scale(scale: s, child: child),
      child: _mark(),
    );
  }

  Widget _mark() {
    return Container(
      width: 22,
      height: 22,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: CardVisuals.inkRed,
        shape: BoxShape.circle,
        border: Border.all(color: CardVisuals.stock, width: 1.5),
      ),
      child: Text(
        '$number',
        style: AppType.serif(
          size: 12,
          weight: FontWeight.w700,
          color: CardVisuals.stock,
          height: 1.0,
        ),
      ),
    );
  }
}

/// A small static card used in the play slots on the felt.
class MiniCard extends StatelessWidget {
  final PromptCard card;
  final double width;

  const MiniCard({super.key, required this.card, this.width = 84});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: width * 1.4,
      decoration: BoxDecoration(
        color: CardVisuals.stock,
        borderRadius: BorderRadius.circular(CardVisuals.cardRadius - 1),
        border: Border.all(color: CardVisuals.stockEdge, width: 0.8),
        boxShadow: CardVisuals.cardShadow(),
      ),
      child: CardFace(card: card, minimal: true),
    );
  }
}

/// One played step in the run header: a card index and its status.
class PlayedStepTile extends StatelessWidget {
  final PromptCard card;
  final CardExecutionStatus status;
  final String? resultBadge;

  const PlayedStepTile({
    super.key,
    required this.card,
    required this.status,
    this.resultBadge,
  });

  @override
  Widget build(BuildContext context) {
    final ink = CardVisuals.ink(card.suit);
    final pending = status == CardExecutionStatus.pending;

    final statusText = switch (status) {
      CardExecutionStatus.running => 'running',
      CardExecutionStatus.completed => resultBadge ?? 'done',
      CardExecutionStatus.failed => 'failed',
      _ => 'queued',
    };
    final statusColor = switch (status) {
      CardExecutionStatus.failed => const Color(0xFFE8857D),
      CardExecutionStatus.running => CardVisuals.chalk,
      _ => CardVisuals.chalkMuted,
    };

    return Opacity(
      opacity: pending ? 0.5 : 1.0,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 24,
            height: 34,
            padding: const EdgeInsets.only(top: 3),
            decoration: BoxDecoration(
              color: CardVisuals.stock,
              borderRadius: BorderRadius.circular(3),
            ),
            child: Column(
              children: [
                Text(
                  card.rank.symbol,
                  style: AppType.serif(
                    size: 11,
                    weight: FontWeight.w700,
                    color: ink,
                    height: 1.0,
                  ),
                ),
                const SizedBox(height: 2),
                SuitPip(suit: card.suit, size: 8, color: ink),
              ],
            ),
          ),
          const SizedBox(width: 9),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                card.title,
                style: AppType.serif(
                  size: 13.5,
                  weight: FontWeight.w500,
                  color: CardVisuals.chalk,
                ),
              ),
              const SizedBox(height: 2),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (status == CardExecutionStatus.running) ...[
                    SizedBox(
                      width: 8,
                      height: 8,
                      child: CircularProgressIndicator(
                        strokeWidth: 1.4,
                        color: CardVisuals.chalk,
                      ),
                    ),
                    const SizedBox(width: 5),
                  ],
                  Text(
                    statusText,
                    style: AppType.mono(size: 10.5, color: statusColor),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}
