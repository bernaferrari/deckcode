import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:deckcode/terminal/models/chat_message.dart';
import 'package:deckcode/theme/app_type.dart';
import 'card_visuals.dart';
import 'score_tally.dart';
import 'turn_state.dart';

/// The session's chips in the header. Clicking opens what they were won
/// on: one bar per hand, in the order played.
class ScoreButton extends StatefulWidget {
  final List<(UserMessage, HandScore)> hands;
  const ScoreButton({super.key, required this.hands});

  @override
  State<ScoreButton> createState() => _ScoreButtonState();
}

class _ScoreButtonState extends State<ScoreButton> {
  final _portal = OverlayPortalController();
  bool _hovered = false;

  int get _total => widget.hands.fold(0, (sum, h) => sum + h.$2.total);

  void _toggle() {
    HapticFeedback.selectionClick();
    setState(() => _portal.isShowing ? _portal.hide() : _portal.show());
  }

  @override
  Widget build(BuildContext context) {
    final total = _total;
    if (total == 0) return const SizedBox.shrink();
    // Laid out from the chip's own rect, not a follower layer, so tooltips
    // in the panel can place themselves.
    return OverlayPortal.overlayChildLayoutBuilder(
      controller: _portal,
      overlayChildBuilder: (context, info) {
        final anchor = MatrixUtils.transformRect(
          info.childPaintTransform,
          Offset.zero & info.childSize,
        );
        return Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => setState(_portal.hide),
              ),
            ),
            Positioned(
              left: (anchor.left - 8).clamp(
                8.0,
                math.max(8.0, MediaQuery.sizeOf(context).width - 368),
              ),
              top: anchor.bottom + 10,
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: 1),
                duration: const Duration(milliseconds: 180),
                curve: Curves.easeOutCubic,
                builder: (context, t, child) => Opacity(
                  opacity: t,
                  child: Transform.translate(
                    offset: Offset(0, (1 - t) * -6),
                    child: child,
                  ),
                ),
                child: _ScorePanel(hands: widget.hands, total: total),
              ),
            ),
          ],
        );
      },
      child: Tooltip(
        message: _portal.isShowing
            ? ''
            : 'See which reviews and checks earned chips',
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          onEnter: (_) => setState(() => _hovered = true),
          onExit: (_) => setState(() => _hovered = false),
          child: GestureDetector(
            onTap: _toggle,
            child: AnimatedScale(
              scale: _hovered ? 1.05 : 1,
              duration: const Duration(milliseconds: 120),
              child: TweenAnimationBuilder<double>(
                tween: Tween(end: total.toDouble()),
                duration: const Duration(milliseconds: 900),
                curve: Curves.easeOutCubic,
                builder: (context, v, _) =>
                    ChipBadge(value: v.round(), size: 12.5),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ScorePanel extends StatelessWidget {
  final List<(UserMessage, HandScore)> hands;
  final int total;
  const _ScorePanel({required this.hands, required this.total});

  @override
  Widget build(BuildContext context) {
    final totals = [for (final h in hands) h.$2.total];
    final best = totals.reduce(math.max);
    final avg = (total / totals.length).round();
    final shown = hands.length > 30 ? hands.sublist(hands.length - 30) : hands;
    final faint = AppType.sans(size: 12, color: CardVisuals.chalkFaint);

    return Material(
      color: CardVisuals.panel,
      elevation: 14,
      shadowColor: Colors.black,
      borderRadius: BorderRadius.circular(CardVisuals.popoverRadius),
      child: Container(
        width: 360,
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(CardVisuals.popoverRadius),
          border: Border.all(color: CardVisuals.panelEdge),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              hands.first.$1.simulated
                  ? 'Demo chips · simulated'
                  : 'Chips this session',
              style: faint,
            ),
            const SizedBox(height: 2),
            Text(
              '$total',
              style: AppType.serif(
                size: 34,
                weight: FontWeight.w600,
                color: CardVisuals.gold,
              ),
            ),
            Text(
              '${hands.length} ${hands.length == 1 ? 'scored turn' : 'scored turns'}'
              '  ·  best $best  ·  average $avg',
              style: AppType.sans(size: 12.5, color: CardVisuals.chalkMuted),
            ),
            const SizedBox(height: 10),
            Text(
              'A reported review and passing checks each earn 20 chips once per turn. A combination can multiply them. Chips track progress and unlock nothing.',
              style: AppType.sans(size: 13, color: CardVisuals.chalkMuted),
            ),
            const SizedBox(height: 18),
            SizedBox(
              height: 110,
              child: _Bars(hands: shown, best: best),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Text(
                  hands.length > shown.length
                      ? 'Last ${shown.length} scored turns'
                      : 'First scored turn',
                  style: faint,
                ),
                const Spacer(),
                Text('Latest', style: faint),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// One bar per hand, oldest on the left; the newest at full gold. Hover a
/// bar for the hand and what it won.
class _Bars extends StatelessWidget {
  final List<(UserMessage, HandScore)> hands;
  final int best;
  const _Bars({required this.hands, required this.best});

  static String _label(UserMessage m) {
    final name = m.hand?.card ?? m.hand?.name;
    if (name != null && name.isNotEmpty) return name;
    final text = m.text.split('\n').first.trim();
    return text.length > 40 ? '${text.substring(0, 39)}…' : text;
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        const gap = 2.0;
        final n = hands.length;
        final w = math.min(22.0, (c.maxWidth - gap * (n - 1)) / n);
        return Container(
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(
                color: CardVisuals.chalk.withValues(alpha: 0.15),
              ),
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (final (i, (user, score)) in hands.indexed) ...[
                if (i > 0) const SizedBox(width: gap),
                Tooltip(
                  message:
                      'Hand ${i + 1}  ·  ${_label(user)}\n'
                      '${score.explanation}\n'
                      '${score.total} chips',
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      if (score.total == best && best > 0 && w >= 20)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 3),
                          child: Text(
                            '$best',
                            style: AppType.mono(
                              size: 10,
                              color: CardVisuals.chalkMuted,
                            ),
                          ),
                        ),
                      TweenAnimationBuilder<double>(
                        tween: Tween(begin: 0, end: 1),
                        duration: Duration(milliseconds: 300 + i * 18),
                        curve: Curves.easeOutCubic,
                        builder: (context, t, _) => Container(
                          width: w,
                          height: math.max(
                            2,
                            (c.maxHeight - 18) * score.total / best * t,
                          ),
                          decoration: BoxDecoration(
                            color: CardVisuals.gold.withValues(
                              alpha: i == n - 1 ? 1 : 0.55,
                            ),
                            borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(4),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}
