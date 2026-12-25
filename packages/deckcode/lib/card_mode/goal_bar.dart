part of 'table_overlays.dart';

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
                ? 'Done when every check below passes'
                : '$cleared ${cleared == 1 ? 'goal' : 'goals'} done so far',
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
