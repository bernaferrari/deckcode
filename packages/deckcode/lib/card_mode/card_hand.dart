import 'package:deckcode/theme/deck_button.dart';
import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show ImageFilter, lerpDouble;
import 'package:material_ui/material_ui.dart';
import 'package:deckcode/theme/deck_icons.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:deckcode/theme/app_type.dart';
import 'card_deck.dart';
import 'card_visuals.dart';
import 'playing_card.dart';

part 'card_flights.dart';
part 'card_drag.dart';

/// The fanned hand at the bottom of the table, with the deck it draws from
/// on the left.
class CardHand extends StatefulWidget {
  final List<PromptCard> cards;
  final List<String> selectedCardIds;
  final bool isDisabled;
  final bool isCompactDock;

  /// Sit on the dock below, over the transcript (rather than on the open
  /// table), with a caption line that appears while hovered.
  final bool peek;

  /// With [peek], show smaller cards until the pointer reaches the hand.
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

  /// Space for the resting hand, including the felt below the cards.
  static const dockGap = 14.0;
  static const workingScale = 0.84;
  static const sunkReserve = PlayingCard.compactHeight * workingScale + 42;
  static const restReserve = PlayingCard.compactHeight + 42;

  @override
  State<CardHand> createState() => _CardHandState();
}

/// A card on its way out of the hand: tossed off the table, or up onto the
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
  Timer? _dealDelay;
  Timer? _hoverClear;
  final _stageKey = GlobalKey();
  double? _stageWidth;

  /// The deck pile is one size in every state, so it never jumps when the
  /// table turns into the dock: a scale of whichever card the hand uses.
  static const pileWidth = 84.0;
  double get _faceScale =>
      _lowered && widget.sunk ? CardHand.workingScale : 1.0;
  double get pileScale =>
      pileWidth /
      (widget.isCompactDock
          ? PlayingCard.compactWidth * _faceScale
          : PlayingCard.standardWidth);
  static const pileInset = 18.0;

  static const pileBottom = 34.0;

  bool get _lowered => widget.peek && !_reaching;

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

    final fanAngle = widget.peek ? 1.5 : 2.4;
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
        ? PlayingCard.compactWidth * _faceScale
        : PlayingCard.standardWidth;
    final cardHeight = widget.isCompactDock
        ? PlayingCard.compactHeight * _faceScale
        : PlayingCard.standardHeight;
    final stageHeight = _lowered
        ? cardHeight + 24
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
                ? math.min(maxWidth - reserve * 2, 790.0)
                : maxWidth - reserve * 2;
            final idealSpread =
                (fanRoom - cardWidth - 48) / math.max(1, cardCount - 1);
            final stepX = idealSpread.clamp(
              20.0,
              widget.isCompactDock ? cardWidth + 22 : 132.0,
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
              deck: Offset(
                pileInset + (widget.peek ? 16 : 0) + pileW / 2,
                pileBottom + (widget.peek ? 28 : 0) + pileH / 2,
              ),
              // Where tossed cards went: off the bottom, past the hand.
              discard: Offset(maxWidth / 2 + 120, -pileH),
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
                    // The dock's stage sits lower and further left on the
                    // screen than the table's; these offsets put the pile on
                    // the same spot of felt in both.
                    Positioned(
                      left: pileInset + (widget.peek ? 16 : 0),
                      bottom: pileBottom + (widget.peek ? 28 : 0),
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
                        if (!MediaQuery.disableAnimationsOf(context))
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
        // Clear of the composer below, so the capsule reads whole.
        if (!widget.peek) ...[_links(), const SizedBox(height: 10)],
      ],
    );

    if (!widget.peek) {
      return MouseRegion(
        onExit: (_) {
          if (_linkCardId != null) setState(() => _linkCardId = null);
        },
        child: hand,
      );
    }
    // Hover expands the hand and reveals its actions.
    return MouseRegion(
      onEnter: (_) => _setReaching(true),
      onExit: (_) {
        _setReaching(false);
        _linkCardId = null;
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

  /// The card the Discard link acts on: the one under the pointer, kept
  /// while the pointer travels from it to the link, and let go once it
  /// leaves the hand.
  String? _linkCardId;

  PromptCard? get _linkCard {
    final i = _hoveredIndex;
    if (i != null && i < widget.cards.length) {
      _linkCardId = widget.cards[i].id;
    }
    return widget.cards.where((c) => c.id == _linkCardId).firstOrNull;
  }

  Widget _linkRow() {
    final card = widget.onDiscard == null ? null : _linkCard;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Always there, so the row never shifts: it wakes up while a card
        // is under the pointer and acts on that card.
        if (widget.onDiscard != null) ...[
          TableLink(
            label: 'Discard',
            shortcut: 'D',
            onTap: widget.isDisabled || card == null
                ? null
                : () {
                    _linkCardId = null;
                    widget.onDiscard!(card);
                  },
          ),
          const _Dot(),
        ],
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

  /// Discarded cards going back into the deck: a few backs arcing over.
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

    Offset offset;
    double scale;
    double angle;
    double opacity;
    if (l.played) {
      offset = Offset(0, -150 * e);
      scale = 1 - 0.12 * e;
      angle = l.angle * (1 - e);
      opacity = 1 - e;
    } else {
      // Tossed away: a small hop, then it drops off the table with a turn.
      final hop = math.sin(e * math.pi) * 26;
      offset = Offset(46 * e, -hop + 230 * e * e);
      scale = l.scale;
      angle = l.angle + 28 * e * e;
      opacity = 1 - Curves.easeIn.transform(((e - 0.5) / 0.5).clamp(0, 1));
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

    final centerDelta = index - (cardCount - 1) / 2;
    final still = MediaQuery.disableAnimationsOf(context);
    final distance = index - (_hoveredIndex ?? index);
    final nudge = still || distance == 0
        ? 0.0
        : distance.sign * (distance.abs() == 1 ? 7.0 : 3.0);
    final left = g.centerX + centerDelta * g.stepX - g.cardWidth / 2 + nudge;
    final arcDrop = math.pow(centerDelta.abs(), 2) * 1.6;
    final hoverLift = isHovered && !still ? 14.0 : 0.0;
    // Low enough to stay out of the way, high enough to read each card.
    final drop = widget.peek ? math.min(arcDrop, 8.0) : arcDrop;
    final rest = 16.0 - drop + (isSelected ? 24.0 : 0.0);
    final bottom = rest + hoverLift;
    final angle = (!still && isHovered || isSelected)
        ? 0.0
        : g.startAngle + index * g.fanAngle;
    _lastPlace[card.id] = (left: left, bottom: bottom, angle: angle);
    CardAnchors.angles[card.id] = angle * math.pi / 180;

    final t = still ? 1.0 : _dealProgress(card.id);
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
            child: SizedBox(
              width: g.cardWidth,
              height: g.cardHeight,
              child: FittedBox(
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
      duration: still || g.resizing
          ? Duration.zero
          : const Duration(milliseconds: 180),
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
          duration: still
              ? Duration.zero
              : Duration(milliseconds: isHovered ? 160 : 130),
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
        child: CustomPaint(painter: CardBackPainter()),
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
        child: DeckButton(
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

/// The hand's actions sit in a small frosted capsule: blurred felt behind
/// a hairline edge, sized to its contents so nothing spills past it.
class _SoftBackdrop extends StatelessWidget {
  final Widget child;
  const _SoftBackdrop({required this.child});

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(999),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: CardVisuals.feltDeep.withValues(alpha: 0.55),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: CardVisuals.chalk.withValues(alpha: 0.08),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
            child: child,
          ),
        ),
      ),
    );
  }
}

/// Space between the hand's actions; their hover shapes mark them apart.
class _Dot extends StatelessWidget {
  const _Dot();

  @override
  Widget build(BuildContext context) => const SizedBox(width: 2);
}

/// The × that closes a panel on the table: chalk, with a soft round wash
/// on hover. Every panel on the felt closes with this one.
class TableCloseButton extends StatefulWidget {
  final VoidCallback onTap;
  final double size;
  const TableCloseButton({super.key, required this.onTap, this.size = 32});

  @override
  State<TableCloseButton> createState() => _TableCloseButtonState();
}

class _TableCloseButtonState extends State<TableCloseButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'Close',
      waitDuration: const Duration(milliseconds: 500),
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: DeckButton(
          onTap: widget.onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            width: widget.size,
            height: widget.size,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: CardVisuals.chalk.withValues(alpha: _hovered ? 0.1 : 0),
            ),
            child: DeckIcon(
              DeckGlyph.close,
              size: widget.size * 0.5,
              color: _hovered ? CardVisuals.chalk : CardVisuals.chalkFaint,
            ),
          ),
        ),
      ),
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
      child: DeckButton(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: CardVisuals.chalk.withValues(
              alpha: _hovered && enabled ? 0.09 : 0,
            ),
            borderRadius: BorderRadius.circular(999),
          ),
          child: Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: widget.label,
                  style: AppType.sans(size: widget.size, color: color),
                ),
                if (widget.shortcut case final keys?)
                  WidgetSpan(
                    alignment: PlaceholderAlignment.middle,
                    child: Padding(
                      padding: const EdgeInsets.only(left: 6),
                      child: KeyCaps(
                        keys,
                        size: widget.size + 2,
                        color: CardVisuals.chalk.withValues(alpha: 0.28),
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
