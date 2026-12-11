import 'dart:ui' show ImageFilter;
import 'card_hand.dart';
import 'table_provider.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import '../theme/app_type.dart';
import '../theme/deck_icons.dart';
import 'card_deck.dart';
import 'card_visuals.dart';
import 'playing_card.dart';

/// The four places a lifted card can be played, numbered in play order,
/// and a place to discard it, over the whole table blurred back.
class DragSlots extends StatelessWidget {
  final CardTableState table;
  final List<PromptCard?> slots;
  final void Function(String cardId, int index) onPlace;
  final ValueChanged<String> onDiscard;

  const DragSlots({
    super.key,
    required this.table,
    required this.slots,
    required this.onPlace,
    required this.onDiscard,
  });

  @override
  Widget build(BuildContext context) {
    // Opaque, so nothing underneath takes the drop: let go anywhere but a
    // slot and the card goes back to the hand.
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      child: Stack(
        fit: StackFit.expand,
        children: [
          const _ProgressiveBlur(),
          // The card in hand, read out at the bottom: what it is, what it
          // tells the agent, and the hand it would make.
          Positioned(
            left: 0,
            right: 0,
            bottom: 28,
            child: Center(
              child: ValueListenableBuilder<String?>(
                valueListenable: CardAnchors.lifted,
                builder: (context, id, _) {
                  final card = table.hand.where((c) => c.id == id).firstOrNull;
                  return AnimatedSwitcher(
                    duration: const Duration(milliseconds: 160),
                    child: card == null
                        ? const SizedBox.shrink()
                        : _LiftedCardInfo(
                            key: ValueKey(card.id),
                            card: card,
                            table: table,
                          ),
                  );
                },
              ),
            ),
          ),
          Align(
            alignment: Alignment.center,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Drop it in a slot',
                  style: AppType.serif(
                    size: 22,
                    weight: FontWeight.w500,
                    color: CardVisuals.chalk,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Cards play left to right. Let go anywhere else to put '
                  'it back.',
                  style: AppType.sans(
                    size: 12.5,
                    color: CardVisuals.chalkMuted,
                  ),
                ),
                const SizedBox(height: 22),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final (i, card) in slots.indexed)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 7),
                        child: _DragSlot(
                          number: i + 1,
                          card: card,
                          next: i == slots.indexWhere((c) => c == null),
                          onPlace: (id) => onPlace(id, i),
                        ),
                      ),
                    const SizedBox(width: 34),
                    _DiscardSpot(onDiscard: onDiscard),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The lifted card, spelled out: its role and title, the prompt it gives
/// the agent, and the hand it makes with the cards already picked.
class _LiftedCardInfo extends StatelessWidget {
  final PromptCard card;
  final CardTableState table;

  const _LiftedCardInfo({super.key, required this.card, required this.table});

  @override
  Widget build(BuildContext context) {
    final picked = table.selectedCards.where((c) => c.id != card.id).toList();
    final combo = ComboDetector.evaluate([...picked, card]);
    final ink = CardVisuals.ink(card.suit);
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 620),
      child: Container(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
        decoration: BoxDecoration(
          color: CardVisuals.stock,
          borderRadius: BorderRadius.circular(14),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.4),
              blurRadius: 30,
              offset: const Offset(0, 12),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  card.rank.symbol,
                  style: AppType.serif(
                    size: 16,
                    weight: FontWeight.w700,
                    color: ink,
                  ),
                ),
                const SizedBox(width: 4),
                SuitPip(suit: card.suit, size: 11, color: ink),
                const SizedBox(width: 10),
                Text(
                  card.title,
                  style: AppType.serif(
                    size: 17,
                    weight: FontWeight.w600,
                    color: CardVisuals.inkBlack,
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  CardVisuals.suitRole(card.suit).toUpperCase(),
                  style: AppType.sans(
                    size: 10,
                    weight: FontWeight.w700,
                    letterSpacing: 1.2,
                    color: CardVisuals.inkMutedOnStock,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              card.prompt.trim(),
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: AppType.sans(
                size: 13,
                color: CardVisuals.inkBlack.withValues(alpha: 0.8),
              ).copyWith(height: 1.45),
            ),
            // Only worth saying when it builds a hand with what's picked:
            // which cards it joins and what the hand is worth.
            if (picked.isNotEmpty && combo.baseMultiplier > 1) ...[
              const SizedBox(height: 12),
              Text.rich(
                TextSpan(
                  style: AppType.sans(
                    size: 12.5,
                    color: CardVisuals.inkMutedOnStock,
                  ),
                  children: [
                    TextSpan(text: 'With ${_joinTitles(picked)}, it makes '),
                    TextSpan(
                      text: combo.name,
                      style: AppType.serif(
                        size: 13.5,
                        weight: FontWeight.w600,
                        color: CardVisuals.inkBlack,
                      ),
                    ),
                    const TextSpan(text: '  '),
                    WidgetSpan(
                      alignment: PlaceholderAlignment.middle,
                      child: MultBadge(combo: combo),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// "Git Diff", "Git Diff and Patch Bug", "Git Diff, Patch Bug and Add Tests".
String _joinTitles(List<PromptCard> cards) {
  final t = [for (final c in cards) c.title];
  return t.length < 2
      ? t.join()
      : '${t.sublist(0, t.length - 1).join(', ')} and ${t.last}';
}

/// A blur that deepens toward the bottom, where the hand and dock are,
/// under a tint that does the same: side-by-side bands of increasing blur.
class _ProgressiveBlur extends StatelessWidget {
  const _ProgressiveBlur();

  @override
  Widget build(BuildContext context) {
    // Each band blurs only its own strip; stacked, they compounded.
    const bands = [1.0, 2.0, 3.5, 5.0, 7.0, 9.0];
    return LayoutBuilder(
      builder: (context, c) {
        final h = c.maxHeight;
        return Stack(
          children: [
            for (final (i, sigma) in bands.indexed)
              Positioned(
                left: 0,
                right: 0,
                top: h * i / bands.length,
                height: h / bands.length + 0.5,
                child: ClipRect(
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
                    child: const SizedBox.expand(),
                  ),
                ),
              ),
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      CardVisuals.feltDeep.withValues(alpha: 0.35),
                      Color.lerp(
                        CardVisuals.feltDeep,
                        Colors.black,
                        0.4,
                      )!.withValues(alpha: 0.75),
                    ],
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _DragSlot extends StatelessWidget {
  final int number;
  final PromptCard? card;
  final ValueChanged<String> onPlace;

  /// The first open slot: where the card lands if it simply plays next.
  final bool next;

  const _DragSlot({
    this.number = 0,
    this.card,
    this.next = false,
    required this.onPlace,
  });

  static const w = 96.0;
  static const h = 134.0;

  @override
  Widget build(BuildContext context) {
    return DragTarget<CardDrag>(
      onWillAcceptWithDetails: (d) => d.data.cardId != card?.id,
      onAcceptWithDetails: (d) => onPlace(d.data.cardId),
      builder: (context, candidates, _) {
        final over = candidates.isNotEmpty;
        final card = this.card;
        return AnimatedScale(
          scale: over ? 1.08 : 1,
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOutBack,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 140),
            width: w,
            height: h,
            decoration: BoxDecoration(
              color: over
                  ? CardVisuals.gold.withValues(alpha: 0.2)
                  : next
                  ? CardVisuals.chalk.withValues(alpha: 0.08)
                  : Colors.black.withValues(alpha: 0.25),
              borderRadius: BorderRadius.circular(CardVisuals.cardRadius + 2),
              border: Border.all(
                color: over
                    ? CardVisuals.gold
                    : next
                    ? CardVisuals.chalk.withValues(alpha: 0.75)
                    : CardVisuals.chalk.withValues(alpha: 0.35),
                width: over ? 2 : 1.2,
              ),
              boxShadow: over
                  ? [
                      BoxShadow(
                        color: CardVisuals.gold.withValues(alpha: 0.35),
                        blurRadius: 20,
                      ),
                    ]
                  : null,
            ),
            child: card == null
                ? Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        '$number',
                        style: AppType.serif(
                          size: 34,
                          weight: FontWeight.w600,
                          color: over
                              ? CardVisuals.gold
                              : next
                              ? CardVisuals.chalk
                              : CardVisuals.chalk.withValues(alpha: 0.5),
                        ),
                      ),
                      if (next) ...[
                        const SizedBox(height: 2),
                        Text(
                          'PLAYS NEXT',
                          style: AppType.sans(
                            size: 9,
                            weight: FontWeight.w700,
                            letterSpacing: 1.2,
                            color: CardVisuals.chalkMuted,
                          ),
                        ),
                      ],
                    ],
                  )
                : Stack(
                    alignment: Alignment.center,
                    children: [
                      Padding(
                        padding: const EdgeInsets.all(5),
                        child: AnimatedOpacity(
                          opacity: over ? 0.35 : 1,
                          duration: const Duration(milliseconds: 140),
                          child: FittedBox(child: PlayingCard(card: card)),
                        ),
                      ),
                      // Says what letting go will do: the two trade places.
                      AnimatedOpacity(
                        opacity: over ? 1 : 0,
                        duration: const Duration(milliseconds: 140),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: CardVisuals.feltDeep.withValues(alpha: 0.9),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(color: CardVisuals.gold),
                          ),
                          child: Text(
                            'Swap',
                            style: AppType.sans(
                              size: 12,
                              weight: FontWeight.w600,
                              color: CardVisuals.gold,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
          ),
        );
      },
    );
  }
}

/// Where a lifted card can be thrown away instead of played. It is drawn
/// hollow and dashed, unlike the solid play slots, so it never reads as a
/// fifth place to play.
class _DiscardSpot extends StatelessWidget {
  final ValueChanged<String> onDiscard;
  const _DiscardSpot({required this.onDiscard});

  static const _ember = Color(0xFFE8857D);

  @override
  Widget build(BuildContext context) {
    return DragTarget<CardDrag>(
      onAcceptWithDetails: (d) => onDiscard(d.data.cardId),
      builder: (context, candidates, _) {
        final over = candidates.isNotEmpty;
        final ink = over ? _ember : CardVisuals.chalk.withValues(alpha: 0.5);
        // Same size and line as the play slots, with its name inside, so
        // the row reads as one row.
        return AnimatedScale(
          scale: over ? 1.08 : 1,
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOutBack,
          child: TweenAnimationBuilder<double>(
            tween: Tween(end: over ? 1 : 0),
            duration: const Duration(milliseconds: 160),
            builder: (context, t, _) => CustomPaint(
              painter: _DashedSlotPainter(
                color: Color.lerp(
                  CardVisuals.chalk.withValues(alpha: 0.35),
                  _ember,
                  t,
                )!,
                fill: _ember.withValues(alpha: 0.14 * t),
                dashed: t < 0.5,
              ),
              child: SizedBox(
                width: _DragSlot.w,
                height: _DragSlot.h,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Transform.rotate(
                      // The lid tips open as the card comes over.
                      angle: -0.25 * t,
                      child: DeckIcon(DeckGlyph.trash, size: 24, color: ink),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Discard',
                      style: AppType.sans(
                        size: 12,
                        weight: FontWeight.w600,
                        color: ink,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _DashedSlotPainter extends CustomPainter {
  final Color color;
  final Color fill;
  final bool dashed;
  const _DashedSlotPainter({
    required this.color,
    required this.fill,
    required this.dashed,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final rrect = RRect.fromRectAndRadius(
      (Offset.zero & size).deflate(0.75),
      const Radius.circular(CardVisuals.cardRadius + 2),
    );
    canvas.drawRRect(rrect, Paint()..color = fill);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = dashed ? 1.5 : 2
      ..color = color;
    if (!dashed) {
      canvas.drawRRect(rrect, paint);
      return;
    }
    for (final metric in (Path()..addRRect(rrect)).computeMetrics()) {
      for (var d = 0.0; d < metric.length; d += 11) {
        canvas.drawPath(metric.extractPath(d, d + 6), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedSlotPainter old) =>
      old.color != color || old.fill != fill || old.dashed != dashed;
}

/// Four card-sized outlines printed on the felt. A card goes in whichever
/// slot it is dropped on; dropping onto a filled slot trades the two.
class PlaySlots extends StatefulWidget {
  final List<PromptCard?> slots;

  /// Cards still in the hand; only those fly back when taken off a slot.
  final Set<String> inHand;
  final HandCombo combo;

  /// The suit that would most improve the hand, hinted on the next open
  /// slot.
  final ComboUpgrade? upgrade;
  final bool enabled;
  final void Function(String cardId, int index) onPlace;
  final ValueChanged<String> onReturn;

  /// A card is being dragged somewhere over the table.
  final bool armed;

  const PlaySlots({
    super.key,
    required this.slots,
    required this.inHand,
    required this.combo,
    this.upgrade,
    required this.onPlace,
    required this.onReturn,
    this.enabled = true,
    this.armed = false,
  });

  // The size cards are in the hand, so a played card doesn't shrink.
  static const double slotWidth = PlayingCard.standardWidth;
  static const double slotHeight =
      slotWidth * PlayingCard.standardHeight / PlayingCard.standardWidth;
  static const double gap = 18;

  @override
  State<PlaySlots> createState() => _PlaySlotsState();
}

class _PlaySlotsState extends State<PlaySlots> {
  int? _over;

  int get _firstOpen => widget.slots.indexWhere((c) => c == null);

  /// A card taken off the table flies back to its place in the hand from
  /// wherever it is right now, mid-animation or not.
  @override
  void didUpdateWidget(PlaySlots oldWidget) {
    super.didUpdateWidget(oldWidget);
    final now = {for (final c in widget.slots) ?c?.id};
    for (final card in oldWidget.slots) {
      if (card == null || now.contains(card.id)) continue;
      final dropped = CardAnchors.takeDrop(card.id);
      if (CardAnchors.takeLanded(card.id) ||
          CardAnchors.isDiscarding(card.id)) {
        continue;
      }
      if (!widget.inHand.contains(card.id)) {
        final at = CardAnchors.slotRectOf(card.id);
        if (at != null) {
          CardAnchors.flyAway(
            context,
            from: at,
            child: _SlotFace(card: card),
          );
        }
        continue;
      }
      final from = dropped ?? CardAnchors.slotRectOf(card.id);
      if (from == null) continue;
      CardAnchors.flyHome(
        context,
        id: card.id,
        from: from,
        child: PlayingCard(card: card),
      );
    }
  }

  static double _x(int i) => i * (PlaySlots.slotWidth + PlaySlots.gap);

  void _setOver(int? i) {
    if (_over != i) setState(() => _over = i);
  }

  @override
  Widget build(BuildContext context) {
    final slots = widget.slots;
    final combo = widget.combo;
    final shareContext =
        combo.contextCards.isNotEmpty && combo.actionCards.isNotEmpty;

    // One card is just a card: no "step 1" under it.
    final placed = slots.whereType<PromptCard>().length;
    String captionFor(PromptCard card) {
      if (placed < 2) return '';
      if (shareContext && card.role == CardRole.context) return 'shared';
      final stepIndex = combo.actionCards.indexOf(card);
      return stepIndex >= 0 ? 'step ${stepIndex + 1}' : 'step';
    }

    const w = PlaySlots.slotWidth;
    const h = PlaySlots.slotHeight;
    final count = slots.length;

    // What the next open slot suggests: context to open a hand, since
    // every step shares it; after that, the suit that would improve it.
    CardSuit? hintFor(int i) {
      if (i != _firstOpen) return null;
      if (placed == 0) return CardSuit.clubs;
      final next = widget.upgrade;
      if (next == null) return null;
      return next.suit;
    }

    return SizedBox(
      width: _x(count - 1) + w,
      height: h + 8 + 14,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          for (var i = 0; i < count; i++)
            Positioned(
              left: _x(i),
              top: 0,
              width: w,
              height: h,
              child: AnimatedScale(
                scale: _over == i && slots[i] == null ? 1.06 : 1,
                duration: const Duration(milliseconds: 160),
                curve: Curves.easeOutBack,
                child: CustomPaint(
                  // While a card is up, the first open slot is drawn
                  // brightest: dropped anywhere on the felt, it lands there.
                  painter: _SlotOutlinePainter(
                    strength: _over == i
                        ? 1
                        : widget.armed
                        ? (i == _firstOpen ? 1 : 0.6)
                        : 0,
                  ),
                  child: Center(
                    child: ValueListenableBuilder<String?>(
                      valueListenable: CardAnchors.lifted,
                      builder: (context, lifted, _) {
                        final open = slots[i] == null || slots[i]!.id == lifted;
                        return AnimatedScale(
                          scale: open ? 1 : 0.7,
                          duration: Duration(milliseconds: open ? 220 : 120),
                          curve: open ? Curves.easeOutBack : Curves.easeIn,
                          child: AnimatedOpacity(
                            opacity: open ? 1 : 0,
                            duration: Duration(milliseconds: open ? 140 : 90),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  '${i + 1}',
                                  style: AppType.serif(
                                    size: 24,
                                    color: widget.armed && i == _firstOpen
                                        ? CardVisuals.chalk.withValues(
                                            alpha: 0.6,
                                          )
                                        : CardVisuals.chalk.withValues(
                                            alpha: _over == i ? 0.5 : 0.2,
                                          ),
                                  ),
                                ),
                                AnimatedSwitcher(
                                  duration: const Duration(milliseconds: 200),
                                  child: switch (hintFor(i)) {
                                    final suit? => _SlotHint(
                                      key: ValueKey(suit),
                                      suit: suit,
                                    ),
                                    null => const SizedBox(height: 30),
                                  },
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ),
            ),
          for (var i = 0; i < count; i++)
            if (slots[i] case final card?)
              AnimatedPositioned(
                key: ValueKey('slot_${card.id}'),
                duration: const Duration(milliseconds: 300),
                curve: Curves.easeOutBack,
                left: _x(i),
                top: 0,
                child: Column(
                  children: [
                    AnimatedScale(
                      scale: _over == i ? 0.94 : 1,
                      duration: const Duration(milliseconds: 160),
                      curve: Curves.easeOutCubic,
                      child: TableDraggable(
                        ghost: false,
                        data: CardDrag(card.id, fromSlot: true),
                        enabled: widget.enabled,
                        feedback: _SlotFace(card: card),
                        landing: PlayingCard(card: card),
                        onDroppedOutside: () => widget.onReturn(card.id),
                        // Click to put it back in the hand; drag to move
                        // it to another slot.
                        child: MouseRegion(
                          cursor: widget.enabled
                              ? SystemMouseCursors.click
                              : SystemMouseCursors.basic,
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: widget.enabled
                                ? () {
                                    HapticFeedback.selectionClick();
                                    widget.onReturn(card.id);
                                  }
                                : null,
                            child: FlyInFromHand(
                              cardId: card.id,
                              child: CardAnchor(
                                id: card.id,
                                slot: true,
                                card: card,
                                child: _SlotFace(card: card),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      height: 14,
                      child: Text(
                        captionFor(card).toUpperCase(),
                        style: AppType.sans(
                          size: 10,
                          weight: FontWeight.w600,
                          letterSpacing: 1.1,
                          color: CardVisuals.chalkFaint,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          // Drop zones on top; they take drags but let taps and pickups
          // through to the cards underneath.
          for (var i = 0; i < count; i++)
            Positioned(
              left: _x(i) - PlaySlots.gap / 2,
              top: -8,
              width: w + PlaySlots.gap,
              height: h + 16,
              child: DragTarget<CardDrag>(
                hitTestBehavior: HitTestBehavior.translucent,
                onWillAcceptWithDetails: (_) => widget.enabled,
                onMove: (_) => _setOver(i),
                onLeave: (_) {
                  if (_over == i) _setOver(null);
                },
                onAcceptWithDetails: (details) {
                  HapticFeedback.lightImpact();
                  _setOver(null);
                  if (!details.data.fromSlot) {
                    CardAnchors.justDropped = details.data.cardId;
                  }
                  widget.onPlace(details.data.cardId, i);
                },
                builder: (context, _, _) => const SizedBox.expand(),
              ),
            ),
        ],
      ),
    );
  }
}

/// A faint suit and the role it plays, printed on an empty slot like the
/// markings on a card table.
class _SlotHint extends StatelessWidget {
  final CardSuit suit;
  const _SlotHint({super.key, required this.suit});

  @override
  Widget build(BuildContext context) {
    final color = CardVisuals.chalk.withValues(alpha: 0.34);
    return SizedBox(
      height: 30,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          SuitPip(suit: suit, size: 10, color: color),
          const SizedBox(height: 4),
          Text(
            CardVisuals.suitRole(suit).toUpperCase(),
            style: AppType.sans(
              size: 9,
              weight: FontWeight.w700,
              letterSpacing: 1.3,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class _SlotOutlinePainter extends CustomPainter {
  /// 0 at rest, 1 when a card hovers over the slot.
  final double strength;

  const _SlotOutlinePainter({this.strength = 0});

  @override
  void paint(Canvas canvas, Size size) {
    final rrect = RRect.fromRectAndRadius(
      (Offset.zero & size).deflate(0.5),
      const Radius.circular(CardVisuals.cardRadius - 1),
    );
    if (strength > 0) {
      canvas.drawRRect(
        rrect,
        Paint()..color = CardVisuals.chalk.withValues(alpha: 0.05 * strength),
      );
    }
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1 + strength * 0.5
      ..color = CardVisuals.chalk.withValues(alpha: 0.24 + 0.4 * strength);

    for (final metric in (Path()..addRRect(rrect)).computeMetrics()) {
      double d = 0;
      while (d < metric.length) {
        canvas.drawPath(metric.extractPath(d, d + 5), paint);
        d += 9;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _SlotOutlinePainter oldDelegate) =>
      oldDelegate.strength != strength;
}

/// What the hand will send, read in order; the hand it makes, said plainly;
/// and the one card that would make it better.
class ComboLine extends StatelessWidget {
  final HandCombo combo;
  final List<PromptCard> cards;
  final ComboUpgrade? upgrade;

  const ComboLine({
    super.key,
    required this.combo,
    required this.cards,
    this.upgrade,
  });

  @override
  Widget build(BuildContext context) {
    final next = upgrade;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          cards.map((c) => c.title).join('  →  '),
          textAlign: TextAlign.center,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppType.sans(
            size: 14,
            weight: FontWeight.w500,
            color: CardVisuals.chalk,
          ),
        ),
        const SizedBox(height: 6),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 220),
          switchInCurve: Curves.easeOutCubic,
          transitionBuilder: (child, a) => FadeTransition(
            opacity: a,
            child: SlideTransition(
              position: Tween(
                begin: const Offset(0, 0.25),
                end: Offset.zero,
              ).animate(a),
              child: child,
            ),
          ),
          // One card, or cards that don't combine, aren't a hand: say
          // nothing rather than name a "hand" worth ×1.
          // A lone card says what it does instead, so the line isn't a gap.
          child: combo.baseMultiplier <= 1
              ? SizedBox(
                  key: const ValueKey('none'),
                  height: 20,
                  child: cards.length == 1
                      ? Text(
                          cards.first.subtitle,
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppType.sans(
                            size: 12.5,
                            color: CardVisuals.chalkMuted,
                          ),
                        )
                      : null,
                )
              : Row(
                  key: ValueKey(combo.name),
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      combo.name,
                      style: AppType.serif(
                        size: 15,
                        weight: FontWeight.w600,
                        color: CardVisuals.chalk,
                      ),
                    ),
                    const SizedBox(width: 8),
                    MultBadge(combo: combo, onFelt: true),
                    const SizedBox(width: 10),
                    Flexible(
                      child: Text(
                        combo.description,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppType.sans(
                          size: 12.5,
                          color: CardVisuals.chalkMuted,
                        ),
                      ),
                    ),
                  ],
                ),
        ),
        const SizedBox(height: 6),
        AnimatedOpacity(
          opacity: next == null ? 0 : 1,
          duration: const Duration(milliseconds: 180),
          child: next == null
              ? const SizedBox(height: 16)
              : Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Add ',
                      style: AppType.sans(
                        size: 12,
                        color: CardVisuals.chalkFaint,
                      ),
                    ),
                    ...[
                      SuitPip(
                        suit: next.suit,
                        size: 10,
                        color: CardVisuals.chalkMuted,
                      ),
                      Text(
                        ' ${next.title} for ',
                        style: AppType.sans(
                          size: 12,
                          color: CardVisuals.chalkFaint,
                        ),
                      ),
                    ],
                    Text(
                      '${next.combo.name} ${next.combo.multLabel}',
                      style: AppType.sans(
                        size: 12,
                        weight: FontWeight.w600,
                        color: CardVisuals.chalkMuted,
                      ),
                    ),
                  ],
                ),
        ),
      ],
    );
  }
}

/// How much a hand multiplies what the agent gets done, as a small gold
/// stamp: the one number worth reading before you play.
class MultBadge extends StatelessWidget {
  final HandCombo combo;
  final bool onFelt;
  const MultBadge({super.key, required this.combo, this.onFelt = false});

  @override
  Widget build(BuildContext context) {
    final strong = combo.baseMultiplier > 1;
    final ink = onFelt
        ? (strong ? CardVisuals.gold : CardVisuals.chalkMuted)
        : (strong ? const Color(0xFF8A6A1E) : CardVisuals.inkMutedOnStock);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
      decoration: BoxDecoration(
        color: ink.withValues(alpha: strong ? 0.14 : 0.08),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: ink.withValues(alpha: strong ? 0.5 : 0.25)),
      ),
      child: Text(
        combo.multLabel,
        style: AppType.mono(size: 11.5, weight: FontWeight.w700, color: ink),
      ),
    );
  }
}

// -----------------------------------------------------------------------------

/// A card in a play slot: the same face as in the hand, at slot size.
class _SlotFace extends StatelessWidget {
  final PromptCard card;
  const _SlotFace({required this.card});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: PlaySlots.slotWidth,
      height: PlaySlots.slotHeight,
      child: FittedBox(child: PlayingCard(card: card)),
    );
  }
}

/// A quiet icon button for the header; lit while its panel is open.
