import 'package:deckcode/theme/deck_button.dart';
import 'dart:async';
import 'dart:ui' show ImageFilter;
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:deckcode/theme/app_type.dart';

import 'card_hand.dart' show TableLink;
import 'card_visuals.dart';
import 'package:deckcode/theme/deck_icons.dart';
import 'joker_card.dart';
import 'dealer.dart';
import 'table_provider.dart';

part 'goal_bar.dart';

/// A slip that drops onto the felt for a goal cleared, a combo found, or a
/// Joker earned, then lifts away on its own.
class MomentBanner extends StatefulWidget {
  final TableMoment moment;
  final VoidCallback onDone;

  const MomentBanner({super.key, required this.moment, required this.onDone});

  @override
  State<MomentBanner> createState() => _MomentBannerState();
}

class _MomentBannerState extends State<MomentBanner>
    with TickerProviderStateMixin {
  late final _enter = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 520),
  )..forward();
  late final _burst = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  );
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    HapticFeedback.mediumImpact();
    if (widget.moment.kind != MomentKind.combo) _burst.forward();
    _timer = Timer(const Duration(milliseconds: 3800), _leave);
  }

  Future<void> _leave() async {
    if (!mounted) return;
    await _enter.reverse();
    if (mounted) widget.onDone();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _enter.dispose();
    _burst.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final m = widget.moment;
    final (DeckGlyph glyph, String label, Color accent) = switch (m.kind) {
      MomentKind.goalCleared => (
        DeckGlyph.trophy,
        'GOAL CLEARED',
        CardVisuals.gold,
      ),
      MomentKind.combo => (DeckGlyph.cards, 'NEW HAND', CardVisuals.gold),
      MomentKind.jokerEarned => (
        DeckGlyph.sparkle,
        'HOUSE RULE',
        CardVisuals.gold,
      ),
    };
    return GestureDetector(
      onTap: _leave,
      child: AnimatedBuilder(
        animation: _enter,
        builder: (context, child) {
          final t = Curves.easeOutCubic.transform(_enter.value);
          return Opacity(
            opacity: t,
            child: Transform.translate(
              offset: Offset(0, (1 - t) * -12),
              child: child,
            ),
          );
        },
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.center,
          children: [
            if (m.kind == MomentKind.goalCleared)
              Positioned.fill(
                child: IgnorePointer(
                  child: CustomPaint(
                    painter: _ChipBurst(_burst, color: accent),
                  ),
                ),
              ),
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
                child: Container(
                  padding: const EdgeInsets.fromLTRB(26, 14, 26, 16),
                  decoration: BoxDecoration(
                    color: Color.lerp(
                      CardVisuals.feltDeep,
                      Colors.black,
                      0.35,
                    )!.withValues(alpha: 0.82),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: CardVisuals.chalk.withValues(alpha: 0.1),
                    ),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          DeckIcon(glyph, size: 12, color: accent),
                          const SizedBox(width: 7),
                          Text(
                            label,
                            style: AppType.sans(
                              size: 10,
                              weight: FontWeight.w700,
                              letterSpacing: 1.6,
                              color: accent,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        m.title,
                        style: AppType.serif(
                          size: 22,
                          weight: FontWeight.w500,
                          color: CardVisuals.chalk,
                        ),
                      ),
                      const SizedBox(height: 6),
                      // A gold rule that sweeps out from the middle.
                      AnimatedBuilder(
                        animation: _enter,
                        builder: (context, _) {
                          final w = Curves.easeOutCubic.transform(
                            ((_enter.value - 0.25) / 0.75).clamp(0.0, 1.0),
                          );
                          return Container(
                            width: 120 * w,
                            height: 1.5,
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [
                                  accent.withValues(alpha: 0),
                                  accent,
                                  accent.withValues(alpha: 0),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                      if (m.detail.isNotEmpty) ...[
                        const SizedBox(height: 7),
                        Text(
                          m.detail,
                          style: AppType.sans(
                            size: 12,
                            color: CardVisuals.chalkMuted,
                          ),
                        ),
                      ],
                    ],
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

/// Poker chips thrown up from behind the banner and falling away.
class _ChipBurst extends CustomPainter {
  final Animation<double> t;
  final Color color;
  static final _seeds = List.generate(18, (i) {
    final r = math.Random(i * 7919);
    return (
      angle: -math.pi / 2 + (r.nextDouble() - 0.5) * math.pi * 1.3,
      speed: 90 + r.nextDouble() * 110,
      size: 5 + r.nextDouble() * 4,
      spin: r.nextDouble() * 6,
      tint: r.nextInt(3),
    );
  });

  _ChipBurst(this.t, {required this.color}) : super(repaint: t);

  @override
  void paint(Canvas canvas, Size size) {
    final v = t.value;
    if (v == 0 || v == 1) return;
    final center = size.center(Offset.zero);
    final colors = [color, CardVisuals.inkRed, CardVisuals.stock];
    for (final s in _seeds) {
      final dist = s.speed * Curves.easeOut.transform(v);
      final fall = 160 * v * v;
      final p =
          center +
          Offset(math.cos(s.angle) * dist, math.sin(s.angle) * dist + fall);
      final paint = Paint()
        ..color = colors[s.tint].withValues(alpha: (1 - v).clamp(0.0, 1.0));
      canvas.save();
      canvas.translate(p.dx, p.dy);
      canvas.scale(1, (math.cos(v * 10 + s.spin)).abs().clamp(0.25, 1.0));
      canvas.drawCircle(Offset.zero, s.size, paint);
      canvas.drawCircle(
        Offset.zero,
        s.size * 0.55,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = Colors.white.withValues(alpha: (1 - v) * 0.8),
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_ChipBurst old) => false;
}

/// The table offering a Joker: what it does, why now, keep or pass.
class JokerOfferCard extends StatefulWidget {
  final JokerOffer offer;
  final VoidCallback onKeep;
  final VoidCallback onPass;

  const JokerOfferCard({
    super.key,
    required this.offer,
    required this.onKeep,
    required this.onPass,
  });

  @override
  State<JokerOfferCard> createState() => _JokerOfferCardState();
}

class _JokerOfferCardState extends State<JokerOfferCard>
    with TickerProviderStateMixin {
  late final _enter = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 620),
  )..forward();
  late final _sway = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 3200),
  )..repeat();

  // Reduced motion: it holds still.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      _sway.stop();
    } else if (!_sway.isAnimating) {
      _sway.repeat();
    }
  }

  @override
  void dispose() {
    _enter.dispose();
    _sway.dispose();
    super.dispose();
  }

  String get _because {
    final reason = widget.offer.reason.trim();
    if (reason.isEmpty) return '';
    if (reason.toLowerCase().startsWith('you ')) {
      return 'Because ${reason[0].toLowerCase()}${reason.substring(1)}';
    }
    return reason;
  }

  @override
  Widget build(BuildContext context) {
    final joker = widget.offer.joker;
    final accent = Color(joker.accentColorValue);
    return AnimatedBuilder(
      animation: _enter,
      builder: (context, child) {
        final t = Curves.easeOutBack.transform(_enter.value);
        return Opacity(
          opacity: _enter.value.clamp(0.0, 1.0),
          child: Transform.translate(
            offset: Offset(0, (1 - t) * -18),
            child: Transform.scale(scale: 0.94 + 0.06 * t, child: child),
          ),
        );
      },
      child: Container(
        width: 336,
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
        decoration: BoxDecoration(
          color: CardVisuals.panel,
          borderRadius: BorderRadius.circular(CardVisuals.popoverRadius),
          border: Border.all(color: accent.withValues(alpha: 0.45)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.45),
              blurRadius: 24,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AnimatedBuilder(
                  animation: _sway,
                  builder: (context, child) {
                    final a = _sway.value * 2 * math.pi;
                    return Transform(
                      alignment: Alignment.center,
                      transform: Matrix4.identity()
                        ..setEntry(3, 2, 0.0015)
                        ..translateByDouble(0, math.sin(a) * 2.5, 0, 1)
                        ..rotateZ(math.sin(a + 0.7) * 0.035)
                        ..rotateY(math.sin(a) * 0.18),
                      child: child,
                    );
                  },
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(7),
                      boxShadow: [
                        BoxShadow(
                          color: accent.withValues(alpha: 0.35),
                          blurRadius: 16,
                        ),
                      ],
                    ),
                    child: JokerArt(joker: widget.offer.joker, width: 62),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'HOUSE RULE EARNED',
                        style: AppType.sans(
                          size: 9.5,
                          weight: FontWeight.w700,
                          letterSpacing: 1.4,
                          color: accent,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        joker.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppType.serif(
                          size: 19,
                          weight: FontWeight.w600,
                          color: CardVisuals.chalk,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        joker.tagline,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppType.sans(
                          size: 12.5,
                          color: CardVisuals.chalkMuted,
                          height: 1.35,
                        ),
                      ),
                      if (_because.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            DeckIcon(
                              DeckGlyph.bulb,
                              size: 12,
                              color: accent.withValues(alpha: 0.9),
                            ),
                            const SizedBox(width: 5),
                            Flexible(
                              child: Text(
                                _because,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppType.serif(
                                  size: 12.5,
                                  italic: true,
                                  color: CardVisuals.chalkFaint,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 9),
              decoration: BoxDecoration(
                color: CardVisuals.chalk.withValues(alpha: 0.05),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'In your house rules now, switched off. On, it adds this to every prompt',
                    style: AppType.sans(
                      size: 10.5,
                      color: CardVisuals.chalkFaint,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    joker.rulePrompt,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: AppType.mono(
                      size: 11,
                      color: CardVisuals.chalkMuted,
                      height: 1.45,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Tooltip(
                  message: 'Hide it. It may be offered again later.',
                  waitDuration: const Duration(milliseconds: 400),
                  child: TableLink(label: 'Not now', onTap: widget.onPass),
                ),
                const Spacer(),
                _OfferButton(
                  accent: accent,
                  label: 'Turn it on',
                  tooltip: 'Switch it off again any time in House rules.',
                  onTap: () {
                    HapticFeedback.mediumImpact();
                    widget.onKeep();
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _OfferButton extends StatefulWidget {
  final Color accent;
  final String label;
  final String tooltip;
  final VoidCallback onTap;
  const _OfferButton({
    required this.accent,
    required this.label,
    required this.tooltip,
    required this.onTap,
  });

  @override
  State<_OfferButton> createState() => _OfferButtonState();
}

class _OfferButtonState extends State<_OfferButton> {
  bool _hovered = false;
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: widget.tooltip,
      waitDuration: const Duration(milliseconds: 400),
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() {
          _hovered = false;
          _pressed = false;
        }),
        child: GestureDetector(
          onTapDown: (_) => setState(() => _pressed = true),
          onTapUp: (_) => setState(() => _pressed = false),
          onTapCancel: () => setState(() => _pressed = false),
          onTap: widget.onTap,
          child: AnimatedScale(
            scale: _pressed ? 0.94 : (_hovered ? 1.04 : 1),
            duration: const Duration(milliseconds: 140),
            curve: Curves.easeOutBack,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 140),
              padding: const EdgeInsets.fromLTRB(10, 6, 13, 6),
              decoration: BoxDecoration(
                color: _hovered
                    ? CardVisuals.gold
                    : CardVisuals.gold.withValues(alpha: 0.9),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const DeckIcon(
                    DeckGlyph.plus,
                    size: 15,
                    color: CardVisuals.inkBlack,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    widget.label,
                    style: AppType.sans(
                      size: 12.5,
                      weight: FontWeight.w600,
                      color: CardVisuals.inkBlack,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
