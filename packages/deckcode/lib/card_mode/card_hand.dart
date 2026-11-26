import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show ImageFilter, lerpDouble;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:deckcode/theme/app_type.dart';
import 'package:deckcode/theme/deck_icons.dart';
import 'card_deck.dart';
import 'card_visuals.dart';
import 'playing_card.dart';

/// The fanned hand at the bottom of the table, with the deck it draws from
/// on the left and the discard pile on the right.
class CardHand extends StatefulWidget {
  final List<PromptCard> cards;
  final List<String> selectedCardIds;
  final bool isDisabled;
  final bool isCompactDock;

  /// Sit on the dock below, over the transcript (rather than on the open
  /// table), with a caption line that appears while hovered.
  final bool peek;

  /// With [peek]: tuck down so only the card tops show, rising on hover.
  /// Used while the agent works, to give its output the room.
  final bool sunk;
  final ValueChanged<PromptCard> onCardTapped;
  final VoidCallback onRedraw;
  final VoidCallback onSort;
  final VoidCallback? onForgeCard;

  /// Cards the dealer just put down.
  final Set<String> freshCardIds;

  /// Cards left in the draw pile, and how many times the discard pile has
  /// gone back into it.
  final int deckLeft;
  final int reshuffles;
  final VoidCallback? onOpenDeck;

  /// Which deck this is, shown under the pile so you can switch it there.
  final Widget? deckPicker;
  final ValueChanged<PromptCard>? onDiscard;
  final ValueChanged<PromptCard>? onSeen;

  /// Tells the owner which card is under the pointer, for keyboard swaps.
  final ValueChanged<PromptCard?>? onHoverChanged;

  /// Tells the owner when a [peek] hand rises or settles back down.
  final ValueChanged<bool>? onRaisedChanged;

  const CardHand({
    super.key,
    required this.cards,
    required this.selectedCardIds,
    this.isDisabled = false,
    this.isCompactDock = false,
    this.peek = false,
    this.sunk = false,
    required this.onCardTapped,
    required this.onRedraw,
    required this.onSort,
    this.onForgeCard,
    this.freshCardIds = const {},
    this.deckLeft = 20,
    this.reshuffles = 0,
    this.onOpenDeck,
    this.deckPicker,
    this.onDiscard,
    this.onSeen,
    this.onHoverChanged,
    this.onRaisedChanged,
  });

  /// Room to leave under content that a [peek] hand overlaps, sunk or not.
  static const sunkReserve = 96.0;
  static const restReserve = 200.0;

  /// How far a [peek] hand reaches down behind the dock it rests on, so the
  /// cards read as tucked under it rather than floating above it.
  static const tuck = 18.0;

  @override
  State<CardHand> createState() => _CardHandState();
}

/// A card on its way out of the hand: into the discard pile, or up onto the
/// table when it was played.
class _Leaving {
  final PromptCard card;
  final double left;
  final double bottom;
  final double angle;
  final bool played;

  /// Size at the start relative to a hand card; a card leaving from a play
  /// slot starts smaller.
  final double scale;

  const _Leaving({
    required this.card,
    required this.left,
    required this.bottom,
    required this.angle,
    required this.played,
    this.scale = 1,
  });
}

class _CardHandState extends State<CardHand>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  int? _hoveredIndex;
  bool _reaching = false;

  late final AnimationController _dealController = AnimationController(
    vsync: this,
  );

  /// A slow shared clock for the resting hand's breathing.
  late final AnimationController _idle = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 5200),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (still) {
      _idle.stop();
    } else if (!_idle.isAnimating) {
      _idle.repeat();
    }
  }

  late final AnimationController _leaveController = AnimationController(
    vsync: this,
  )..addStatusListener(_onLeaveStatus);
  late final AnimationController _shuffleController = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  /// Cards dealing in right now, in the order they leave the deck.
  Map<String, int> _arriving = {};
  List<_Leaving> _leaving = const [];
  final _lastPlace = <String, ({double left, double bottom, double angle})>{};
  final _droppedOnPile = <String>{};
  PromptCard? _pileTop;
  Timer? _dealDelay;
  Timer? _hoverClear;
  Timer? _burnDelay;

  /// Bumped each time a card lands in the discard pile, so it can flare.
  int _burns = 0;

  /// The card that was dropped straight onto the pile, sinking into it.
  PromptCard? _swallowed;
  final _stageKey = GlobalKey();
  double? _stageWidth;

  /// How much of a resting card shows in [CardHand.peek] mode.
  static const peekHeight = 78.0;

  /// Piles are drawn smaller than hand cards; a little larger on the dock,
  /// where they are the only way to see the deck.
  double get pileScale => widget.peek ? 0.92 : 0.56;
  static const pileInset = 18.0;
  static const pileBottom = 34.0;

  bool get _lowered => widget.peek && widget.sunk && !_reaching;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _deal(widget.cards);
  }

  /// A window that loses focus mid-hover may never hear the pointer leave,
  /// which would leave a card stuck raised; settle the hand instead.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) return;
    _hoverClear?.cancel();
    if (_hoveredIndex == null && !_reaching) return;
    setState(() {
      _hoveredIndex = null;
      _reaching = false;
    });
    widget.onHoverChanged?.call(null);
    widget.onRaisedChanged?.call(false);
  }

  void _deal(List<PromptCard> cards, {Duration delay = Duration.zero}) {
    if (cards.isEmpty) return;
    _arriving = {for (final (i, c) in cards.indexed) c.id: i};
    _dealController
      ..duration = Duration(milliseconds: 340 + 90 * cards.length)
      ..value = 0;
    _dealDelay?.cancel();
    _dealDelay = Timer(delay, () {
      if (mounted) _dealController.forward(from: 0);
    });
  }

  void _onLeaveStatus(AnimationStatus status) {
    if (status != AnimationStatus.completed) return;
    setState(() => _leaving = const []);
  }

  @override
  void didUpdateWidget(CardHand oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.reshuffles != oldWidget.reshuffles) {
      _pileTop = null;
      _shuffleController.forward(from: 0);
    }
    final oldIds = {for (final c in oldWidget.cards) c.id};
    final newIds = {for (final c in widget.cards) c.id};
    final removed = oldWidget.cards.where((c) => !newIds.contains(c.id));
    final added = widget.cards.where((c) => !oldIds.contains(c.id)).toList();
    if (removed.isEmpty && added.isEmpty) return;
    _hoveredIndex = null;

    final leaving = <_Leaving>[];
    for (final c in removed) {
      final discarded = CardAnchors._discarding.remove(c.id);
      final fromSlot = CardAnchors._discardFrom.remove(c.id);
      if (_droppedOnPile.remove(c.id)) continue;
      final at = _lastPlace[c.id];
      if (at == null) continue;
      if (widget.selectedCardIds.contains(c.id)) continue;
      final slotted = oldWidget.selectedCardIds.contains(c.id);
      final from = discarded && fromSlot != null ? _stageLocal(fromSlot) : null;
      leaving.add(
        from ??
            _Leaving(
              card: c,
              left: at.left,
              bottom: at.bottom,
              angle: at.angle,
              played: slotted && !discarded,
            ),
      );
    }
    for (final c in removed) {
      _lastPlace.remove(c.id);
    }
    if (leaving.isNotEmpty) {
      _leaving = leaving;
      final duration = Duration(milliseconds: 320 + 70 * leaving.length);
      _leaveController
        ..duration = duration
        ..forward(from: 0);
      // A thrown card reaches the burn slot about halfway through its flight.
      if (leaving.any((l) => !l.played)) {
        _burnDelay?.cancel();
        _burnDelay = Timer(duration * 0.5, () {
          if (mounted) {
            setState(() {
              _swallowed = null;
              _burns++;
            });
          }
        });
      }
    }
    _deal([
      for (final c in added)
        if (!oldWidget.selectedCardIds.contains(c.id)) c,
    ], delay: Duration(milliseconds: leaving.isEmpty ? 0 : 140));
  }

  /// A card's on-screen rect, in the stage's left/bottom terms at hand size.
  _Leaving? _stageLocal(({PromptCard card, Rect rect}) from) {
    final stage = _stageKey.currentContext?.findRenderObject();
    if (stage is! RenderBox || !stage.hasSize) return null;
    final origin = stage.localToGlobal(Offset.zero);
    final size = widget.isCompactDock
        ? const Size(PlayingCard.compactWidth, PlayingCard.compactHeight)
        : const Size(PlayingCard.standardWidth, PlayingCard.standardHeight);
    final center = from.rect.center - origin;
    return _Leaving(
      card: from.card,
      left: center.dx - size.width / 2,
      bottom: stage.size.height - center.dy - size.height / 2,
      angle: 0,
      played: false,
      scale: from.rect.width / size.width,
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _dealDelay?.cancel();
    _hoverClear?.cancel();
    _burnDelay?.cancel();
    _dealController.dispose();
    _idle.dispose();
    _leaveController.dispose();
    _shuffleController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cardCount = widget.cards.length;
    if (cardCount == 0 && _leaving.isEmpty) return const SizedBox.shrink();

    const fanAngle = 2.4;
    final totalAngle = (cardCount - 1) * fanAngle;
    final startAngle = -totalAngle / 2;

    final renderOrder = List<int>.generate(cardCount, (i) => i);
    if (_hoveredIndex != null && _hoveredIndex! < cardCount) {
      renderOrder
        ..remove(_hoveredIndex)
        ..add(_hoveredIndex!);
    }

    final hoveredCard = (_hoveredIndex != null && _hoveredIndex! < cardCount)
        ? widget.cards[_hoveredIndex!]
        : null;

    final cardWidth = widget.isCompactDock
        ? PlayingCard.compactWidth
        : PlayingCard.standardWidth;
    final cardHeight = widget.isCompactDock
        ? PlayingCard.compactHeight
        : PlayingCard.standardHeight;
    final stageHeight = _lowered
        ? peekHeight
        : (widget.isCompactDock ? 184.0 : 214.0);
    final showCaption = widget.peek && _reaching;

    final hand = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // While raised over the transcript, one line above the cards shows
        // the hovered card's prompt, or the hand's actions when no card is
        // under the pointer.
        AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          height: showCaption ? 30 : 0,
          // Laid out at full height and faded, never squeezed, so the line is
          // not clipped while the hand rises.
          child: OverflowBox(
            minHeight: 30,
            maxHeight: 30,
            alignment: Alignment.topCenter,
            child: IgnorePointer(
              ignoring: !showCaption,
              child: AnimatedOpacity(
                opacity: showCaption ? 1 : 0,
                duration: const Duration(milliseconds: 160),
                // Two fixed layers crossfading, not a switcher: hovering
                // across cards changes this faster than a switch can finish.
                child: Stack(
                  clipBehavior: Clip.none,
                  alignment: Alignment.center,
                  children: [
                    AnimatedOpacity(
                      opacity: hoveredCard == null ? 1 : 0,
                      duration: const Duration(milliseconds: 120),
                      child: IgnorePointer(
                        ignoring: hoveredCard != null,
                        child: _links(),
                      ),
                    ),
                    if (hoveredCard != null)
                      _HoverCaption(card: hoveredCard, index: _hoveredIndex!),
                  ],
                ),
              ),
            ),
          ),
        ),
        LayoutBuilder(
          builder: (context, constraints) {
            final maxWidth = constraints.maxWidth.isFinite
                ? constraints.maxWidth
                : 960.0;
            // On the dock, the piles sit on the felt either side of it, and
            // the fan stays within the dock's width so every card tucks under.
            final piles = maxWidth > (widget.peek ? 1000 : 760);
            final pileW = cardWidth * pileScale;
            final pileH = cardHeight * pileScale;
            final reserve = piles ? pileW + pileInset + 26 : 0.0;
            final fanRoom = widget.peek
                ? math.min(maxWidth - reserve * 2, 720.0)
                : maxWidth - reserve * 2;
            final idealSpread =
                (fanRoom - cardWidth - 48) / math.max(1, cardCount - 1);
            final stepX = idealSpread.clamp(
              58.0,
              widget.isCompactDock ? 116.0 : 132.0,
            );
            final resizing = _stageWidth != null && _stageWidth != maxWidth;
            _stageWidth = maxWidth;
            final geometry = _Geometry(
              resizing: resizing,
              centerX: maxWidth / 2,
              stepX: stepX,
              cardWidth: cardWidth,
              cardHeight: cardHeight,
              startAngle: startAngle,
              fanAngle: fanAngle,
              cardCount: cardCount,
              piles: piles,
              deck: Offset(pileInset + pileW / 2, pileBottom + pileH / 2),
              discard: Offset(
                maxWidth - pileInset - pileW / 2,
                pileBottom + pileH / 2,
              ),
            );

            // Only the height animates; the width follows the layout exactly,
            // so the piles stay put while a side panel opens or closes.
            return AnimatedContainer(
              key: _stageKey,
              duration: const Duration(milliseconds: 260),
              curve: Curves.easeOutCubic,
              height: stageHeight,
              constraints: BoxConstraints.tightFor(width: maxWidth),
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  if (piles) ...[
                    Positioned(
                      left: pileInset,
                      bottom: pileBottom,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _DeckPile(
                            width: pileW,
                            height: pileH,
                            left: widget.deckLeft,
                            dealing: _dealController,
                            onTap: widget.onOpenDeck,
                          ),
                          if (widget.deckPicker case final picker?) ...[
                            const SizedBox(height: 4),
                            picker,
                          ],
                        ],
                      ),
                    ),
                    Positioned(
                      right: pileInset,
                      bottom: pileBottom,
                      child: _DiscardPile(
                        width: pileW,
                        height: pileH,
                        top: _pileTop,
                        burns: _burns,
                        swallowed: _swallowed,
                        canAccept: (drag) =>
                            !widget.isDisabled && widget.onDiscard != null,
                        onAccept: (drag) {
                          final card = widget.cards
                              .where((c) => c.id == drag.cardId)
                              .firstOrNull;
                          if (card == null) return;
                          setState(() {
                            _droppedOnPile.add(card.id);
                            _swallowed = card;
                            _burns++;
                          });
                          widget.onDiscard?.call(card);
                        },
                      ),
                    ),
                  ],
                  if (piles)
                    AnimatedBuilder(
                      animation: _shuffleController,
                      builder: (context, _) => _buildShuffle(geometry),
                    ),
                  AnimatedBuilder(
                    animation: _leaveController,
                    builder: (context, _) => Stack(
                      clipBehavior: Clip.none,
                      children: [
                        for (final (i, l) in _leaving.indexed)
                          _buildLeavingCard(l, i, geometry),
                      ],
                    ),
                  ),
                  for (final i in renderOrder)
                    AnimatedBuilder(
                      key: ValueKey('hand_slot_${widget.cards[i].id}'),
                      animation: _dealController,
                      builder: (context, _) =>
                          _buildPositionedCard(index: i, g: geometry),
                    ),
                ],
              ),
            );
          },
        ),
        if (!widget.peek) ...[const SizedBox(height: 4), _links()],
      ],
    );

    if (!widget.peek) return hand;
    // The hand rests tucked behind the dock below it, so only the tops of
    // the cards show; hovering raises it.
    return MouseRegion(
      onEnter: (_) => _setReaching(true),
      onExit: (_) {
        _setReaching(false);
        if (_hoveredIndex != null) setState(() => _hoveredIndex = null);
      },
      child: hand,
    );
  }

  void _setReaching(bool value) {
    if (_reaching == value) return;
    setState(() => _reaching = value);
    widget.onRaisedChanged?.call(value);
  }

  // The blur sits only under the links themselves, not across the table.
  Widget _links() {
    return Center(child: _SoftBackdrop(child: _linkRow()));
  }

  Widget _linkRow() {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        TableLink(
          label: 'Redraw',
          shortcut: 'R',
          onTap: widget.isDisabled ? null : widget.onRedraw,
        ),
        const _Dot(),
        TableLink(
          label: 'Sort',
          shortcut: 'S',
          onTap: widget.isDisabled ? null : widget.onSort,
        ),
        if (widget.onForgeCard != null) ...[
          const _Dot(),
          TableLink(
            label: 'Forge a card',
            shortcut: 'F',
            onTap: widget.isDisabled ? null : widget.onForgeCard,
          ),
        ],
      ],
    );
  }

  /// The discard pile going back into the deck: a few backs arcing over.
  Widget _buildShuffle(_Geometry g) {
    final v = _shuffleController.value;
    if (v == 0 || v == 1) return const SizedBox.shrink();
    final w = g.cardWidth * pileScale;
    final h = g.cardHeight * pileScale;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        for (var i = 0; i < 5; i++)
          () {
            final start = i * 0.1;
            final t = ((v - start) / 0.6).clamp(0.0, 1.0);
            if (t == 0 || t == 1) return const SizedBox.shrink();
            final e = Curves.easeInOutCubic.transform(t);
            final x = lerpDouble(g.discard.dx, g.deck.dx, e)! - w / 2;
            final y =
                lerpDouble(g.discard.dy, g.deck.dy, e)! +
                math.sin(e * math.pi) * (70 + i * 8) -
                h / 2;
            return Positioned(
              left: x,
              bottom: y,
              child: Transform.rotate(
                angle: (1 - e) * 0.3 + e * -0.04 + math.sin(e * math.pi) * 0.5,
                child: _CardBack(width: w, height: h),
              ),
            );
          }(),
      ],
    );
  }

  /// Progress of one card's deal, staggered so they leave the deck in turn.
  double _dealProgress(String id) {
    final order = _arriving[id];
    if (order == null) return 1;
    final n = _arriving.length;
    final start = n <= 1 ? 0.0 : order / n * 0.5;
    return ((_dealController.value - start) / 0.5).clamp(0.0, 1.0);
  }

  Widget _buildLeavingCard(_Leaving l, int i, _Geometry g) {
    final n = _leaving.length;
    final start = n <= 1 ? 0.0 : i / n * 0.4;
    final raw = ((_leaveController.value - start) / 0.6).clamp(0.0, 1.0);
    final e = Curves.easeInOutCubic.transform(raw);
    final center = Offset(
      l.left + g.cardWidth / 2,
      l.bottom + g.cardHeight / 2,
    );

    Offset offset;
    double scale;
    double angle;
    double opacity;
    if (l.played) {
      offset = Offset(0, -150 * e);
      scale = 1 - 0.12 * e;
      angle = l.angle * (1 - e);
      opacity = 1 - e;
    } else if (g.piles) {
      final arc = math.sin(e * math.pi) * 40;
      offset = Offset(
        (g.discard.dx - center.dx) * e,
        -((g.discard.dy - center.dy) * e + arc),
      );
      // Into the burn slot: it shrinks into the hole and is gone.
      scale = lerpDouble(l.scale, pileScale * 0.35, e)!;
      angle = lerpDouble(l.angle, 8 + i * 3.0, e)!;
      opacity = 1 - Curves.easeIn.transform(((e - 0.55) / 0.45).clamp(0, 1));
    } else {
      offset = Offset(0, 70 * e);
      scale = 1;
      angle = l.angle;
      opacity = 1 - e;
    }

    return Positioned(
      key: ValueKey('leaving_${l.card.id}'),
      left: l.left,
      bottom: l.bottom,
      child: IgnorePointer(
        child: Opacity(
          opacity: opacity.clamp(0.0, 1.0),
          child: Transform.translate(
            offset: offset,
            child: Transform.rotate(
              angle: angle * math.pi / 180,
              child: Transform.scale(
                scale: scale,
                child: PlayingCard(card: l.card, compact: widget.isCompactDock),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPositionedCard({required int index, required _Geometry g}) {
    final card = widget.cards[index];
    final cardCount = g.cardCount;

    final isHovered = _hoveredIndex == index;
    final selectionIdx = widget.selectedCardIds.indexOf(card.id);
    final isSelected = selectionIdx != -1;
    final canSwap = isHovered && !_lowered && widget.onDiscard != null;

    final centerDelta = index - (cardCount - 1) / 2;
    final left = g.centerX + centerDelta * g.stepX - g.cardWidth / 2;
    final arcDrop = math.pow(centerDelta.abs(), 2) * 1.6;
    final hoverLift = isHovered ? 14.0 : 0.0;
    final sink = _lowered ? -98.0 : 0.0;
    final rest = 16.0 - arcDrop + (isSelected ? 24.0 : 0.0) + sink;
    final bottom = rest + hoverLift;
    final angle = (isHovered || isSelected)
        ? 0.0
        : g.startAngle + index * g.fanAngle;
    _lastPlace[card.id] = (left: left, bottom: bottom, angle: angle);
    CardAnchors.angles[card.id] = angle * math.pi / 180;

    final t = _dealProgress(card.id);
    final dealing = t < 1;
    final e = Curves.easeOutCubic.transform(t);

    Widget face = TableDraggable(
      data: CardDrag(card.id),
      enabled: !widget.isDisabled && !dealing,
      feedback: PlayingCard(card: card, compact: widget.isCompactDock),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          CardAnchor(
            id: card.id,
            child: PlayingCard(
              card: card,
              compact: widget.isCompactDock,
              isSelected: isSelected,
              isHovered: isHovered,
              fresh: widget.freshCardIds.contains(card.id),
              selectionOrder: isSelected ? selectionIdx + 1 : null,
              rotation: angle,
              onTap: widget.isDisabled || dealing
                  ? null
                  : () {
                      HapticFeedback.selectionClick();
                      widget.onCardTapped(card);
                    },
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 7,
            child: Center(
              child: AnimatedOpacity(
                opacity: canSwap ? 1 : 0,
                duration: const Duration(milliseconds: 120),
                child: IgnorePointer(
                  ignoring: !canSwap,
                  child: _SwapButton(
                    onTap: () => widget.onDiscard?.call(card),
                    onHover: () {
                      if (_hoveredIndex != index) {
                        setState(() => _hoveredIndex = index);
                      }
                    },
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );

    final breathes = !dealing && !isHovered && !isSelected;
    final phase = index * 1.7;
    final resting = face;
    face = AnimatedBuilder(
      animation: _idle,
      builder: (context, child) {
        final a = _idle.value * 2 * math.pi + phase;
        final k = breathes ? 1.0 : 0.0;
        return Transform.translate(
          offset: Offset(0, math.sin(a) * 1.6 * k),
          child: Transform.rotate(
            angle: math.sin(a * 0.5 + phase) * 0.008 * k,
            child: child,
          ),
        );
      },
      child: resting,
    );

    if (dealing) {
      if (g.piles) {
        // Off the top of the deck, along an arc, turning face up on the way.
        final center = Offset(
          left + g.cardWidth / 2,
          bottom + g.cardHeight / 2,
        );
        final arc = math.sin(e * math.pi) * 46;
        final flip =
            (1 - Curves.easeInOut.transform(((t - 0.08) / 0.62).clamp(0, 1))) *
            math.pi;
        face = Transform.translate(
          offset: Offset(
            (g.deck.dx - center.dx) * (1 - e),
            -((g.deck.dy - center.dy) * (1 - e) + arc),
          ),
          child: Transform.scale(
            scale: lerpDouble(pileScale, 1, e)!,
            child: Transform.rotate(
              angle: (1 - e) * -0.35,
              child: Transform(
                alignment: Alignment.center,
                transform: Matrix4.identity()
                  ..setEntry(3, 2, 0.0016)
                  ..rotateY(flip),
                child: flip > math.pi / 2
                    ? _CardBack(width: g.cardWidth, height: g.cardHeight)
                    : face,
              ),
            ),
          ),
        );
      } else {
        face = Opacity(
          opacity: e,
          child: Transform.translate(
            offset: Offset(0, (1 - e) * 40),
            child: face,
          ),
        );
      }
    }

    // The lift is padding inside the hover region, so the spot the card rose
    // from still counts as over it and the hover does not bounce between
    // neighbours.
    return AnimatedPositioned(
      duration: g.resizing ? Duration.zero : const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
      left: left,
      bottom: rest,
      child: MouseRegion(
        hitTestBehavior: HitTestBehavior.opaque,
        onEnter: (_) => _enterCard(index, card, dealing: dealing),
        onHover: (_) {
          if (_hoveredIndex != index) {
            _enterCard(index, card, dealing: dealing);
          }
        },
        onExit: (_) => _leaveCard(index),
        child: AnimatedPadding(
          duration: Duration(milliseconds: isHovered ? 240 : 180),
          curve: isHovered ? Curves.easeOutBack : Curves.easeOutCubic,
          padding: EdgeInsets.only(bottom: hoverLift),
          child: face,
        ),
      ),
    );
  }

  void _enterCard(int index, PromptCard card, {required bool dealing}) {
    if (dealing) return;
    _hoverClear?.cancel();
    if (_hoveredIndex == index) return;
    setState(() => _hoveredIndex = index);
    widget.onHoverChanged?.call(card);
    if (widget.freshCardIds.contains(card.id)) widget.onSeen?.call(card);
  }

  void _leaveCard(int index) {
    if (_hoveredIndex != index) return;
    _hoverClear?.cancel();
    _hoverClear = Timer(const Duration(milliseconds: 70), () {
      if (!mounted || _hoveredIndex != index) return;
      setState(() => _hoveredIndex = null);
      widget.onHoverChanged?.call(null);
    });
  }
}

class _Geometry {
  /// The stage is changing width this frame, so cards track it directly
  /// instead of easing behind it.
  final bool resizing;
  final double centerX;
  final double stepX;
  final double cardWidth;
  final double cardHeight;
  final double startAngle;
  final double fanAngle;
  final int cardCount;
  final bool piles;

  /// Pile centres, measured from the stage's left and bottom.
  final Offset deck;
  final Offset discard;

  const _Geometry({
    required this.resizing,
    required this.centerX,
    required this.stepX,
    required this.cardWidth,
    required this.cardHeight,
    required this.startAngle,
    required this.fanAngle,
    required this.cardCount,
    required this.piles,
    required this.deck,
    required this.discard,
  });
}

class _HoverCaption extends StatelessWidget {
  final PromptCard card;
  final int index;
  const _HoverCaption({required this.card, required this.index});

  /// On a solid pill, so it reads as the card's label rather than as text
  /// mixed into the transcript behind it.
  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 680),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
          decoration: BoxDecoration(
            color: Color.lerp(CardVisuals.feltDeep, Colors.black, 0.45),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: CardVisuals.chalk.withValues(alpha: 0.1)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.35),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: CardPromptLine(card: card, index: index),
        ),
      ),
    );
  }
}

/// A card's role and full prompt on one line.
class CardPromptLine extends StatelessWidget {
  final PromptCard card;
  final int? index;
  final TextAlign textAlign;

  const CardPromptLine({
    super.key,
    required this.card,
    this.index,
    this.textAlign = TextAlign.start,
  });

  @override
  Widget build(BuildContext context) {
    return Text.rich(
      TextSpan(
        children: [
          if (index case final i? when i < 9)
            TextSpan(
              text: '${i + 1}   ',
              style: AppType.mono(
                size: 11,
                color: CardVisuals.chalk.withValues(alpha: 0.3),
              ),
            ),
          TextSpan(
            text: '${CardVisuals.suitRole(card.suit).toUpperCase()}   ',
            style: AppType.sans(
              size: 9.5,
              weight: FontWeight.w600,
              letterSpacing: 1.2,
              color: CardVisuals.chalkFaint,
            ),
          ),
          TextSpan(
            text: card.prompt.replaceAll('\n', ' '),
            style: AppType.mono(size: 11.5, color: CardVisuals.chalkMuted),
          ),
        ],
      ),
      textAlign: textAlign,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
  }
}

class _CardBack extends StatelessWidget {
  final double width;
  final double height;
  const _CardBack({required this.width, required this.height});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: CardVisuals.stock,
        borderRadius: BorderRadius.circular(CardVisuals.cardRadius),
        border: Border.all(color: CardVisuals.stockEdge, width: 0.8),
        boxShadow: CardVisuals.cardShadow(lift: 1),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(CardVisuals.cardRadius),
        child: const CustomPaint(painter: CardBackPainter()),
      ),
    );
  }
}

/// The face-down deck. It thins as cards are drawn; tapping it opens the
/// whole deck to search and pull from.
class _DeckPile extends StatefulWidget {
  final double width;
  final double height;
  final int left;
  final Animation<double> dealing;
  final VoidCallback? onTap;

  const _DeckPile({
    required this.width,
    required this.height,
    required this.left,
    required this.dealing,
    required this.onTap,
  });

  @override
  State<_DeckPile> createState() => _DeckPileState();
}

class _DeckPileState extends State<_DeckPile> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null;
    final hot = _hovered && enabled;
    final layers = widget.left == 0 ? 1 : (widget.left / 4).ceil().clamp(1, 5);
    return Tooltip(
      message:
          '${widget.left} ${widget.left == 1 ? 'card' : 'cards'} left. Open '
          'the deck to find any card. (B)',
      waitDuration: const Duration(milliseconds: 500),
      child: MouseRegion(
        cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          onTap: enabled
              ? () {
                  HapticFeedback.lightImpact();
                  widget.onTap!();
                }
              : null,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: widget.width + 8,
                height: widget.height + 12,
                child: AnimatedBuilder(
                  animation: widget.dealing,
                  builder: (context, _) {
                    final busy =
                        widget.dealing.isAnimating &&
                        widget.dealing.value < 0.7;
                    final riffle = busy
                        ? math.sin(widget.dealing.value * math.pi * 10) * 1.4
                        : 0.0;
                    return Stack(
                      clipBehavior: Clip.none,
                      children: [
                        for (var i = 0; i < layers; i++)
                          AnimatedPositioned(
                            key: ValueKey('deck_layer_$i'),
                            duration: const Duration(milliseconds: 200),
                            curve: Curves.easeOutBack,
                            left:
                                2.0 + i * 0.8 + (i == layers - 1 ? riffle : 0),
                            top:
                                10.0 -
                                i * 2.2 -
                                (i == layers - 1 && hot ? 6 : 0),
                            child: Transform.rotate(
                              angle: i == layers - 1 && hot ? -0.06 : 0,
                              child: Opacity(
                                opacity: widget.left == 0 ? 0.3 : 1,
                                child: _CardBack(
                                  width: widget.width,
                                  height: widget.height,
                                ),
                              ),
                            ),
                          ),
                      ],
                    );
                  },
                ),
              ),
              const SizedBox(height: 6),
              _PileLabel(
                label: widget.left == 0 ? 'Empty' : '${widget.left} left',
                shortcut: 'B',
                active: hot,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Where thrown-away cards land. Drop a card here to swap it out.
///
/// It wakes up while a card is being dragged (the outline starts to march
/// and the ember breathes), leans in when the card is over it, and flares
/// each time a card goes in.
class _DiscardPile extends StatefulWidget {
  final double width;
  final double height;
  final PromptCard? top;

  /// Goes up by one per discarded card; each bump plays the burn.
  final int burns;

  /// A card dropped right on the pile, drawn sinking into the slot.
  final PromptCard? swallowed;
  final bool Function(CardDrag drag) canAccept;
  final ValueChanged<CardDrag> onAccept;

  const _DiscardPile({
    required this.width,
    required this.height,
    required this.top,
    required this.burns,
    required this.swallowed,
    required this.canAccept,
    required this.onAccept,
  });

  @override
  State<_DiscardPile> createState() => _DiscardPileState();
}

class _DiscardPileState extends State<_DiscardPile>
    with TickerProviderStateMixin {
  // Marching outline and breathing ember while a drag is on.
  late final AnimationController _idle = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );
  // One flare per discarded card.
  late final AnimationController _burn = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 620),
  );
  // Fades and lifts the pile in the first time it shows.
  late final AnimationController _enter = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
  )..forward();
  bool _hovered = false;

  @override
  void initState() {
    super.initState();
    CardAnchors.dragging.addListener(_syncIdle);
    _syncIdle();
  }

  void _syncIdle() {
    if (CardAnchors.dragging.value) {
      if (!_idle.isAnimating) _idle.repeat();
    } else {
      _idle.stop();
    }
  }

  @override
  void didUpdateWidget(_DiscardPile old) {
    super.didUpdateWidget(old);
    if (widget.burns != old.burns) _burn.forward(from: 0);
  }

  @override
  void dispose() {
    CardAnchors.dragging.removeListener(_syncIdle);
    _idle.dispose();
    _burn.dispose();
    _enter.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final width = widget.width;
    final height = widget.height;
    return Tooltip(
      message:
          'Drag a card here to discard it. You draw a new one in its '
          'place.',
      waitDuration: const Duration(milliseconds: 500),
      child: MouseRegion(
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: DragTarget<CardDrag>(
          onWillAcceptWithDetails: (d) => widget.canAccept(d.data),
          onAcceptWithDetails: (d) {
            HapticFeedback.mediumImpact();
            widget.onAccept(d.data);
          },
          builder: (context, candidates, rejected) {
            final over = candidates.isNotEmpty;
            final warn = rejected.isNotEmpty;
            return ValueListenableBuilder<bool>(
              valueListenable: CardAnchors.dragging,
              builder: (context, armed, _) {
                // How awake the pile is: resting, hovered, armed, card over.
                final target = over
                    ? 1.0
                    : armed
                    ? 0.55
                    : _hovered
                    ? 0.28
                    : 0.0;
                return TweenAnimationBuilder<double>(
                  tween: Tween(end: target),
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOutCubic,
                  builder: (context, heat, _) => AnimatedBuilder(
                    animation: Listenable.merge([_idle, _burn, _enter]),
                    builder: (context, _) => _paint(
                      width: width,
                      height: height,
                      heat: heat,
                      over: over,
                      armed: armed,
                      warn: warn,
                    ),
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }

  Widget _paint({
    required double width,
    required double height,
    required double heat,
    required bool over,
    required bool armed,
    required bool warn,
  }) {
    final b = _burn.value;
    final burning = _burn.isAnimating;
    final idle = _idle.value;
    final breathe = armed && !over
        ? 0.12 * (0.5 + 0.5 * math.sin(idle * math.pi * 2))
        : 0.0;
    // The flare runs hot, then cools back to wherever the pile was.
    final flare = burning ? math.pow(1 - b, 1.6).toDouble() : 0.0;
    final glow = math.max(heat + breathe, flare).clamp(0.0, 1.0);

    // The slot dips as a card goes in, then springs back.
    final dip = burning
        ? (b < 0.22
              ? -0.16 * Curves.easeOut.transform(b / 0.22)
              : -0.16 * (1 - Curves.elasticOut.transform((b - 0.22) / 0.78)))
        : 0.0;
    final slotScale = 1 + 0.06 * heat + (over ? 0.04 : 0) + dip;

    final enter = Curves.easeOutCubic.transform(_enter.value);
    final swallowed = widget.swallowed;

    return Opacity(
      opacity: enter,
      child: Transform.translate(
        offset: Offset(0, 14 * (1 - enter)),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Transform.scale(
              scale: 1 + 0.06 * (over ? 1 : 0) * heat,
              child: SizedBox(
                width: width + 6,
                height: height + 6,
                child: Stack(
                  clipBehavior: Clip.none,
                  alignment: Alignment.center,
                  children: [
                    CustomPaint(
                      size: Size(width, height),
                      painter: _PileOutlinePainter(
                        strength: heat,
                        warn: warn,
                        phase: armed ? idle * 8 : 0,
                      ),
                    ),
                    if (widget.top case final card?)
                      Transform.rotate(
                        angle: 0.12,
                        child: IgnorePointer(
                          child: SizedBox(
                            width: width,
                            height: height,
                            child: FittedBox(child: PlayingCard(card: card)),
                          ),
                        ),
                      )
                    else ...[
                      if (burning)
                        IgnorePointer(
                          child: CustomPaint(
                            size: Size(width, height),
                            painter: _BurnFlarePainter(progress: b),
                          ),
                        ),
                      Transform.scale(
                        scale: slotScale,
                        child: _BurnMark(glow: glow, open: heat),
                      ),
                      // A card dropped right here sinks into the slot.
                      if (burning && swallowed != null && b < 0.55)
                        IgnorePointer(
                          child: Opacity(
                            opacity: (1 - b / 0.55).clamp(0.0, 1.0),
                            child: Transform.rotate(
                              angle: 0.1 + 0.9 * b,
                              child: Transform.scale(
                                scale: lerpDouble(
                                  0.92,
                                  0.12,
                                  Curves.easeInCubic.transform(b / 0.55),
                                )!,
                                child: SizedBox(
                                  width: width,
                                  height: height,
                                  child: FittedBox(
                                    child: PlayingCard(card: swallowed),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 160),
              transitionBuilder: (child, a) => FadeTransition(
                opacity: a,
                child: SlideTransition(
                  position: Tween(
                    begin: const Offset(0, 0.35),
                    end: Offset.zero,
                  ).animate(a),
                  child: child,
                ),
              ),
              child: Text(
                over
                    ? 'Let go to discard'
                    : (armed ? 'Drop to discard' : 'Discard'),
                key: ValueKey('${over}_$armed'),
                style: AppType.sans(
                  size: 11.5,
                  weight: armed ? FontWeight.w600 : FontWeight.w400,
                  color: Color.lerp(
                    CardVisuals.chalkFaint,
                    CardVisuals.chalk,
                    heat,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The burst as a card goes in: a ring of ember spreading out and a few
/// sparks thrown clear of the slot.
class _BurnFlarePainter extends CustomPainter {
  final double progress;
  const _BurnFlarePainter({required this.progress});

  static const _ember = Color(0xFFE8857D);

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final out = Curves.easeOutCubic.transform(progress);
    final fade = 1 - progress;

    canvas.drawCircle(
      c,
      26 + 34 * out,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2 * fade + 0.4
        ..color = _ember.withValues(alpha: 0.7 * fade),
    );
    canvas.drawCircle(
      c,
      24 + 14 * out,
      Paint()
        ..color = _ember.withValues(alpha: 0.16 * fade)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
    );

    const sparks = 9;
    for (var i = 0; i < sparks; i++) {
      final a = -math.pi / 2 + (i - sparks / 2) * 0.62 + (i.isEven ? 0.1 : 0);
      final reach = 28 + (38 + (i % 3) * 8) * out;
      final p = c + Offset(math.cos(a), math.sin(a)) * reach;
      // Sparks fall a little as they fly.
      final drop = Offset(0, 14 * progress * progress);
      canvas.drawCircle(
        p + drop,
        (1.8 - (i % 2) * 0.5) * fade + 0.2,
        Paint()
          ..color = Color.lerp(
            _ember,
            CardVisuals.gold,
            i / sparks,
          )!.withValues(alpha: math.min(1, fade * 1.4)),
      );
    }
  }

  @override
  bool shouldRepaint(_BurnFlarePainter old) => old.progress != progress;
}

class _PileOutlinePainter extends CustomPainter {
  final double strength;
  final bool warn;

  /// Offsets the dashes so they march around the edge.
  final double phase;
  const _PileOutlinePainter({
    this.strength = 0,
    this.warn = false,
    this.phase = 0,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final rrect = RRect.fromRectAndRadius(
      (Offset.zero & size).deflate(0.5),
      const Radius.circular(CardVisuals.cardRadius - 2),
    );
    final color = warn ? CardVisuals.inkRed : CardVisuals.chalk;
    if (strength > 0) {
      canvas.drawRRect(
        rrect,
        Paint()..color = color.withValues(alpha: 0.06 * strength),
      );
    }
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1 + strength * 0.5
      ..color = color.withValues(alpha: 0.22 + 0.45 * strength);
    for (final metric in (Path()..addRRect(rrect)).computeMetrics()) {
      double d = phase % 8 - 8;
      while (d < metric.length) {
        canvas.drawPath(
          metric.extractPath(math.max(0, d), math.min(metric.length, d + 4)),
          paint,
        );
        d += 8;
      }
    }
  }

  @override
  bool shouldRepaint(_PileOutlinePainter old) =>
      old.strength != strength || old.warn != warn || old.phase != phase;
}

class _PileLabel extends StatelessWidget {
  final String label;
  final String shortcut;
  final bool active;
  const _PileLabel({
    required this.label,
    required this.shortcut,
    this.active = false,
  });

  @override
  Widget build(BuildContext context) {
    final color = active ? CardVisuals.chalk : CardVisuals.chalkFaint;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label, style: AppType.sans(size: 11.5, color: color)),
        const SizedBox(width: 6),
        KeyCaps(
          shortcut,
          size: 14,
          color: CardVisuals.chalk.withValues(alpha: 0.4),
        ),
      ],
    );
  }
}

/// What travels with a dragged card.
class CardDrag {
  final String cardId;

  /// Picked up from a play slot rather than the hand.
  final bool fromSlot;

  const CardDrag(this.cardId, {this.fromSlot = false});
}

/// Where each card in the hand sits on screen, so a card let go anywhere can
/// fly back to its place.
abstract final class CardAnchors {
  static final _contexts = <String, BuildContext>{};

  /// Cards drawn in flight right now; their place in the hand stays empty.
  static final inFlight = ValueNotifier<Set<String>>(const {});

  /// A card is being dragged somewhere on the table.
  static final dragging = ValueNotifier<bool>(false);

  /// The card in hand right now, from pickup until it is taken or has flown
  /// back; its play slot reads as empty meanwhile.
  static final lifted = ValueNotifier<String?>(null);

  /// The card just dropped onto the table, which lands where it was let go
  /// instead of flying up from the hand.
  static String? justDropped;

  static final _slotContexts = <String, BuildContext>{};
  static final _discarding = <String>{};
  static final _discardFrom = <String, ({PromptCard card, Rect rect})>{};

  /// Called just before a card is thrown away, so the hand sends it to the
  /// pile (not up, as if played) and from its slot when it sits in one.
  static void markDiscarding(String id) {
    _discarding.add(id);
    final context = _slotContexts[id];
    if (context == null || !context.mounted) return;
    final rect = rectOfContext(context);
    final card = (context.widget as CardAnchor).card;
    if (rect != null && card != null) {
      _discardFrom[id] = (card: card, rect: rect);
    }
  }

  static final _flights = <String, (OverlayEntry, _FlightRect?)>{};

  /// The dock (goal bar and composer) the hand is tucked behind; flights
  /// clip to its top edge near the hand so they tuck under it the same way.
  static final dockKey = GlobalKey(debugLabel: 'dock');

  static double? dockTop() {
    final box = dockKey.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return null;
    return box.localToGlobal(Offset.zero).dy;
  }

  /// Each hand card's tilt in the fan, in radians.
  static final angles = <String, double>{};

  /// A card changing shape on its way somewhere: from a card in the hand to
  /// its chip in the composer, or back. The box reshapes from one rect to
  /// the other along a small arc while [fromChild] fades into [toChild].
  static void morph(
    BuildContext context, {
    required String id,
    required Rect from,
    required Widget fromChild,
    required Rect? Function() to,
    required Widget toChild,
    double fromAngle = 0,
    double Function()? toAngle,
    double fromRadius = CardVisuals.cardRadius,
    double toRadius = CardVisuals.cardRadius,
    bool slam = false,
    VoidCallback? onLanded,
  }) {
    catchFlight(id);
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null) return;
    late final OverlayEntry entry;
    entry = OverlayEntry(
      builder: (_) => _MorphFlight(
        from: from,
        to: to,
        fromChild: fromChild,
        toChild: toChild,
        fromAngle: fromAngle,
        toAngle: toAngle,
        fromRadius: fromRadius,
        toRadius: toRadius,
        slam: slam,
        onStart: (state) {
          if (_flights[id]?.$1 == entry) _flights[id] = (entry, state);
        },
        onDone: () {
          if (_flights[id]?.$1 != entry) return;
          _flights.remove(id);
          entry.remove();
          _setInFlight(id, false);
          onLanded?.call();
        },
      ),
    );
    _flights[id] = (entry, null);
    _afterBuild(() {
      if (_flights[id]?.$1 != entry) return;
      if (to() == null || !overlay.mounted) {
        _flights.remove(id);
        onLanded?.call();
        return;
      }
      _setInFlight(id, true);
      overlay.insert(entry);
    });
  }

  static final _drops = <String, Rect>{};
  static final _landed = <String>{};

  static bool isDiscarding(String id) => _discarding.contains(id);

  /// How far each dropped card was tilted when let go, in radians.
  static final dropLean = <String, double>{};

  /// Where a card was let go, when a drop took it.
  static Rect? takeDrop(String id) => _drops.remove(id);

  /// A card that already flew home by itself after a missed drop.
  static bool takeLanded(String id) => _landed.remove(id);

  /// Stops a card's flight home and returns where it was, so whatever comes
  /// next can carry on from there.
  static Rect? catchFlight(String id) {
    final flight = _flights.remove(id);
    if (flight == null) return null;
    final (entry, state) = flight;
    final rect = state?.rect;
    _afterBuild(() {
      entry.remove();
      if (!_flights.containsKey(id)) _setInFlight(id, false);
      if (lifted.value == id) lifted.value = null;
    });
    return rect;
  }

  /// Overlays and notifiers cannot change while widgets are building.
  static void _afterBuild(VoidCallback action) {
    final phase = SchedulerBinding.instance.schedulerPhase;
    if (phase == SchedulerPhase.persistentCallbacks ||
        phase == SchedulerPhase.midFrameMicrotasks) {
      SchedulerBinding.instance.addPostFrameCallback((_) => action());
    } else {
      action();
    }
  }

  /// Sends a card from [from] (screen coordinates) back to its place in the
  /// hand, following that place as the hand settles.
  static void flyHome(
    BuildContext context, {
    required String id,
    required Rect from,
    required Widget child,
    Rect? Function()? to,
    VoidCallback? onLanded,
  }) {
    catchFlight(id);
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null) return;
    final target = to ?? () => rectOf(id);
    late final OverlayEntry entry;
    entry = OverlayEntry(
      builder: (_) => _HomeFlight(
        from: from,
        to: target() ?? from,
        target: target,
        lean: 0,
        onStart: (state) {
          if (_flights[id]?.$1 == entry) _flights[id] = (entry, state);
        },
        onDone: () {
          if (_flights[id]?.$1 != entry) return;
          _flights.remove(id);
          entry.remove();
          _setInFlight(id, false);
          onLanded?.call();
        },
        child: child,
      ),
    );
    _flights[id] = (entry, null);
    _afterBuild(() {
      if (_flights[id]?.$1 != entry) return;
      if (target() == null || !overlay.mounted) {
        _flights.remove(id);
        onLanded?.call();
        return;
      }
      _setInFlight(id, true);
      overlay.insert(entry);
    });
  }

  static final _chipContexts = <String, BuildContext>{};

  static Rect? chipRectOf(String id) {
    final context = _chipContexts[id];
    if (context == null || !context.mounted) return null;
    return rectOfContext(context);
  }

  /// A card-shaped spot over the card's composer chip.
  static Rect? chipCardRectOf(String id) {
    final chip = chipRectOf(id);
    if (chip == null) return null;
    final h = chip.height + 6;
    return Rect.fromLTWH(chip.left, chip.center.dy - h / 2, h * 0.72, h);
  }

  static Rect? slotRectOf(String id) {
    final context = _slotContexts[id];
    if (context == null || !context.mounted) return null;
    return rectOfContext(context);
  }

  /// Where each hand card was last painted, for cards that just left.
  static final _painted = <String, Rect>{};

  static Rect? rectOf(String id) {
    final context = _contexts[id];
    if (context == null || !context.mounted) return _painted[id];
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) {
      return _painted[id];
    }
    return box.localToGlobal(Offset.zero) & box.size;
  }

  /// A played card lifting off the table and fading out.
  static void flyAway(
    BuildContext context, {
    required Rect from,
    required Widget child,
  }) {
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null) return;
    late final OverlayEntry entry;
    entry = OverlayEntry(
      builder: (_) =>
          _PlayedFlight(from: from, onDone: () => entry.remove(), child: child),
    );
    _afterBuild(() {
      if (overlay.mounted) overlay.insert(entry);
    });
  }

  static Rect? rectOfContext(BuildContext context) {
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return null;
    return box.localToGlobal(Offset.zero) & box.size;
  }

  static void _setInFlight(String id, bool flying) {
    final next = {...inFlight.value};
    flying ? next.add(id) : next.remove(id);
    inFlight.value = next;
  }
}

/// A card arriving on the table: it flies up from its place in the hand, or
/// settles where it was dropped.
class FlyInFromHand extends StatefulWidget {
  final String cardId;
  final Widget child;
  const FlyInFromHand({super.key, required this.cardId, required this.child});

  @override
  State<FlyInFromHand> createState() => _FlyInFromHandState();
}

class _FlyInFromHandState extends State<FlyInFromHand>
    with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 340),
  );
  Rect? _from;
  bool _dropped = false;
  Offset _offset = Offset.zero;
  double _scale = 1;

  /// The card's own size, measured after its first frame (never during a
  /// build), for the dust ring.
  Size? _size;

  @override
  void initState() {
    super.initState();
    _dropped = CardAnchors.justDropped == widget.cardId;
    if (_dropped) {
      CardAnchors.justDropped = null;
      _c.duration = const Duration(milliseconds: 420);
      HapticFeedback.mediumImpact();
    }
    final caught = CardAnchors.catchFlight(widget.cardId);
    _from = _dropped ? null : (caught ?? CardAnchors.rectOf(widget.cardId));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final to = CardAnchors.rectOfContext(context);
      _size = to?.size;
      if (_from case final from? when to != null) {
        _offset = from.center - to.center;
        _scale = from.width / to.width;
      } else {
        _scale = _dropped ? 1.07 : 1;
        _offset = _dropped ? Offset.zero : const Offset(0, 26);
      }
      _c.forward();
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      child: widget.child,
      builder: (context, child) {
        if (!_c.isAnimating && _c.value == 0) {
          return Opacity(opacity: _dropped ? 1 : 0, child: child);
        }
        if (_dropped) {
          // Thrown onto the table: it lands from the lifted size, squashes
          // into the felt, springs back, and puffs a ring of dust.
          final v = _c.value;
          final squash = math.sin(math.min(v / 0.5, 1) * math.pi);
          final settle = Curves.easeOutCubic.transform(math.min(v / 0.25, 1));
          final scale = lerpDouble(1.1, 1, settle)! - 0.07 * squash;
          final size = _size;
          return Stack(
            clipBehavior: Clip.none,
            children: [
              if (size != null)
                Positioned(
                  left: -size.width * 0.5,
                  top: -size.height * 0.5,
                  width: size.width * 2,
                  height: size.height * 2,
                  child: IgnorePointer(
                    child: CustomPaint(
                      painter: _DustRing(
                        progress: Curves.easeOutCubic.transform(v),
                        card: size,
                      ),
                    ),
                  ),
                ),
              Transform.scale(scale: scale, child: child),
            ],
          );
        }
        final t = Curves.easeOutBack.transform(_c.value);
        final s = Curves.easeOutCubic.transform(_c.value);
        return Transform.translate(
          offset: _offset * (1 - t),
          child: Transform.scale(scale: lerpDouble(_scale, 1, s), child: child),
        );
      },
    );
  }
}

/// Marks where a hand card is, for [CardAnchors].
class CardAnchor extends StatefulWidget {
  final String id;
  final Widget child;

  /// Marks the card's place in a play slot rather than in the hand.
  final bool slot;

  /// Marks the card's chip in the composer.
  final bool chip;

  /// The card shown, for a slot card that may leave from where it sits.
  final PromptCard? card;

  const CardAnchor({
    super.key,
    required this.id,
    required this.child,
    this.slot = false,
    this.chip = false,
    this.card,
  });

  @override
  State<CardAnchor> createState() => _CardAnchorState();
}

class _CardAnchorState extends State<CardAnchor> {
  @override
  Widget build(BuildContext context) {
    if (widget.chip) {
      CardAnchors._chipContexts[widget.id] = context;
      return widget.child;
    }
    if (widget.slot) {
      CardAnchors._slotContexts[widget.id] = context;
      return widget.child;
    }
    CardAnchors._contexts[widget.id] = context;
    return ValueListenableBuilder<Set<String>>(
      valueListenable: CardAnchors.inFlight,
      builder: (context, flying, child) => Opacity(
        opacity:
            flying.contains(widget.id) ||
                CardAnchors._flights.containsKey(widget.id)
            ? 0
            : 1,
        child: child,
      ),
      child: _PaintedRect(id: widget.id, child: widget.child),
    );
  }

  @override
  void dispose() {
    if (CardAnchors._contexts[widget.id] == context) {
      CardAnchors._contexts.remove(widget.id);
    }
    if (CardAnchors._slotContexts[widget.id] == context) {
      CardAnchors._slotContexts.remove(widget.id);
    }
    if (CardAnchors._chipContexts[widget.id] == context) {
      CardAnchors._chipContexts.remove(widget.id);
    }
    super.dispose();
  }
}

/// A card that can be picked up. While held it lifts and leans into the
/// direction it moves. Let go where nothing takes it, it flies back home.
class TableDraggable extends StatefulWidget {
  final CardDrag data;
  final Widget child;
  final Widget feedback;
  final bool enabled;

  /// Called when the card is dropped somewhere that does not take it, once it
  /// has flown back to the hand.
  final VoidCallback? onDroppedOutside;

  /// What the card looks like once home, when that differs from [feedback].
  final Widget? landing;

  /// Leaves a faint outline of the card where it was picked up.
  final bool ghost;

  const TableDraggable({
    super.key,
    required this.data,
    required this.child,
    required this.feedback,
    this.enabled = true,
    this.onDroppedOutside,
    this.landing,
    this.ghost = true,
  });

  @override
  State<TableDraggable> createState() => _TableDraggableState();
}

class _TableDraggableState extends State<TableDraggable> {
  final _lean = ValueNotifier<double>(0);
  Timer? _settle;
  bool _flying = false;

  static const _liftScale = 1.1;

  @override
  void dispose() {
    _settle?.cancel();
    _lean.dispose();
    super.dispose();
  }

  void _onMove(DragUpdateDetails details) {
    _lean.value = (_lean.value * 0.6 + details.delta.dx * 0.016).clamp(
      -0.26,
      0.26,
    );
    _settle?.cancel();
    _settle = Timer(const Duration(milliseconds: 90), () => _lean.value = 0);
  }

  void _flyHome(Offset dropTopLeft) {
    final own = context.findRenderObject();
    final ownSize = own is RenderBox && own.hasSize ? own.size : null;
    final home = widget.data.fromSlot
        ? CardAnchors.rectOf(widget.data.cardId)
        : (own is RenderBox && own.attached && ownSize != null
              ? own.localToGlobal(Offset.zero) & ownSize
              : null);
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (home == null || ownSize == null || overlay == null) {
      CardAnchors.lifted.value = null;
      widget.onDroppedOutside?.call();
      return;
    }

    final lifted = ownSize * _liftScale;
    final from = Rect.fromCenter(
      center: dropTopLeft + ownSize.center(Offset.zero),
      width: lifted.width,
      height: lifted.height,
    );
    final id = widget.data.cardId;
    final onLanded = widget.onDroppedOutside;
    setState(() => _flying = true);
    if (widget.data.fromSlot) CardAnchors._setInFlight(id, true);

    final fromSlot = widget.data.fromSlot;
    late final OverlayEntry entry;
    entry = OverlayEntry(
      builder: (_) => _HomeFlight(
        from: from,
        to: home,
        target: fromSlot ? () => CardAnchors.rectOf(id) : null,
        lean: _lean.value,
        child: widget.landing ?? widget.feedback,
        onStart: (state) {
          if (CardAnchors._flights[id]?.$1 == entry) {
            CardAnchors._flights[id] = (entry, state);
          }
        },
        onDone: () {
          if (CardAnchors._flights[id]?.$1 != entry) return;
          CardAnchors._flights.remove(id);
          entry.remove();
          CardAnchors._setInFlight(id, false);
          if (CardAnchors.lifted.value == id) CardAnchors.lifted.value = null;
          if (mounted) setState(() => _flying = false);
          if (onLanded != null) {
            CardAnchors._landed.add(id);
            onLanded();
          }
        },
      ),
    );
    // Registered for every card, so the flight always cleans up after
    // itself (unregistered, a card dragged from the hand stayed floating).
    CardAnchors.catchFlight(id);
    CardAnchors._flights[id] = (entry, null);
    overlay.insert(entry);
  }

  @override
  Widget build(BuildContext context) {
    return Draggable<CardDrag>(
      data: widget.data,
      maxSimultaneousDrags: widget.enabled && !_flying ? 1 : 0,
      onDragStarted: () {
        HapticFeedback.selectionClick();
        CardAnchors.dragging.value = true;
        CardAnchors.lifted.value = widget.data.cardId;
        CardAnchors._drops.remove(widget.data.cardId);
      },
      onDragUpdate: _onMove,
      onDragEnd: (details) {
        _lean.value = 0;
        CardAnchors.dragging.value = false;
        if (details.wasAccepted) {
          final own = context.findRenderObject();
          if (own is RenderBox && own.hasSize) {
            CardAnchors._drops[widget.data.cardId] =
                details.offset & (own.size * _liftScale);
            CardAnchors.dropLean[widget.data.cardId] = _lean.value;
          }
          if (CardAnchors.lifted.value == widget.data.cardId) {
            CardAnchors.lifted.value = null;
          }
        }
      },
      onDraggableCanceled: (_, offset) => _flyHome(offset),
      feedback: Material(
        type: MaterialType.transparency,
        child: ValueListenableBuilder<double>(
          valueListenable: _lean,
          builder: (context, lean, child) => AnimatedRotation(
            turns: lean / (2 * math.pi),
            duration: const Duration(milliseconds: 140),
            curve: Curves.easeOut,
            child: child,
          ),
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 1, end: _liftScale),
            duration: const Duration(milliseconds: 160),
            curve: Curves.easeOutBack,
            builder: (context, scale, child) =>
                Transform.scale(scale: scale, child: child),
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(CardVisuals.cardRadius),
                // Held well above the table: a wide, far shadow plus a
                // tight contact one, so the card reads as in the hand.
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.45),
                    blurRadius: 38,
                    offset: const Offset(0, 26),
                  ),
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.2),
                    blurRadius: 8,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: widget.feedback,
            ),
          ),
        ),
      ),
      childWhenDragging: Opacity(
        opacity: widget.ghost ? 0.16 : 0,
        child: widget.child,
      ),
      child: Opacity(opacity: _flying ? 0 : 1, child: widget.child),
    );
  }
}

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

class _SwapButton extends StatefulWidget {
  final VoidCallback onTap;
  final VoidCallback onHover;

  const _SwapButton({required this.onTap, required this.onHover});

  @override
  State<_SwapButton> createState() => _SwapButtonState();
}

class _SwapButtonState extends State<_SwapButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'Swap for a new card. Spends a discard. (D)',
      waitDuration: const Duration(milliseconds: 500),
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) {
          setState(() => _hovered = true);
          widget.onHover();
        },
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          onTap: () {
            HapticFeedback.lightImpact();
            widget.onTap();
          },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            padding: const EdgeInsets.fromLTRB(6, 2, 8, 2),
            decoration: BoxDecoration(
              color: _hovered ? CardVisuals.inkBlack : CardVisuals.stock,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: CardVisuals.stockEdge),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.autorenew_rounded,
                  size: 11,
                  color: _hovered ? CardVisuals.stock : CardVisuals.inkBlack,
                ),
                const SizedBox(width: 3),
                Text(
                  'Swap',
                  style: AppType.sans(
                    size: 10,
                    weight: FontWeight.w600,
                    color: _hovered ? CardVisuals.stock : CardVisuals.inkBlack,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Lifts a row of text off whatever scrolls behind it: a blur that is
/// strongest under the text and fades to nothing at the edges, with a soft
/// pool of shade, so the words stay legible without a visible box.
class _SoftBackdrop extends StatelessWidget {
  final Widget child;
  const _SoftBackdrop({required this.child});

  // Concentric stadiums, outermost first. Each blurs what the previous one
  // already blurred, so the blur builds toward the middle.
  static const _rings = [
    (inset: 0.0, sigma: 1.5),
    (inset: 6.0, sigma: 2.0),
    (inset: 12.0, sigma: 2.5),
    (inset: 18.0, sigma: 3.0),
  ];

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.center,
      children: [
        Positioned(
          left: -28,
          right: -28,
          top: -10,
          bottom: -10,
          child: IgnorePointer(
            child: Stack(
              children: [
                for (final r in _rings)
                  Positioned.fill(
                    left: r.inset,
                    right: r.inset,
                    top: r.inset / 3,
                    bottom: r.inset / 3,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: BackdropFilter(
                        filter: ImageFilter.blur(
                          sigmaX: r.sigma,
                          sigmaY: r.sigma,
                        ),
                        child: const SizedBox.expand(),
                      ),
                    ),
                  ),
                // Shade with no edge: a shadow cast by an empty stadium.
                Positioned.fill(
                  left: 24,
                  right: 24,
                  top: 8,
                  bottom: 8,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(999),
                      boxShadow: [
                        BoxShadow(
                          color: CardVisuals.feltDeep.withValues(alpha: 0.55),
                          blurRadius: 18,
                          spreadRadius: 4,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        child,
      ],
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Text('·', style: AppType.sans(color: CardVisuals.chalkFaint)),
    );
  }
}

/// Low-emphasis text action printed on the felt.
class TableLink extends StatefulWidget {
  final String label;
  final VoidCallback? onTap;
  final double size;
  final String? shortcut;

  const TableLink({
    super.key,
    required this.label,
    this.onTap,
    this.size = 12,
    this.shortcut,
  });

  @override
  State<TableLink> createState() => _TableLinkState();
}

class _TableLinkState extends State<TableLink> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null;
    final color = !enabled
        ? CardVisuals.chalk.withValues(alpha: 0.25)
        : _hovered
        ? CardVisuals.chalk
        : CardVisuals.chalkMuted;

    return MouseRegion(
      cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
          child: Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: widget.label,
                  style: AppType.sans(size: widget.size, color: color).copyWith(
                    decoration: _hovered && enabled
                        ? TextDecoration.underline
                        : TextDecoration.none,
                    decorationColor: color,
                  ),
                ),
                if (widget.shortcut case final keys?)
                  WidgetSpan(
                    alignment: PlaceholderAlignment.middle,
                    child: Padding(
                      padding: const EdgeInsets.only(left: 7),
                      child: KeyCaps(
                        keys,
                        size: widget.size + 3,
                        color: CardVisuals.chalk.withValues(alpha: 0.4),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Records where a hand card was painted, so a card that has just left the
/// hand can still fly from its last spot.
class _PaintedRect extends SingleChildRenderObjectWidget {
  final String id;
  const _PaintedRect({required this.id, super.child});

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderPaintedRect(id);

  @override
  void updateRenderObject(BuildContext context, _RenderPaintedRect render) {
    render.id = id;
  }
}

class _RenderPaintedRect extends RenderProxyBox {
  String id;
  _RenderPaintedRect(this.id);

  @override
  void paint(PaintingContext context, Offset offset) {
    CardAnchors._painted[id] = localToGlobal(Offset.zero) & size;
    super.paint(context, offset);
  }
}

/// A played card rising off the table as it goes to the agent.
class _PlayedFlight extends StatefulWidget {
  final Rect from;
  final Widget child;
  final VoidCallback onDone;
  const _PlayedFlight({
    required this.from,
    required this.child,
    required this.onDone,
  });

  @override
  State<_PlayedFlight> createState() => _PlayedFlightState();
}

class _PlayedFlightState extends State<_PlayedFlight>
    with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 460),
  );

  @override
  void initState() {
    super.initState();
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
          final t = _c.value;
          final rise = Curves.easeOutCubic.transform(t);
          final fade = Curves.easeIn.transform(((t - 0.35) / 0.65).clamp(0, 1));
          return Stack(
            children: [
              Positioned.fromRect(
                rect: widget.from.translate(0, -70 * rise),
                child: Opacity(
                  opacity: 1 - fade,
                  child: Transform.scale(scale: 1 + 0.06 * rise, child: child),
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

/// The empty discard slot: a dark tray with a bin that glows while a card
/// is being dragged and brightens when one is over it.
class _BurnMark extends StatelessWidget {
  /// 0 cold, 1 glowing.
  final double glow;

  /// How far the bin tips toward you, 0 to 1.
  final double open;
  const _BurnMark({required this.glow, required this.open});

  @override
  Widget build(BuildContext context) {
    const ember = Color(0xFFE8857D);
    return Container(
      width: 48,
      height: 48,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Colors.black.withValues(alpha: 0.35 + 0.1 * glow),
        border: Border.all(
          color: Color.lerp(
            CardVisuals.chalk.withValues(alpha: 0.12),
            ember,
            glow,
          )!,
          width: 1.5,
        ),
        boxShadow: [
          if (glow > 0)
            BoxShadow(
              color: ember.withValues(alpha: 0.45 * glow),
              blurRadius: 18 * glow,
            ),
        ],
      ),
      alignment: Alignment.center,
      child: Transform.rotate(
        angle: -0.22 * open,
        child: Transform.translate(
          offset: Offset(0, -1.5 * open),
          child: DeckIcon(
            DeckGlyph.trash,
            size: 20,
            weight: 1.8,
            color: Color.lerp(
              CardVisuals.chalk.withValues(alpha: 0.4),
              ember,
              glow,
            )!,
          ),
        ),
      ),
    );
  }
}
