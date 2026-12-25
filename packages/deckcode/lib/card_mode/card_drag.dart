part of 'card_hand.dart';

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
  static final _launches = <String, Rect>{};

  /// A card picked somewhere off the table (the deck), from [rect] on
  /// screen: wherever it lands next flies in from there.
  static void launchFrom(String id, Rect rect) => _launches[id] = rect;

  /// Where a card picked off the table started, once.
  static Rect? takeLaunch(String id) => _launches.remove(id);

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
    // Picked from the deck, it comes from there; otherwise from the hand.
    final launched = CardAnchors.takeLaunch(widget.cardId);
    _from = _dropped
        ? null
        : (launched ?? caught ?? CardAnchors.rectOf(widget.cardId));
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

  /// Called as the card is picked up. May take this widget away (the deck
  /// closes as a card is dragged out of it); the drag carries on regardless.
  final VoidCallback? onDragStarted;

  const TableDraggable({
    super.key,
    required this.data,
    required this.child,
    required this.feedback,
    this.enabled = true,
    this.onDroppedOutside,
    this.landing,
    this.ghost = true,
    this.onDragStarted,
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

  static void _endOrphanDrag(String id) {
    CardAnchors.dragging.value = false;
    if (CardAnchors.lifted.value == id) CardAnchors.lifted.value = null;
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
        widget.onDragStarted?.call();
      },
      onDragUpdate: _onMove,
      // If this widget went away mid-drag, onDragEnd never comes: tidy up
      // here instead.
      onDragCompleted: () {
        if (!mounted) _endOrphanDrag(widget.data.cardId);
      },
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
      onDraggableCanceled: (_, offset) {
        // Picked up somewhere that has since gone (the deck): the card is
        // already in the hand, so there is nowhere to fly back to.
        if (!mounted) return _endOrphanDrag(widget.data.cardId);
        _flyHome(offset);
      },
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
