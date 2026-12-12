import 'package:deckcode/theme/deck_button.dart';
import '../terminal/logic/prompt_attachments.dart';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:deckcode/theme/app_type.dart';
import 'package:deckcode/theme/deck_icons.dart';

import 'card_deck.dart';
import 'card_hand.dart';
import 'playing_card.dart';
import 'card_visuals.dart';
import 'table_provider.dart';

/// The one place you talk to the agent, printed on card stock: picked cards
/// ride along as chips, anything typed goes with them, the agent's settings
/// sit along the bottom, and queued plays wait on top.
class Composer extends StatelessWidget {
  final TextEditingController controller;
  final FocusNode focusNode;
  final List<PromptCard> cards;

  /// The planned combination, before evidence from the run is available.
  final HandCombo? combo;
  final List<QueuedPlay> queue;
  final bool queuePaused;
  final bool busy;
  final String agentLabel;
  final bool simulated;
  final bool awaitingAnswer;
  final String? workingDirectory;

  /// Pickers for the agent, its model, and its other settings.
  final List<Widget> settings;

  /// A suggested goal, offered in the toolbar beside the send chip.
  final Widget? goal;
  final void Function({required bool steer}) onSubmit;
  final VoidCallback onStop;
  final void Function(String cardId) onRemoveCard;

  final void Function(String id) onSendQueuedNow;
  final void Function(String id) onRemoveQueued;
  final VoidCallback onResumeQueue;

  /// Opens the deck to pull a card in.
  final VoidCallback? onAddCard;
  final VoidCallback? onPreview;

  /// Cards still in the hand, so a removed chip can fly back to its place.
  final Set<String> inHand;

  /// Picked cards fly here from the hand (there is no table to land on).
  final bool cardsFromHand;

  /// A card is being dragged toward the table; the composer is where it
  /// will land, so it lights up.
  final bool armed;

  /// A card is being dragged anywhere: show where it can go before it gets
  /// there.
  final bool dragActive;

  const Composer({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.cards,
    this.combo,
    required this.queue,
    required this.queuePaused,
    required this.busy,
    required this.agentLabel,
    this.simulated = false,
    this.awaitingAnswer = false,
    this.workingDirectory,
    this.settings = const [],
    this.goal,
    required this.onSubmit,
    required this.onStop,
    required this.onRemoveCard,
    required this.onSendQueuedNow,
    required this.onRemoveQueued,
    required this.onResumeQueue,
    this.onAddCard,
    this.onPreview,
    this.inHand = const {},
    this.cardsFromHand = false,
    this.armed = false,
    this.dragActive = false,
  });

  static const radius = 14.0;

  String get _hint {
    if (busy) return 'Queue a follow-up for $agentLabel';
    if (awaitingAnswer && cards.isEmpty) {
      return queuePaused
          ? 'Answer $agentLabel here. The queue will stay paused.'
          : 'Answer $agentLabel here.';
    }
    if (queuePaused) return 'Send a message now. The queue will stay paused.';
    if (cards.isNotEmpty) return 'Add a note to this hand (optional)';
    if (agentLabel == 'Demo agent') {
      return 'Type a request to try the demo agent.';
    }
    return 'Ask $agentLabel anything, or pick a few cards';
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        AnimatedSize(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          alignment: Alignment.bottomCenter,
          child: queue.isEmpty
              ? const SizedBox(width: double.infinity)
              : _QueueTray(
                  queue: queue,
                  paused: queuePaused,
                  busy: busy,
                  onSendNow: onSendQueuedNow,
                  onRemove: onRemoveQueued,
                  onResume: onResumeQueue,
                ),
        ),
        Stack(
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              curve: Curves.easeOutCubic,
              decoration: BoxDecoration(
                color: CardVisuals.stock,
                borderRadius: BorderRadius.circular(radius),
                border: Border.all(
                  color: armed
                      ? CardVisuals.gold
                      : CardVisuals.gold.withValues(
                          alpha: dragActive ? 0.45 : 0,
                        ),
                  width: 1.5,
                ),
                boxShadow: [
                  BoxShadow(
                    color: armed
                        ? CardVisuals.gold.withValues(alpha: 0.35)
                        : Colors.black.withValues(alpha: 0.28),
                    blurRadius: armed ? 24 : 18,
                    offset: const Offset(0, 6),
                  ),
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.18),
                    blurRadius: 2,
                    offset: const Offset(0, 1),
                  ),
                ],
              ),
              padding: const EdgeInsets.fromLTRB(14, 10, 10, 8),
              child: ListenableBuilder(
                listenable: controller,
                builder: (context, _) {
                  final mentions = PromptAttachments.mentions(
                    [...cards.map((c) => c.prompt), controller.text].join('\n'),
                  ).toList();
                  final hasContent =
                      controller.text.trim().isNotEmpty || cards.isNotEmpty;
                  final mode = busy && !hasContent
                      ? ChipMode.stop
                      : hasContent
                      ? (busy ? ChipMode.queue : ChipMode.send)
                      : ChipMode.idle;
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // The space for a row of cards is always there: empty, the
                      // input is simply roomier; picking a card fills it without
                      // the composer (or the dock above it) moving.
                      ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 66),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            // Cards ride in a row above the text, which only takes
                            // room when there are cards, or one is being dragged in.
                            AnimatedSize(
                              duration: const Duration(milliseconds: 200),
                              curve: Curves.easeOutCubic,
                              alignment: Alignment.topLeft,
                              child: cards.isEmpty
                                  ? const SizedBox(width: double.infinity)
                                  : Padding(
                                      padding: const EdgeInsets.only(bottom: 4),
                                      child: SizedBox(
                                        height: 28,
                                        child: Row(
                                          children: [
                                            Expanded(
                                              child: SingleChildScrollView(
                                                scrollDirection:
                                                    Axis.horizontal,
                                                child: _ChipRow(
                                                  cards: cards,
                                                  inHand: inHand,
                                                  fromHand: cardsFromHand,
                                                  onRemove: onRemoveCard,
                                                  // While a card is in the air, the end of
                                                  // the row shows where it will go.
                                                  trailing: armed || dragActive
                                                      ? _DropSlot(over: armed)
                                                      : null,
                                                ),
                                              ),
                                            ),
                                            if (onPreview case final preview?)
                                              _InkLink(
                                                label: 'Preview',
                                                tooltip:
                                                    'Inspect requests, pin cards or save this hand  ⌘⇧P',
                                                onTap: preview,
                                              ),
                                            // Before a run the table names
                                            // the hand already; say it once.
                                            if (combo case final c?
                                                when cards.isNotEmpty &&
                                                    cardsFromHand) ...[
                                              const SizedBox(width: 10),
                                              _HandPreview(combo: c),
                                            ],
                                          ],
                                        ),
                                      ),
                                    ),
                            ),
                            Semantics(
                              label: 'Message to agent',
                              child: TextField(
                                controller: controller,
                                focusNode: focusNode,
                                minLines: 1,
                                maxLines: 6,
                                cursorColor: CardVisuals.inkBlack,
                                cursorWidth: 1.5,
                                style: AppType.sans(
                                  size: 14,
                                  color: CardVisuals.inkBlack,
                                ).copyWith(height: 1.45),
                                decoration: InputDecoration(
                                  border: InputBorder.none,
                                  enabledBorder: InputBorder.none,
                                  focusedBorder: InputBorder.none,
                                  filled: false,
                                  isDense: true,
                                  contentPadding: const EdgeInsets.symmetric(
                                    vertical: 6,
                                  ),
                                  hintText: _hint,
                                  hintStyle: AppType.sans(
                                    size: 14,
                                    color: CardVisuals.inkMutedOnStock,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (!simulated && mentions.isNotEmpty)
                        _AttachmentPreview(
                          key: ValueKey((
                            workingDirectory,
                            mentions.join('\n'),
                          )),
                          mentions: mentions,
                          directory: workingDirectory,
                        ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          // "+" pulls any card from the deck, as Codex's "+"
                          // attaches things: first in the toolbar.
                          if (onAddCard case final add?) ...[
                            _AddChip(compact: true, onTap: add),
                            const SizedBox(width: 6),
                          ],
                          Expanded(
                            child: SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: Row(children: settings),
                            ),
                          ),
                          if (goal case final goal?
                              when !busy && !hasContent) ...[
                            const SizedBox(width: 8),
                            goal,
                            const SizedBox(width: 10),
                          ],
                          AnimatedSwitcher(
                            duration: const Duration(milliseconds: 160),
                            child: busy && hasContent
                                ? Padding(
                                    key: const ValueKey('steer'),
                                    padding: const EdgeInsets.only(right: 8),
                                    child: _InkLink(
                                      label: 'Steer now',
                                      keys: '⌘⏎',
                                      tooltip:
                                          'Interrupt $agentLabel and send this instead',
                                      onTap: () => onSubmit(steer: true),
                                    ),
                                  )
                                : const SizedBox.shrink(),
                          ),
                          if (mode == ChipMode.send && cards.isNotEmpty)
                            FilledButton.icon(
                              style: FilledButton.styleFrom(
                                backgroundColor: CardVisuals.inkRed,
                                foregroundColor: CardVisuals.stock,
                                minimumSize: const Size(0, 36),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                ),
                              ),
                              onPressed: () => onSubmit(steer: false),
                              icon: const DeckIcon(DeckGlyph.play, size: 14),
                              label: Text(
                                combo == null
                                    ? 'Play hand'
                                    : combo!.stepCount == 1
                                    ? 'Send 1 request'
                                    : 'Send ${combo!.stepCount} requests',
                              ),
                            )
                          else
                            PokerChipButton(
                              mode: mode,
                              spinning: busy,
                              onTap: mode == ChipMode.stop
                                  ? onStop
                                  : () => onSubmit(steer: false),
                            ),
                        ],
                      ),
                    ],
                  );
                },
              ),
            ),
            // While a card is lifted, the whole composer becomes the place
            // to drop it: impossible to miss, and nothing else is covered.
            Positioned.fill(
              child: IgnorePointer(
                child: AnimatedOpacity(
                  opacity: armed ? 1 : 0,
                  duration: const Duration(milliseconds: 160),
                  child: _DropZone(over: armed),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// A picked card, shown as its own printed corner.
class _CardChip extends StatelessWidget {
  final PromptCard card;
  final VoidCallback onRemove;
  final bool animateIn;

  const _CardChip({
    required this.card,
    required this.onRemove,
    this.animateIn = true,
  });

  @override
  Widget build(BuildContext context) {
    // The whole chip puts the card back, not only its "x".
    final chip = MouseRegion(
      cursor: SystemMouseCursors.click,
      child: DeckButton(
        label: 'Remove ${card.title} from hand',
        onTap: onRemove,
        child: CardChipFace(card: card, onRemove: onRemove),
      ),
    );
    if (!animateIn) return chip;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 240),
      curve: Curves.easeOutCubic,
      builder: (context, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(
          offset: Offset(0, (1 - t) * 6),
          child: child,
        ),
      ),
      child: chip,
    );
  }
}

/// A card as it sits in the composer: its index, suit and title. Also drawn
/// mid-flight while a card turns into it.
class CardChipFace extends StatelessWidget {
  final PromptCard card;
  final VoidCallback? onRemove;

  const CardChipFace({super.key, required this.card, this.onRemove});

  @override
  Widget build(BuildContext context) {
    final ink = CardVisuals.ink(card.suit);
    return Container(
      padding: EdgeInsets.fromLTRB(7, 3, onRemove == null ? 8 : 3, 3),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(5),
        border: Border.all(color: CardVisuals.stockEdge),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            card.rank.symbol,
            style: AppType.serif(
              size: 12.5,
              weight: FontWeight.w600,
              color: ink,
            ),
          ),
          const SizedBox(width: 3),
          SuitPip(suit: card.suit, size: 9, color: ink),
          const SizedBox(width: 7),
          Flexible(
            child: Text(
              card.title,
              maxLines: 1,
              overflow: TextOverflow.clip,
              softWrap: false,
              style: AppType.sans(
                size: 12.5,
                weight: FontWeight.w500,
                color: CardVisuals.inkBlack,
              ),
            ),
          ),
          if (onRemove case final remove?) ...[
            const SizedBox(width: 2),
            _InkIconButton(
              glyph: DeckGlyph.close,
              tooltip: 'Put back',
              onTap: remove,
            ),
          ] else
            const SizedBox(width: 22),
        ],
      ),
    );
  }
}

class _InkIconButton extends StatelessWidget {
  final DeckGlyph glyph;
  final String tooltip;
  final VoidCallback onTap;

  const _InkIconButton({
    required this.glyph,
    required this.tooltip,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(4),
        child: Padding(
          padding: const EdgeInsets.all(3),
          child: DeckIcon(glyph, size: 13, color: CardVisuals.inkMutedOnStock),
        ),
      ),
    );
  }
}

class _InkLink extends StatefulWidget {
  final String label;
  final String? keys;
  final String? tooltip;
  final VoidCallback onTap;

  const _InkLink({
    required this.label,
    required this.onTap,
    this.keys,
    this.tooltip,
  });

  @override
  State<_InkLink> createState() => _InkLinkState();
}

class _InkLinkState extends State<_InkLink> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final color = _hovered ? CardVisuals.inkBlack : CardVisuals.inkMutedOnStock;
    final link = MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: DeckButton(
        onTap: widget.onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                widget.label,
                style: AppType.sans(
                  size: 12,
                  weight: FontWeight.w500,
                  color: color,
                ),
              ),
              if (widget.keys case final keys?) ...[
                const SizedBox(width: 6),
                KeyCaps(keys, color: color),
              ],
            ],
          ),
        ),
      ),
    );
    return widget.tooltip == null
        ? link
        : Tooltip(message: widget.tooltip, child: link);
  }
}

enum ChipMode { idle, send, queue, stop }

/// Send, queue, or stop, as a poker chip tossed onto the table. It turns
/// slowly while the agent works.
class PokerChipButton extends StatefulWidget {
  final ChipMode mode;
  final bool spinning;
  final VoidCallback onTap;

  const PokerChipButton({
    super.key,
    required this.mode,
    required this.spinning,
    required this.onTap,
  });

  static const size = 34.0;

  @override
  State<PokerChipButton> createState() => _PokerChipButtonState();
}

class _PokerChipButtonState extends State<PokerChipButton>
    with TickerProviderStateMixin {
  late final _spin = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 7),
  );
  late final _toss = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 460),
  );
  bool _hovered = false;
  bool _pressed = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncSpin();
  }

  @override
  void didUpdateWidget(PokerChipButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncSpin();
  }

  void _syncSpin() {
    final spin = widget.spinning && !MediaQuery.disableAnimationsOf(context);
    if (spin && !_spin.isAnimating) {
      _spin.repeat();
    } else if (!spin && _spin.isAnimating) {
      _spin.stop();
    }
  }

  @override
  void dispose() {
    _spin.dispose();
    _toss.dispose();
    super.dispose();
  }

  void _tap() {
    if (widget.mode == ChipMode.idle) return;
    HapticFeedback.mediumImpact();
    if (widget.mode != ChipMode.stop &&
        !MediaQuery.disableAnimationsOf(context)) {
      _toss.forward(from: 0);
    }
    widget.onTap();
  }

  @override
  Widget build(BuildContext context) {
    final mode = widget.mode;
    final enabled = mode != ChipMode.idle;
    final (Color base, DeckGlyph glyph, String tip) = switch (mode) {
      ChipMode.stop => (CardVisuals.inkBlack, DeckGlyph.stop, 'Stop'),
      ChipMode.queue => (
        const Color(0xFF2F5E8C),
        DeckGlyph.plus,
        'Add to queue',
      ),
      ChipMode.send => (CardVisuals.inkRed, DeckGlyph.arrowUp, 'Send'),
      ChipMode.idle => (CardVisuals.stockEdge, DeckGlyph.arrowUp, 'Send'),
    };
    const swap = Duration(milliseconds: 180);
    final glyphColor = enabled
        ? Colors.white
        : CardVisuals.inkMutedOnStock.withValues(alpha: 0.7);

    // One clock for the whole button: on a toss the chip spins once under
    // its glyph while chip and glyph hop together, so they never drift.
    return Tooltip(
      message: tip,
      waitDuration: const Duration(milliseconds: 400),
      child: MouseRegion(
        cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() {
          _hovered = false;
          _pressed = false;
        }),
        child: DeckButton(
          label: tip,
          onTapDown: enabled ? (_) => setState(() => _pressed = true) : null,
          onTapUp: enabled ? (_) => setState(() => _pressed = false) : null,
          onTapCancel: () => setState(() => _pressed = false),
          onTap: enabled ? _tap : null,
          child: AnimatedScale(
            scale: _pressed ? 0.9 : (_hovered && enabled ? 1.06 : 1),
            duration: const Duration(milliseconds: 140),
            curve: Curves.easeOutCubic,
            child: SizedBox.square(
              dimension: PokerChipButton.size,
              child: AnimatedBuilder(
                animation: Listenable.merge([_spin, _toss]),
                builder: (context, _) {
                  final t = _toss.value;
                  final turn = Curves.easeInOutCubic.transform(t);
                  final hop = math.sin(t * math.pi);
                  return Transform.translate(
                    offset: Offset(0, hop * -5),
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        Transform.rotate(
                          angle: (_spin.value + turn) * 2 * math.pi,
                          child: TweenAnimationBuilder<Color?>(
                            tween: ColorTween(end: base),
                            duration: swap,
                            curve: Curves.easeOutCubic,
                            builder: (context, color, _) => CustomPaint(
                              size: const Size.square(PokerChipButton.size),
                              painter: _ChipPainter(
                                base: color ?? base,
                                faded: !enabled,
                              ),
                            ),
                          ),
                        ),
                        AnimatedSwitcher(
                          duration: swap,
                          switchInCurve: Curves.easeOutCubic,
                          switchOutCurve: Curves.easeInCubic,
                          transitionBuilder: (child, a) => FadeTransition(
                            opacity: a,
                            child: ScaleTransition(
                              scale: Tween(begin: 0.6, end: 1.0).animate(a),
                              child: child,
                            ),
                          ),
                          child: DeckIcon(
                            glyph,
                            key: ValueKey(glyph),
                            size: 16,
                            weight: 2.2,
                            color: glyphColor,
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ChipPainter extends CustomPainter {
  final Color base;
  final bool faded;

  const _ChipPainter({required this.base, required this.faded});

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2;
    canvas.drawCircle(c, r, Paint()..color = base);

    // Edge spots, the way a casino chip is striped around its rim.
    final spot = Paint()
      ..color = Colors.white.withValues(alpha: faded ? 0.55 : 0.92);
    for (var i = 0; i < 6; i++) {
      canvas.save();
      canvas.translate(c.dx, c.dy);
      canvas.rotate(i * math.pi / 3);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(0, -r + 3.2), width: 5.5, height: 5),
          const Radius.circular(1.2),
        ),
        spot,
      );
      canvas.restore();
    }

    canvas.drawCircle(
      c,
      r - 8,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = Colors.white.withValues(alpha: faded ? 0.3 : 0.45),
    );
  }

  @override
  bool shouldRepaint(_ChipPainter old) =>
      old.base != base || old.faded != faded;
}

class _QueueTray extends StatelessWidget {
  final List<QueuedPlay> queue;
  final bool paused;
  final bool busy;
  final void Function(String id) onSendNow;
  final void Function(String id) onRemove;
  final VoidCallback onResume;

  const _QueueTray({
    required this.queue,
    required this.paused,
    required this.busy,
    required this.onSendNow,
    required this.onRemove,
    required this.onResume,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.symmetric(horizontal: 14),
      padding: const EdgeInsets.fromLTRB(12, 5, 8, 9),
      decoration: const BoxDecoration(
        color: Color(0xFFE6DCC6),
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(Composer.radius - 4),
        ),
      ),
      child: Column(
        children: [
          Row(
            children: [
              DeckIcon(
                DeckGlyph.clock,
                size: 13,
                color: CardVisuals.inkMutedOnStock,
              ),
              const SizedBox(width: 6),
              // Why it is waiting is the goal bar's to say; here, only what
              // is queued and how to get it going.
              Expanded(
                child: Text(
                  paused
                      ? 'Queue paused · ${queue.length} waiting'
                      : 'Up next · ${queue.length} queued',
                  style: AppType.sans(
                    size: 11.5,
                    weight: FontWeight.w500,
                    color: CardVisuals.inkMutedOnStock,
                  ),
                ),
              ),
              if (paused) _InkLink(label: 'Resume queue', onTap: onResume),
            ],
          ),
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 104),
            child: ListView.builder(
              primary: false,
              shrinkWrap: true,
              itemExtent: 26,
              itemCount: queue.length,
              itemBuilder: (context, index) {
                final play = queue[index];
                return _QueueRow(
                  key: ValueKey(play.id),
                  play: play,
                  sendLabel: busy ? 'Steer now' : 'Send now',
                  onSendNow: () => onSendNow(play.id),
                  onRemove: () => onRemove(play.id),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _QueueRow extends StatelessWidget {
  final QueuedPlay play;
  final String sendLabel;
  final VoidCallback onSendNow;
  final VoidCallback onRemove;

  const _QueueRow({
    super.key,
    required this.play,
    required this.sendLabel,
    required this.onSendNow,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 26,
      child: Row(
        children: [
          const SizedBox(width: 19),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 105),
            child: Text(
              play.destination,
              overflow: TextOverflow.ellipsis,
              style: AppType.sans(
                size: 12,
                weight: FontWeight.w600,
                color: CardVisuals.inkMutedOnStock,
              ),
            ),
          ),
          const SizedBox(width: 10),
          for (final card in play.cards.take(4))
            Padding(
              padding: const EdgeInsets.only(right: 4),
              child: SuitPip(
                suit: card.suit,
                size: 8,
                color: CardVisuals.ink(card.suit),
              ),
            ),
          if (play.cards.isNotEmpty) const SizedBox(width: 2),
          Expanded(
            child: Text(
              [
                if (play.branch != null) 'On ${play.branch}',
                play.label,
                ?play.note,
              ].join('  ·  '),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppType.sans(size: 12.5, color: CardVisuals.inkBlack),
            ),
          ),
          _InkLink(label: sendLabel, onTap: onSendNow),
          _InkIconButton(
            glyph: DeckGlyph.close,
            tooltip: 'Remove from queue',
            onTap: onRemove,
          ),
        ],
      ),
    );
  }
}

/// A dashed slot for one more card; opens the deck.
class _AddChip extends StatefulWidget {
  final bool compact;
  final VoidCallback onTap;
  const _AddChip({required this.compact, required this.onTap});

  @override
  State<_AddChip> createState() => _AddChipState();
}

class _AddChipState extends State<_AddChip> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final color = _hovered ? CardVisuals.inkBlack : CardVisuals.inkMutedOnStock;
    return Tooltip(
      message: 'Search cards  ⌘P',
      waitDuration: const Duration(milliseconds: 500),
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: DeckButton(
          label: 'Add a card from the deck',
          onTap: widget.onTap,
          child: CustomPaint(
            painter: _DashedRRect(
              color: color.withValues(alpha: _hovered ? 0.7 : 0.35),
            ),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 140),
              padding: EdgeInsets.symmetric(
                horizontal: widget.compact ? 6 : 9,
                vertical: 4,
              ),
              decoration: BoxDecoration(
                color: CardVisuals.inkBlack.withValues(
                  alpha: _hovered ? 0.05 : 0,
                ),
                borderRadius: BorderRadius.circular(5),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DeckIcon(DeckGlyph.plus, size: 13, color: color),
                  if (!widget.compact) ...[
                    const SizedBox(width: 4),
                    Text('Card', style: AppType.sans(size: 12, color: color)),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DashedRRect extends CustomPainter {
  final Color color;
  final double radius;
  final double inset;
  final double width;
  const _DashedRRect({
    required this.color,
    this.radius = 5,
    this.inset = 0.5,
    this.width = 1,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          (Offset.zero & size).deflate(inset),
          Radius.circular(radius),
        ),
      );
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = width;
    for (final metric in path.computeMetrics()) {
      for (var d = 0.0; d < metric.length; d += 6) {
        canvas.drawPath(metric.extractPath(d, d + 3), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedRRect old) =>
      old.color != color || old.width != width;
}

/// What the picked cards make: the hand's name and its multiplier. Cards
/// that don't combine aren't a hand, so it says nothing for them.
class _HandPreview extends StatelessWidget {
  final HandCombo combo;
  const _HandPreview({required this.combo});

  @override
  Widget build(BuildContext context) {
    final strong = combo.baseMultiplier > 1;
    const gold = Color(0xFF8A6A1E);
    final ink = strong ? gold : CardVisuals.inkMutedOnStock;
    if (!strong) return const SizedBox.shrink();
    return Tooltip(
      message:
          '${combo.name}: ${combo.description}.\n'
          'Verified work can earn ${combo.multLabel}.',
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 180),
        child: Row(
          key: ValueKey('${combo.name}_${combo.baseMultiplier}'),
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              combo.name,
              style: AppType.serif(
                size: 13,
                weight: FontWeight.w600,
                color: CardVisuals.inkBlack,
              ),
            ),
            const SizedBox(width: 7),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
              decoration: BoxDecoration(
                color: ink.withValues(alpha: strong ? 0.12 : 0.07),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: ink.withValues(alpha: strong ? 0.45 : 0.22),
                ),
              ),
              child: Text(
                combo.multLabel,
                style: AppType.mono(
                  size: 11.5,
                  weight: FontWeight.w700,
                  color: ink,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The composer as a drop target: a dashed gold frame over it that says
/// what letting go does.
class _DropZone extends StatelessWidget {
  final bool over;
  const _DropZone({required this.over});

  @override
  Widget build(BuildContext context) {
    const ink = Color(0xFF8A6A1E);
    return AnimatedContainer(
      duration: const Duration(milliseconds: 140),
      decoration: BoxDecoration(
        color: Color.lerp(
          CardVisuals.stock,
          CardVisuals.gold,
          over ? 0.28 : 0.12,
        )!.withValues(alpha: 0.94),
        borderRadius: BorderRadius.circular(Composer.radius),
      ),
      child: CustomPaint(
        painter: _DashedRRect(
          color: CardVisuals.gold.withValues(alpha: over ? 1 : 0.7),
          radius: Composer.radius - 3,
          inset: 5,
          width: over ? 2 : 1.5,
        ),
        child: Center(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              DeckIcon(
                over ? DeckGlyph.check : DeckGlyph.plus,
                size: 16,
                weight: 2.2,
                color: ink,
              ),
              const SizedBox(width: 8),
              Text(
                over ? 'Let go to play it' : 'Drop here to play it',
                style: AppType.sans(
                  size: 14,
                  weight: FontWeight.w600,
                  color: ink,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The spot a dragged card will land: a dashed chip that says so.
class _DropSlot extends StatelessWidget {
  /// The card is over a spot that takes it right now.
  final bool over;
  const _DropSlot({required this.over});

  @override
  Widget build(BuildContext context) {
    const ink = Color(0xFF8A6A1E);
    return AnimatedContainer(
      duration: const Duration(milliseconds: 140),
      height: 26,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: CardVisuals.gold.withValues(alpha: over ? 0.22 : 0.08),
        borderRadius: BorderRadius.circular(5),
        border: Border.all(
          color: CardVisuals.gold.withValues(alpha: over ? 1 : 0.55),
          width: over ? 1.5 : 1,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const DeckIcon(DeckGlyph.plus, size: 13, weight: 2.2, color: ink),
          const SizedBox(width: 6),
          Text(
            over ? 'Let go to play it' : 'Drop here to play it',
            style: AppType.sans(
              size: 12.5,
              weight: FontWeight.w600,
              color: ink,
            ),
          ),
        ],
      ),
    );
  }
}

/// For chips drawn mid-flight: shows the remove "x" so the flying chip
/// matches the real one exactly; the flight ignores the pointer anyway.
void _inert() {}

/// The picked cards as chips. With no table showing, a picked card flies in
/// from the hand (or the deck) and a removed one flies back.
class _ChipRow extends StatefulWidget {
  final List<PromptCard> cards;
  final Set<String> inHand;
  final bool fromHand;
  final void Function(String cardId) onRemove;
  final Widget? trailing;

  const _ChipRow({
    required this.cards,
    required this.inHand,
    required this.fromHand,
    required this.onRemove,
    this.trailing,
  });

  @override
  State<_ChipRow> createState() => _ChipRowState();
}

class _ChipRowState extends State<_ChipRow> {
  /// Chips whose card is still flying in from the hand.
  final _landing = <String>{};

  @override
  void didUpdateWidget(_ChipRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.fromHand) return;
    final before = {for (final c in oldWidget.cards) c.id};
    final now = {for (final c in widget.cards) c.id};
    for (final card in widget.cards) {
      if (before.contains(card.id)) continue;
      // Picked from the deck: it flies in from where it sat there.
      final launched = CardAnchors.takeLaunch(card.id);
      final dropped = launched == null ? CardAnchors.takeDrop(card.id) : null;
      final from =
          launched ??
          CardAnchors.catchFlight(card.id) ??
          dropped ??
          CardAnchors.rectOf(card.id);
      if (from == null) continue;
      _landing.add(card.id);
      // The card in the hand turns into its chip: same box, reshaped.
      CardAnchors.morph(
        context,
        id: card.id,
        from: from,
        fromAngle: launched != null
            ? 0
            : dropped != null
            ? CardAnchors.dropLean.remove(card.id) ?? 0
            : CardAnchors.angles[card.id] ?? 0,
        fromChild: PlayingCard(card: card, compact: true),
        // Thrown down rather than tapped: it hits the table first.
        slam: dropped != null,
        to: () => CardAnchors.chipRectOf(card.id),
        toChild: CardChipFace(card: card, onRemove: _inert),
        toRadius: 5,
        onLanded: () {
          if (mounted) setState(() => _landing.remove(card.id));
        },
      );
    }
    for (final card in oldWidget.cards) {
      if (now.contains(card.id) || !widget.inHand.contains(card.id)) continue;
      if (CardAnchors.isDiscarding(card.id)) continue;
      final from =
          CardAnchors.catchFlight(card.id) ?? CardAnchors.chipRectOf(card.id);
      if (from == null) continue;
      // And back: the chip grows into the card at its place in the fan.
      CardAnchors.morph(
        context,
        id: card.id,
        from: from,
        fromChild: CardChipFace(card: card, onRemove: _inert),
        fromRadius: 5,
        to: () => CardAnchors.rectOf(card.id),
        toAngle: () => CardAnchors.angles[card.id] ?? 0,
        toChild: PlayingCard(card: card, compact: true),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    _landing.removeWhere((id) => !widget.cards.any((c) => c.id == id));
    return Row(
      children: [
        for (final card in widget.cards)
          Padding(
            key: ValueKey(card.id),
            padding: const EdgeInsets.only(right: 6),
            child: CardAnchor(
              id: card.id,
              chip: true,
              // While its card is morphing in, the chip holds its place
              // unseen; the flight ends exactly on it, so it just appears.
              child: Opacity(
                opacity: _landing.contains(card.id) ? 0 : 1,
                child: _CardChip(
                  card: card,
                  animateIn: !widget.fromHand,
                  onRemove: () => widget.onRemove(card.id),
                ),
              ),
            ),
          ),
        ?widget.trailing,
      ],
    );
  }
}

class _AttachmentPreview extends StatefulWidget {
  final List<String> mentions;
  final String? directory;
  const _AttachmentPreview({super.key, required this.mentions, this.directory});
  @override
  State<_AttachmentPreview> createState() => _AttachmentPreviewState();
}

class _AttachmentPreviewState extends State<_AttachmentPreview> {
  late final files = PromptAttachments.resolve(
    widget.mentions,
    widget.directory,
  );
  @override
  Widget build(BuildContext context) => FutureBuilder<PromptAttachments>(
    future: files,
    builder: (context, snapshot) {
      final paths = snapshot.data?.files;
      final label = paths == null
          ? 'Checking attachments…'
          : paths.isEmpty
          ? 'No files attached'
          : 'Attaching · ${paths.join(", ")}';
      return Tooltip(
        message: label,
        child: Text(
          label,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: AppType.sans(size: 12, color: CardVisuals.inkMutedOnStock),
        ),
      );
    },
  );
}
