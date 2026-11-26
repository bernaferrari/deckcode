import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:deckcode/theme/app_type.dart';
import 'package:deckcode/theme/deck_icons.dart';
import 'card_deck.dart';
import 'card_visuals.dart';
import 'table_provider.dart' show JokerOffer;

/// House rules are the table's Jokers: standing instructions added to every
/// prompt while they are on. This file draws them and the control that turns
/// them on and off.

/// The rule's accent, pulled toward the deck's inks so it sits with the
/// cream card stock instead of glowing like a UI badge.
Color jokerAccent(JokerCard joker) =>
    Color.lerp(Color(joker.accentColorValue), CardVisuals.inkBlack, 0.18)!;

IconData jokerIcon(JokerCard joker) => switch (joker.iconId) {
  'flask' => Icons.science_outlined,
  'scissors' => Icons.content_cut_rounded,
  'crown' => Icons.workspace_premium_outlined,
  'shield_check' => Icons.verified_user_outlined,
  'check_circle' => Icons.task_alt_rounded,
  _ => Icons.auto_awesome_outlined,
};

/// A rule printed as a small card: an accent band, its emblem, and a corner
/// index. Face down, it shows the deck's back.
class JokerArt extends StatelessWidget {
  final JokerCard? joker;
  final double width;
  final bool faceUp;
  final bool lifted;

  const JokerArt({
    super.key,
    required this.joker,
    this.width = 30,
    this.faceUp = true,
    this.lifted = false,
  });

  @override
  Widget build(BuildContext context) {
    final height = width * 1.4;
    final radius = width * 0.12;
    final joker = this.joker;
    final up = faceUp && joker != null;
    final accent = joker == null ? CardVisuals.backRed : jokerAccent(joker);

    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: CardVisuals.stock,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: CardVisuals.stockEdge, width: 0.6),
        boxShadow: CardVisuals.cardShadow(lift: lifted ? 0.6 : 0),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: !up
            ? const CustomPaint(painter: CardBackPainter())
            : Stack(
                children: [
                  // A printed frame in the rule's colour.
                  Positioned.fill(
                    child: Padding(
                      padding: EdgeInsets.all(width * 0.09),
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: accent.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(radius * 0.6),
                          border: Border.all(
                            color: accent.withValues(alpha: 0.55),
                            width: math.max(0.6, width / 50),
                          ),
                        ),
                      ),
                    ),
                  ),
                  Center(
                    child: Icon(
                      jokerIcon(joker),
                      size: width * 0.46,
                      color: accent,
                    ),
                  ),
                  if (width >= 40)
                    Positioned(
                      top: width * 0.12,
                      left: width * 0.15,
                      child: Text(
                        'J',
                        style: AppType.serif(
                          size: width * 0.2,
                          weight: FontWeight.w700,
                          color: accent,
                        ),
                      ),
                    ),
                ],
              ),
      ),
    );
  }
}

/// The house rules in the header: the rules in play, fanned like a small
/// hand. Clicking opens the full list, where each rule says what it does and
/// can be switched on or off.
class HouseRules extends StatefulWidget {
  final List<JokerCard> jokers;
  final int locked;
  final ValueChanged<JokerCard> onToggle;

  /// Bumps each time a hand is played, so the rules in play give a little
  /// hop to show they applied.
  final int triggerCount;

  /// A rule the table is offering, waiting for a yes or no.
  final JokerOffer? offer;
  final VoidCallback? onKeepOffer;
  final VoidCallback? onPassOffer;

  /// Called when the list opens, so a floating offer can tuck itself away,
  /// and when it closes, which settles the NEW mark.
  final VoidCallback? onOpened;
  final VoidCallback? onClosed;

  const HouseRules({
    super.key,
    required this.jokers,
    required this.locked,
    required this.onToggle,
    this.triggerCount = 0,
    this.offer,
    this.onKeepOffer,
    this.onPassOffer,
    this.onOpened,
    this.onClosed,
  });

  static const explanation =
      'House rules are added to every prompt you send while they are on.';

  @override
  State<HouseRules> createState() => _HouseRulesState();
}

class _HouseRulesState extends State<HouseRules>
    with SingleTickerProviderStateMixin {
  final _portal = OverlayPortalController();
  final _link = LayerLink();
  bool _hovered = false;
  late final _hop = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 520),
  );

  @override
  void didUpdateWidget(HouseRules oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.triggerCount != oldWidget.triggerCount) {
      Future.delayed(const Duration(milliseconds: 500), () {
        if (mounted) _hop.forward(from: 0);
      });
    }
  }

  @override
  void dispose() {
    _hop.dispose();
    super.dispose();
  }

  void _toggleOpen() {
    HapticFeedback.selectionClick();
    if (_portal.isShowing) {
      _portal.hide();
      widget.onClosed?.call();
    } else {
      _portal.show();
      widget.onOpened?.call();
    }
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final active = widget.jokers.where((j) => j.isActive).toList();
    final open = _portal.isShowing;

    return CompositedTransformTarget(
      link: _link,
      child: OverlayPortal(
        controller: _portal,
        overlayChildBuilder: (context) => _RulesPanel(
          link: _link,
          jokers: widget.jokers,
          locked: widget.locked,
          offer: widget.offer,
          onKeepOffer: widget.onKeepOffer,
          onPassOffer: widget.onPassOffer,
          onToggle: (j) {
            widget.onToggle(j);
          },
          onClose: () {
            setState(_portal.hide);
            widget.onClosed?.call();
          },
        ),
        child: Tooltip(
          message: open ? '' : HouseRules.explanation,
          waitDuration: const Duration(milliseconds: 600),
          child: MouseRegion(
            cursor: SystemMouseCursors.click,
            onEnter: (_) => setState(() => _hovered = true),
            onExit: (_) => setState(() => _hovered = false),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _toggleOpen,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 120),
                height: 34,
                padding: const EdgeInsets.fromLTRB(10, 0, 8, 0),
                decoration: BoxDecoration(
                  color: CardVisuals.chalk.withValues(
                    alpha: open ? 0.1 : (_hovered ? 0.06 : 0),
                  ),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _Fan(jokers: active, hop: _hop, spread: _hovered || open),
                    const SizedBox(width: 9),
                    Text(
                      'House rules',
                      style: AppType.sans(
                        size: 12.5,
                        weight: FontWeight.w500,
                        color: _hovered || open
                            ? CardVisuals.chalk
                            : CardVisuals.chalkMuted,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '${active.length}',
                      style: AppType.mono(
                        size: 11,
                        color: active.isEmpty
                            ? CardVisuals.chalkFaint
                            : CardVisuals.gold,
                      ),
                    ),
                    if (widget.offer != null) ...[
                      const SizedBox(width: 7),
                      const _NewDot(),
                    ],
                    const SizedBox(width: 4),
                    DeckIcon(
                      DeckGlyph.chevronDown,
                      size: 13,
                      color: CardVisuals.chalkFaint,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The rules in play, overlapped like a held hand.
class _Fan extends StatelessWidget {
  final List<JokerCard> jokers;
  final Animation<double> hop;
  final bool spread;

  const _Fan({required this.jokers, required this.hop, required this.spread});

  static const _w = 17.0;

  @override
  Widget build(BuildContext context) {
    if (jokers.isEmpty) {
      return Container(
        width: _w,
        height: _w * 1.4,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(2.5),
          border: Border.all(color: CardVisuals.chalk.withValues(alpha: 0.3)),
        ),
      );
    }
    final step = spread ? 12.0 : 8.0;
    final n = jokers.length;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      curve: Curves.easeOutCubic,
      width: _w + (n - 1) * step + 4,
      height: _w * 1.4 + 6,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          for (final (i, j) in jokers.indexed)
            AnimatedPositioned(
              duration: const Duration(milliseconds: 160),
              curve: Curves.easeOutCubic,
              left: i * step + 2,
              top: 3,
              child: AnimatedBuilder(
                animation: hop,
                builder: (context, child) {
                  final t = ((hop.value - i * 0.12) / 0.6).clamp(0.0, 1.0);
                  final rise = math.sin(t * math.pi) * 4;
                  final mid = (n - 1) / 2;
                  final tilt = (i - mid) * (spread ? 0.12 : 0.08);
                  return Transform.translate(
                    offset: Offset(0, -rise),
                    child: Transform.rotate(angle: tilt, child: child),
                  );
                },
                child: JokerArt(joker: j, width: _w),
              ),
            ),
        ],
      ),
    );
  }
}

/// Takes keyboard focus when it appears, even from a focused text field, so
/// Escape reaches the panel. (`autofocus` won't take it from another widget.)
class _TakeFocus extends StatefulWidget {
  final Widget child;
  const _TakeFocus({required this.child});

  @override
  State<_TakeFocus> createState() => _TakeFocusState();
}

class _TakeFocusState extends State<_TakeFocus> {
  final _node = FocusNode(debugLabel: 'house rules');

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _node.requestFocus();
    });
  }

  @override
  void dispose() {
    _node.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      Focus(focusNode: _node, child: widget.child);
}

/// Every rule, what it does, and whether it is on.
class _RulesPanel extends StatelessWidget {
  final LayerLink link;
  final List<JokerCard> jokers;
  final int locked;
  final ValueChanged<JokerCard> onToggle;
  final VoidCallback onClose;
  final JokerOffer? offer;
  final VoidCallback? onKeepOffer;
  final VoidCallback? onPassOffer;

  const _RulesPanel({
    required this.link,
    required this.jokers,
    required this.locked,
    required this.onToggle,
    required this.onClose,
    this.offer,
    this.onKeepOffer,
    this.onPassOffer,
  });

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned.fill(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onClose,
          ),
        ),
        CompositedTransformFollower(
          link: link,
          targetAnchor: Alignment.bottomRight,
          followerAnchor: Alignment.topRight,
          offset: const Offset(0, 8),
          child: CallbackShortcuts(
            bindings: {
              const SingleActivator(LogicalKeyboardKey.escape): onClose,
            },
            child: _TakeFocus(
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: 1),
                duration: const Duration(milliseconds: 180),
                curve: Curves.easeOutCubic,
                builder: (context, t, child) => Opacity(
                  opacity: t,
                  child: Transform.translate(
                    offset: Offset(0, (1 - t) * -6),
                    child: Transform.scale(
                      scale: 0.97 + 0.03 * t,
                      alignment: Alignment.topRight,
                      child: child,
                    ),
                  ),
                ),
                child: Material(
                  color: CardVisuals.stock,
                  elevation: 12,
                  shadowColor: Colors.black,
                  borderRadius: BorderRadius.circular(10),
                  child: SizedBox(
                    width: 340,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(6, 14, 6, 8),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            child: Text(
                              'House rules',
                              style: AppType.serif(
                                size: 17,
                                weight: FontWeight.w600,
                                color: CardVisuals.inkBlack,
                              ),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            child: Text(
                              'Added to every prompt while on.',
                              style: AppType.sans(
                                size: 12,
                                color: CardVisuals.inkMutedOnStock,
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                          for (final j in jokers)
                            _RuleRow(
                              joker: j,
                              fresh: j.id == offer?.joker.id,
                              onTap: () => onToggle(j),
                            ),
                          if (locked > 0) _LockedRow(count: locked),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _RuleRow extends StatefulWidget {
  final JokerCard joker;
  final VoidCallback onTap;

  /// Just earned: marked NEW until the list is closed.
  final bool fresh;
  const _RuleRow({
    required this.joker,
    required this.onTap,
    this.fresh = false,
  });

  @override
  State<_RuleRow> createState() => _RuleRowState();
}

class _RuleRowState extends State<_RuleRow> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final j = widget.joker;
    final on = j.isActive;
    return Tooltip(
      message: j.rulePrompt,
      waitDuration: const Duration(milliseconds: 700),
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {
            HapticFeedback.selectionClick();
            widget.onTap();
          },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 110),
            padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
            decoration: BoxDecoration(
              color: _hovered
                  ? CardVisuals.inkBlack.withValues(alpha: 0.05)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(6),
            ),
            child: Row(
              children: [
                AnimatedOpacity(
                  duration: const Duration(milliseconds: 160),
                  opacity: on ? 1 : 0.45,
                  child: JokerArt(joker: j, width: 30, lifted: on && _hovered),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            j.name,
                            style: AppType.sans(
                              size: 13,
                              weight: FontWeight.w600,
                              color: on
                                  ? CardVisuals.inkBlack
                                  : CardVisuals.inkMutedOnStock,
                            ),
                          ),
                          if (widget.fresh) ...[
                            const SizedBox(width: 7),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 5,
                                vertical: 1.5,
                              ),
                              decoration: BoxDecoration(
                                color: CardVisuals.gold,
                                borderRadius: BorderRadius.circular(3),
                              ),
                              child: Text(
                                'NEW',
                                style: AppType.sans(
                                  size: 9,
                                  weight: FontWeight.w700,
                                  letterSpacing: 0.8,
                                  color: CardVisuals.inkBlack,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 1),
                      Text(
                        j.tagline,
                        style: AppType.sans(
                          size: 11.5,
                          color: CardVisuals.inkMutedOnStock,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                _Switch(on: on, color: jokerAccent(j)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Switch extends StatelessWidget {
  final bool on;
  final Color color;
  const _Switch({required this.on, required this.color});

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      curve: Curves.easeOutCubic,
      width: 30,
      height: 18,
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: on ? color : CardVisuals.stockEdge,
        borderRadius: BorderRadius.circular(99),
      ),
      child: AnimatedAlign(
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOutCubic,
        alignment: on ? Alignment.centerRight : Alignment.centerLeft,
        child: Container(
          width: 14,
          height: 14,
          decoration: const BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
          ),
        ),
      ),
    );
  }
}

class _LockedRow extends StatelessWidget {
  final int count;
  const _LockedRow({required this.count});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 6),
      child: Row(
        children: [
          SizedBox(
            width: 30,
            height: 42,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                for (var i = 0; i < math.min(count, 3); i++)
                  Positioned(
                    left: i * 2.0,
                    top: -i * 2.0,
                    child: const JokerArt(joker: null, width: 26),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              '$count more to earn. Clearing a goal wins one, and the table '
              'offers rules for what you keep asking for.',
              style: AppType.sans(
                size: 11.5,
                color: CardVisuals.inkMutedOnStock,
              ).copyWith(height: 1.35),
            ),
          ),
        ],
      ),
    );
  }
}

/// A small gold dot: something new is waiting here.
class _NewDot extends StatelessWidget {
  const _NewDot();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 7,
      height: 7,
      decoration: BoxDecoration(
        color: CardVisuals.gold,
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: CardVisuals.gold.withValues(alpha: 0.6),
            blurRadius: 6,
          ),
        ],
      ),
    );
  }
}
