part of 'card_hand.dart';

/// A let-go card gliding back to where it belongs, settling with a little
/// overshoot as its shadow comes down.
class _HomeFlight extends StatefulWidget {
  final Rect from;
  final Rect to;

  /// Where home is now, when it can move during the flight.
  final Rect? Function()? target;
  final double lean;
  final Widget child;
  final VoidCallback onDone;
  final ValueChanged<_FlightRect>? onStart;

  const _HomeFlight({
    required this.from,
    required this.to,
    required this.lean,
    required this.child,
    required this.onDone,
    this.target,
    this.onStart,
  });

  @override
  State<_HomeFlight> createState() => _HomeFlightState();
}

/// A flight whose current spot can be caught mid-air.
mixin _FlightRect<T extends StatefulWidget> on State<T> {
  Rect get rect;
}

class _HomeFlightState extends State<_HomeFlight>
    with SingleTickerProviderStateMixin, _FlightRect {
  late final _c = AnimationController(
    vsync: this,
    duration: Duration(
      milliseconds:
          (260 + (widget.from.center - widget.to.center).distance * 0.35)
              .clamp(260, 520)
              .round(),
    ),
  );

  /// Where the card is on screen this frame.
  @override
  late Rect rect = widget.from;

  @override
  void initState() {
    super.initState();
    widget.onStart?.call(this);
    _c.forward().whenComplete(() {
      if (mounted) widget.onDone();
    });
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
        builder: (context, child) {
          final p = Curves.easeOutBack.transform(_c.value);
          final s = Curves.easeOutCubic.transform(_c.value);
          final to = widget.target?.call() ?? widget.to;
          final rect = this.rect = Rect.lerp(widget.from, to, p)!;
          return Stack(
            children: [
              Positioned.fromRect(
                rect: rect,
                child: Transform.rotate(
                  angle: widget.lean * (1 - s),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(
                        CardVisuals.cardRadius,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(
                            alpha: 0.38 * (1 - s) + 0.08,
                          ),
                          blurRadius: 26 * (1 - s) + 6,
                          offset: Offset(0, 16 * (1 - s) + 2),
                        ),
                      ],
                    ),
                    child: FittedBox(child: child),
                  ),
                ),
              ),
            ],
          );
        },
        child: Material(type: MaterialType.transparency, child: widget.child),
      ),
    );
  }
}

class _MorphFlight extends StatefulWidget {
  final Rect from;
  final Rect? Function() to;
  final Widget fromChild;
  final Widget toChild;
  final double fromAngle;
  final double Function()? toAngle;
  final double fromRadius;
  final double toRadius;

  /// Starts by pressing the card into the table, as if just thrown down.
  final bool slam;
  final VoidCallback onDone;
  final ValueChanged<_FlightRect>? onStart;

  const _MorphFlight({
    required this.from,
    required this.to,
    required this.fromChild,
    required this.toChild,
    required this.fromAngle,
    required this.toAngle,
    required this.fromRadius,
    required this.toRadius,
    required this.onDone,
    this.slam = false,
    this.onStart,
  });

  @override
  State<_MorphFlight> createState() => _MorphFlightState();
}

class _MorphFlightState extends State<_MorphFlight>
    with SingleTickerProviderStateMixin, _FlightRect {
  late final Rect _firstTo = widget.to() ?? widget.from;
  static const _slamMs = 170;
  late final int _travelMs =
      (380 + (widget.from.center - _firstTo.center).distance * 0.25)
          .clamp(380, 560)
          .round();
  late final _c = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: _travelMs + (widget.slam ? _slamMs : 0)),
  );

  /// The share of the flight spent pressing the card into the table.
  late final double _press = widget.slam ? _slamMs / (_travelMs + _slamMs) : 0;

  @override
  late Rect rect = widget.from;

  @override
  void initState() {
    super.initState();
    if (widget.slam) HapticFeedback.mediumImpact();
    widget.onStart?.call(this);
    _c.forward().whenComplete(() {
      if (mounted) widget.onDone();
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  /// The card meeting the table: it squashes down as its shadow tightens,
  /// springs back, and a ring of dust puffs out from under it.
  Widget _buildSlam(double p) {
    final squash = math.sin(math.min(p / 0.55, 1) * math.pi);
    final scale = 1.0 - 0.075 * squash;
    final from = widget.from;
    final ring = Curves.easeOutCubic.transform(p);
    return Stack(
      children: [
        Positioned.fromRect(
          rect: from.inflate(from.shortestSide * 0.5),
          child: CustomPaint(
            painter: _DustRing(progress: ring, card: from.size),
          ),
        ),
        Positioned.fromRect(
          rect: from,
          child: Transform.rotate(
            angle: widget.fromAngle,
            child: Transform.scale(
              scale: scale,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(widget.fromRadius),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(
                        alpha: 0.42 - 0.22 * squash,
                      ),
                      blurRadius: 24 - 20 * squash,
                      offset: Offset(0, 14 - 12 * squash),
                    ),
                  ],
                ),
                child: _fit(widget.fromChild, from.size, from.size, 1),
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// [child] drawn at its own [size], scaled uniformly to fit inside the
  /// moving box and centred in it: never stretched, never clipped, and with
  /// no box of its own, so only the card (or chip) itself is ever seen.
  Widget _fit(Widget child, Size size, Size box, double opacity) {
    if (opacity <= 0) return const SizedBox.shrink();
    final scale = math.min(box.width / size.width, box.height / size.height);
    return Opacity(
      opacity: opacity,
      child: OverflowBox(
        minWidth: 0,
        minHeight: 0,
        maxWidth: double.infinity,
        maxHeight: double.infinity,
        child: Transform.scale(
          scale: scale,
          child: SizedBox.fromSize(size: size, child: child),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) {
          if (_c.value < _press) return _buildSlam(_c.value / _press);
          final v = _press == 0 ? _c.value : (_c.value - _press) / (1 - _press);
          final to = widget.to() ?? _firstTo;
          final toAngle = widget.toAngle?.call() ?? 0;

          // One box: the chip's own white box grows into the card (or the
          // card shrinks into the chip). Only what is printed on it changes,
          // the chip's label early, the card's face late, once the box
          // already has the card's shape, so nothing is ever stretched.
          final cardFirst = widget.from.height > widget.from.width;
          final cardRect = cardFirst ? widget.from : to;
          final chipRect = cardFirst ? to : widget.from;
          final cardChild = cardFirst ? widget.fromChild : widget.toChild;
          final chipChild = cardFirst ? widget.toChild : widget.fromChild;
          final cardAngle = cardFirst ? widget.fromAngle : toAngle;

          // k runs 0 (chip) to 1 (card), whichever way it is travelling.
          // One eased clock for position, hop and shadow alike, so the
          // card lands in a single motion with no late settle.
          final t = Curves.easeOutCubic.transform(v);
          final k = cardFirst ? 1 - t : t;
          final air = math.sin(t * math.pi);
          final box = Rect.lerp(
            chipRect,
            cardRect,
            k,
          )!.shift(Offset(0, -air * 24));
          rect = box;

          final chipFace = 1 - (k / 0.3).clamp(0.0, 1.0);
          final cardFace = Curves.easeOut.transform(
            ((k - 0.55) / 0.35).clamp(0.0, 1.0),
          );

          // Near the hand the card is tucked behind the dock like the cards
          // resting there, so it is cut at the dock's top edge; the cut slides
          // away as it leaves, so it comes out from under the bar.
          final dock = CardAnchors.dockTop();
          final cut = dock == null
              ? double.infinity
              : dock + (1 - k) * math.max(0, chipRect.bottom + 40 - dock) * 2.2;
          return Material(
            type: MaterialType.transparency,
            child: ClipRect(
              clipper: _CutBelow(cut),
              child: Stack(
                children: [
                  Positioned.fromRect(
                    rect: box,
                    child: Transform.rotate(
                      angle: cardAngle * k,
                      child: Container(
                        clipBehavior: Clip.antiAlias,
                        decoration: BoxDecoration(
                          color: Color.lerp(Colors.white, CardVisuals.stock, k),
                          borderRadius: BorderRadius.circular(
                            lerpDouble(5, CardVisuals.cardRadius, k)!,
                          ),
                          border: Border.all(
                            color: CardVisuals.stockEdge,
                            width: lerpDouble(1, 0.8, k)!,
                          ),
                          // None at the chip end (the chip sits flat in the
                          // composer), the card's resting shadow at the card end,
                          // and a lift in between.
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(
                                alpha: 0.28 * k + 0.2 * air,
                              ),
                              blurRadius: 2 * k + 20 * air,
                              offset: Offset(0, 1 * k + 11 * air),
                            ),
                          ],
                        ),
                        child: Stack(
                          clipBehavior: Clip.none,
                          children: [
                            // The chip's label, at its own size, pinned left.
                            if (chipFace > 0)
                              Positioned(
                                left: 0,
                                top: 0,
                                child: Opacity(
                                  opacity: chipFace,
                                  child: SizedBox.fromSize(
                                    size: chipRect.size,
                                    child: chipChild,
                                  ),
                                ),
                              ),
                            if (cardFace > 0)
                              Positioned.fill(
                                child: Opacity(
                                  opacity: cardFace,
                                  child: _fit(
                                    cardChild,
                                    cardRect.size,
                                    box.size,
                                    1,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Clips away everything below [y] (global, as overlays are full screen).
class _CutBelow extends CustomClipper<Rect> {
  final double y;
  const _CutBelow(this.y);

  @override
  Rect getClip(Size size) =>
      Rect.fromLTRB(0, 0, size.width, y.clamp(0, size.height).toDouble());

  @override
  bool shouldReclip(_CutBelow old) => old.y != y;
}

/// A soft ring pushed out across the felt by a card landing hard.
class _DustRing extends CustomPainter {
  final double progress;
  final Size card;
  const _DustRing({required this.progress, required this.card});

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0 || progress >= 1) return;
    final center = size.center(Offset.zero);
    final grow = 1 + progress * 0.28;
    final rect = Rect.fromCenter(
      center: center,
      width: card.width * grow + 10,
      height: card.height * grow + 10,
    );
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5 * (1 - progress) + 0.5
      ..color = CardVisuals.chalk.withValues(alpha: 0.32 * (1 - progress))
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2);
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(12)),
      paint,
    );
  }

  @override
  bool shouldRepaint(_DustRing old) => old.progress != progress;
}
