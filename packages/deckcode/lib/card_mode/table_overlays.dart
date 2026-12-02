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

/// The goal, docked on top of the composer. Suggested goals can be started;
/// a started goal keeps the agent working turn after turn until its checks
/// clear, and can be paused, resumed, or stopped.
class GoalBar extends StatefulWidget {
  final TableGoal goal;
  final GoalRun? run;
  final int cleared;
  final VoidCallback onStart;
  final VoidCallback onPause;
  final VoidCallback onResume;
  final VoidCallback onStop;
  final VoidCallback onSwap;

  const GoalBar({
    super.key,
    required this.goal,
    required this.run,
    required this.cleared,
    required this.onStart,
    required this.onPause,
    required this.onResume,
    required this.onStop,
    required this.onSwap,
  });

  @override
  State<GoalBar> createState() => _GoalBarState();
}

class _GoalBarState extends State<GoalBar> with SingleTickerProviderStateMixin {
  bool _open = false;
  Timer? _tick;
  late final _spin = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(GoalBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  void _sync() {
    final running = widget.run?.running ?? false;
    if (running && _tick == null) {
      _tick = Timer.periodic(
        const Duration(seconds: 1),
        (_) => setState(() {}),
      );
    } else if (!running && _tick != null) {
      _tick?.cancel();
      _tick = null;
    }
    final spin = running && !MediaQuery.disableAnimationsOf(context);
    if (spin && !_spin.isAnimating) _spin.repeat();
    if (!spin && _spin.isAnimating) _spin.stop();
  }

  @override
  void dispose() {
    _tick?.cancel();
    _spin.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final goal = widget.goal;
    final run = widget.run?.goalId == goal.id ? widget.run : null;
    final running = run?.running ?? false;
    final paused = run != null && !running;

    final label = running
        ? 'Goal'
        : paused
        ? 'Paused goal'
        : 'Suggested goal';
    final Widget lead = running
        ? RotationTransition(
            turns: _spin,
            child: const CustomPaint(
              size: Size(14, 14),
              painter: _RingPainter(),
            ),
          )
        : DeckIcon(
            paused ? DeckGlyph.pause : DeckGlyph.flag,
            size: 15,
            color: paused ? CardVisuals.gold : CardVisuals.chalkMuted,
          );

    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      margin: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: Color.lerp(CardVisuals.feltDeep, Colors.black, 0.22),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
        border: Border.all(
          color: running
              ? CardVisuals.gold.withValues(alpha: 0.4)
              : CardVisuals.chalk.withValues(alpha: 0.1),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedSize(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            alignment: Alignment.bottomCenter,
            child: _open
                ? _GoalDetail(goal: goal, cleared: widget.cleared)
                : const SizedBox(width: double.infinity),
          ),
          SizedBox(
            height: 34,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 8, 0),
              child: Row(
                children: [
                  lead,
                  const SizedBox(width: 8),
                  Text(
                    label,
                    style: AppType.sans(
                      size: 12.5,
                      weight: FontWeight.w600,
                      color: CardVisuals.chalk,
                    ),
                  ),
                  const SizedBox(width: 7),
                  Expanded(
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 240),
                      layoutBuilder: (current, previous) => Stack(
                        alignment: Alignment.centerLeft,
                        children: [...previous, ?current],
                      ),
                      child: Text(
                        key: ValueKey(goal.id),
                        paused && run.pausedBecause != null
                            ? '${goal.title}  ·  ${run.pausedBecause}'
                            : goal.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppType.sans(
                          size: 12.5,
                          color: CardVisuals.chalkMuted,
                        ),
                      ),
                    ),
                  ),
                  // Progress only means something once the goal is under way.
                  if (run != null) ...[
                    const SizedBox(width: 10),
                    _GoalProgress(goal: goal),
                  ],
                  if (run != null) ...[
                    const SizedBox(width: 10),
                    Text(
                      formatGoalTime(run.elapsed(DateTime.now())),
                      style: AppType.mono(
                        size: 11.5,
                        color: CardVisuals.chalkFaint,
                      ),
                    ),
                  ],
                  const SizedBox(width: 6),
                  if (run == null) ...[
                    _BarAction(
                      icon: DeckGlyph.sync,
                      tooltip: 'Show a different goal',
                      onTap: widget.onSwap,
                    ),
                    _StartButton(onTap: widget.onStart),
                  ] else ...[
                    _BarAction(
                      icon: DeckGlyph.trash,
                      tooltip: 'Stop working on this goal',
                      onTap: widget.onStop,
                    ),
                    _BarAction(
                      icon: running ? DeckGlyph.pause : DeckGlyph.play,
                      tooltip: running
                          ? 'Pause after this turn'
                          : 'Resume: the agent keeps going',
                      onTap: running ? widget.onPause : widget.onResume,
                      accent: paused,
                    ),
                  ],
                  _BarAction(
                    icon: _open ? DeckGlyph.chevronDown : DeckGlyph.chevronUp,
                    tooltip: _open ? 'Hide details' : 'What this goal needs',
                    onTap: () => setState(() => _open = !_open),
                  ),
                ],
              ),
            ),
          ),
          if (run != null) _GoalTrack(goal: goal),
        ],
      ),
    );
  }
}

String _checkList(TableGoal goal) => [
  for (final c in goal.checks) '${c.done ? '✓' : '·'}  ${c.label}',
].join('\n');

/// How many checks are done, as a quiet count: "1/3". The track along the
/// bar's bottom edge shows the same thing at a glance.
class _GoalProgress extends StatelessWidget {
  final TableGoal goal;
  const _GoalProgress({required this.goal});

  @override
  Widget build(BuildContext context) {
    final done = goal.checks.where((c) => c.done).length;
    final total = goal.checks.length;
    return Tooltip(
      message: _checkList(goal),
      child: Text.rich(
        TextSpan(
          children: [
            TextSpan(
              text: '$done',
              style: AppType.mono(
                size: 11.5,
                weight: FontWeight.w600,
                color: done > 0 ? CardVisuals.gold : CardVisuals.chalkMuted,
              ),
            ),
            TextSpan(
              text: '/$total',
              style: AppType.mono(size: 11.5, color: CardVisuals.chalkFaint),
            ),
          ],
        ),
      ),
    );
  }
}

/// The goal's progress along the bottom edge of the bar: one segment per
/// check, each filling gold from the left as its check is met.
class _GoalTrack extends StatelessWidget {
  final TableGoal goal;
  const _GoalTrack({required this.goal});

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: _checkList(goal),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 0, 14, 7),
        child: Row(
          children: [
            for (final (i, c) in goal.checks.indexed) ...[
              if (i > 0) const SizedBox(width: 4),
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(2),
                  child: SizedBox(
                    height: 3,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        ColoredBox(
                          color: CardVisuals.chalk.withValues(alpha: 0.1),
                        ),
                        TweenAnimationBuilder<double>(
                          tween: Tween(end: c.done ? 1 : 0),
                          duration: const Duration(milliseconds: 600),
                          curve: Curves.easeOutCubic,
                          builder: (context, t, _) => FractionallySizedBox(
                            alignment: Alignment.centerLeft,
                            widthFactor: t,
                            child: const DecoratedBox(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  colors: [Color(0xFFB8913A), CardVisuals.gold],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _GoalDetail extends StatelessWidget {
  final TableGoal goal;
  final int cleared;
  const _GoalDetail({required this.goal, required this.cleared});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Tooltip(
            message: cleared == 0
                ? 'Clearing a goal wins a house rule'
                : '$cleared ${cleared == 1 ? 'goal' : 'goals'} cleared',
            child: _GoalChip(cleared: cleared, done: goal.cleared),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  goal.title,
                  style: AppType.serif(
                    size: 15,
                    italic: true,
                    color: CardVisuals.chalk,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  goal.why,
                  style: AppType.sans(
                    size: 11.5,
                    color: CardVisuals.chalkFaint,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  runSpacing: 6,
                  children: [
                    for (final (i, check) in goal.checks.indexed) ...[
                      if (i > 0)
                        _Link(lit: goal.checks[i - 1].done && check.done),
                      _CheckPill(check: check),
                    ],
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

class _RingPainter extends CustomPainter {
  const _RingPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(1.5);
    canvas.drawArc(
      rect,
      0,
      math.pi * 2,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = CardVisuals.chalk.withValues(alpha: 0.15),
    );
    canvas.drawArc(
      rect,
      -math.pi / 2,
      math.pi * 1.2,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round
        ..color = CardVisuals.gold,
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) => false;
}

/// A goal the table suggests but nobody has started, as a quiet line in
/// the composer's toolbar rather than a strip of its own. Once started it
/// becomes the [GoalBar] docked above.
class SuggestedGoal extends StatefulWidget {
  final TableGoal goal;
  final VoidCallback onStart;
  final VoidCallback onSwap;
  const SuggestedGoal({
    super.key,
    required this.goal,
    required this.onStart,
    required this.onSwap,
  });

  @override
  State<SuggestedGoal> createState() => _SuggestedGoalState();
}

class _SuggestedGoalState extends State<SuggestedGoal> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final goal = widget.goal;
    final ink = CardVisuals.inkBlack;
    final muted = CardVisuals.inkMutedOnStock;
    final steps = goal.checks.map((c) => c.label).join('  →  ');
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Tooltip(
          message:
              '${goal.why}\n$steps\nThe agent keeps working until every check '
              'passes.',
          waitDuration: const Duration(milliseconds: 400),
          child: MouseRegion(
            cursor: SystemMouseCursors.click,
            onEnter: (_) => setState(() => _hovered = true),
            onExit: (_) => setState(() => _hovered = false),
            child: DeckButton(
              label: 'Start goal: ${goal.title}',
              onTap: () {
                HapticFeedback.mediumImpact();
                widget.onStart();
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 120),
                height: 28,
                padding: const EdgeInsets.fromLTRB(9, 0, 4, 0),
                decoration: BoxDecoration(
                  color: ink.withValues(alpha: _hovered ? 0.07 : 0.035),
                  borderRadius: BorderRadius.circular(
                    CardVisuals.controlRadius,
                  ),
                  border: Border.all(color: CardVisuals.stockEdge),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    DeckIcon(DeckGlyph.flag, size: 14, color: muted),
                    const SizedBox(width: 6),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 220),
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 200),
                        child: Text(
                          key: ValueKey(goal.id),
                          goal.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppType.sans(size: 12.5, color: ink),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 120),
                      padding: const EdgeInsets.fromLTRB(5, 2, 8, 2),
                      decoration: BoxDecoration(
                        color: _hovered ? ink : ink.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(5),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          DeckIcon(
                            DeckGlyph.play,
                            size: 12,
                            color: _hovered ? CardVisuals.stock : ink,
                          ),
                          const SizedBox(width: 2),
                          Text(
                            'Start goal',
                            style: AppType.sans(
                              size: 11.5,
                              weight: FontWeight.w600,
                              color: _hovered ? CardVisuals.stock : ink,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 2),
        Tooltip(
          message: 'Suggest a different goal',
          waitDuration: const Duration(milliseconds: 400),
          child: IconButton(
            onPressed: widget.onSwap,
            visualDensity: VisualDensity.compact,
            iconSize: 15,
            style: IconButton.styleFrom(
              minimumSize: const Size(28, 28),
              padding: EdgeInsets.zero,
            ),
            icon: DeckIcon(DeckGlyph.sync, size: 15, color: muted),
          ),
        ),
      ],
    );
  }
}

class _BarAction extends StatefulWidget {
  final DeckGlyph icon;
  final String tooltip;
  final VoidCallback onTap;
  final bool accent;
  const _BarAction({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.accent = false,
  });

  @override
  State<_BarAction> createState() => _BarActionState();
}

class _BarActionState extends State<_BarAction> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final color = widget.accent
        ? CardVisuals.gold
        : CardVisuals.chalk.withValues(alpha: _hovered ? 1 : 0.72);
    return Tooltip(
      message: widget.tooltip,
      waitDuration: const Duration(milliseconds: 400),
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: DeckButton(
          label: widget.tooltip,
          onTap: () {
            HapticFeedback.selectionClick();
            widget.onTap();
          },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            width: 24,
            height: 24,
            margin: const EdgeInsets.symmetric(horizontal: 2),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(6),
              color: CardVisuals.chalk.withValues(alpha: _hovered ? 0.1 : 0),
            ),
            child: DeckIcon(widget.icon, size: 16, color: color),
          ),
        ),
      ),
    );
  }
}

class _StartButton extends StatefulWidget {
  final VoidCallback onTap;
  const _StartButton({required this.onTap});

  @override
  State<_StartButton> createState() => _StartButtonState();
}

class _StartButtonState extends State<_StartButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message:
          'Hand this goal to the agent. It keeps going until the checks '
          'clear, or you pause it.',
      waitDuration: const Duration(milliseconds: 500),
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          onTap: () {
            HapticFeedback.mediumImpact();
            widget.onTap();
          },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            margin: const EdgeInsets.symmetric(horizontal: 4),
            padding: const EdgeInsets.fromLTRB(7, 3, 10, 3),
            decoration: BoxDecoration(
              color: _hovered
                  ? CardVisuals.gold
                  : CardVisuals.gold.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: CardVisuals.gold.withValues(alpha: 0.7),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                DeckIcon(
                  DeckGlyph.play,
                  size: 14,
                  color: _hovered ? CardVisuals.inkBlack : CardVisuals.gold,
                ),
                const SizedBox(width: 3),
                Text(
                  'Start',
                  style: AppType.sans(
                    size: 11.5,
                    weight: FontWeight.w600,
                    color: _hovered ? CardVisuals.inkBlack : CardVisuals.gold,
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

/// A gold-rimmed chip that counts cleared goals and glows when this one
/// clears.
class _GoalChip extends StatelessWidget {
  final int cleared;
  final bool done;
  const _GoalChip({required this.cleared, required this.done});

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 400),
      curve: Curves.easeOutBack,
      width: 30,
      height: 30,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: CardVisuals.feltDeep,
        border: Border.all(
          color: CardVisuals.gold.withValues(alpha: done ? 1 : 0.7),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: CardVisuals.gold.withValues(alpha: done ? 0.55 : 0.12),
            blurRadius: done ? 14 : 6,
          ),
        ],
      ),
      child: CustomPaint(
        painter: const _ChipRimPainter(),
        child: Center(
          child: cleared == 0
              ? const DeckIcon(
                  DeckGlyph.flag,
                  size: 13,
                  color: CardVisuals.gold,
                )
              : Text(
                  '$cleared',
                  style: AppType.mono(
                    size: 12,
                    weight: FontWeight.w600,
                    color: CardVisuals.gold,
                  ),
                ),
        ),
      ),
    );
  }
}

class _ChipRimPainter extends CustomPainter {
  const _ChipRimPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2 - 4;
    final paint = Paint()
      ..color = CardVisuals.gold.withValues(alpha: 0.35)
      ..strokeWidth = 2.2
      ..style = PaintingStyle.stroke;
    for (var i = 0; i < 6; i++) {
      final a = i * math.pi / 3;
      canvas.drawArc(
        Rect.fromCircle(center: c, radius: r),
        a - 0.16,
        0.32,
        false,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_ChipRimPainter old) => false;
}

class _Link extends StatelessWidget {
  final bool lit;
  const _Link({required this.lit});

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 400),
      width: 14,
      height: 1.5,
      margin: const EdgeInsets.symmetric(horizontal: 2),
      color: lit
          ? CardVisuals.gold.withValues(alpha: 0.8)
          : CardVisuals.chalk.withValues(alpha: 0.14),
    );
  }
}

class _CheckPill extends StatelessWidget {
  final GoalCheck check;
  const _CheckPill({required this.check});

  @override
  Widget build(BuildContext context) {
    final done = check.done;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutCubic,
      padding: const EdgeInsets.fromLTRB(7, 4, 10, 4),
      decoration: BoxDecoration(
        color: done
            ? CardVisuals.gold.withValues(alpha: 0.16)
            : CardVisuals.chalk.withValues(alpha: 0.03),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: done
              ? CardVisuals.gold.withValues(alpha: 0.75)
              : CardVisuals.chalk.withValues(alpha: 0.14),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 420),
            transitionBuilder: (child, a) => ScaleTransition(
              scale: CurvedAnimation(parent: a, curve: Curves.elasticOut),
              child: child,
            ),
            child: done
                ? const DeckIcon(
                    DeckGlyph.check,
                    key: ValueKey('done'),
                    size: 13,
                    color: CardVisuals.gold,
                  )
                : Container(
                    key: const ValueKey('open'),
                    width: 9,
                    height: 9,
                    margin: const EdgeInsets.all(2),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: CardVisuals.chalk.withValues(alpha: 0.35),
                        width: 1.2,
                      ),
                    ),
                  ),
          ),
          const SizedBox(width: 5),
          Text(
            check.label,
            style: AppType.sans(
              size: 11.5,
              weight: done ? FontWeight.w600 : FontWeight.w400,
              color: done ? CardVisuals.chalk : CardVisuals.chalkMuted,
            ),
          ),
        ],
      ),
    );
  }
}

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
