import 'package:material_ui/material_ui.dart';
import 'package:deckcode/theme/deck_icons.dart';
import 'package:deckcode/theme/app_type.dart';

enum PlanStepState { pending, active, done }

/// Splits a plan line (`[x] …`, `[>] …`, `- [ ] …`) into its state and text.
(PlanStepState, String) parsePlanStep(String item) {
  final match = RegExp(r'^(?:- )?\[([ x>])\] ?').firstMatch(item.trim());
  final text = item.trim().substring(match?.end ?? 0);
  final state = switch (match?.group(1)) {
    'x' => PlanStepState.done,
    '>' => PlanStepState.active,
    _ => PlanStepState.pending,
  };
  return (state, text.startsWith('- ') ? text.substring(2) : text);
}

/// The agent's checklist for this turn.
class PlanWidget extends StatelessWidget {
  final List<String> items;

  /// The agent is working on this plan right now; otherwise the active step
  /// is shown as where it stopped, not as spinning.
  final bool live;

  const PlanWidget({super.key, required this.items, this.live = true});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    if (items.isEmpty) return const SizedBox.shrink();

    final steps = items.map(parsePlanStep).toList();
    final done = steps.where((s) => s.$1 == PlanStepState.done).length;
    final muted = colorScheme.onSurface.withValues(alpha: 0.5);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'PLAN  ·  $done OF ${steps.length}',
            style: AppType.sans(
              size: 10,
              weight: FontWeight.w600,
              letterSpacing: 1.2,
              color: muted,
            ),
          ),
          const SizedBox(height: 8),
          for (final (state, text) in steps)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 22,
                    height: 18,
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: switch (state) {
                        PlanStepState.done => DeckIcon(
                          DeckGlyph.check,
                          size: 14,
                          weight: 2,
                          color: muted,
                        ),
                        PlanStepState.active => _ActiveDot(live: live),
                        PlanStepState.pending => Container(
                          width: 7,
                          height: 7,
                          margin: const EdgeInsets.only(left: 2),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(color: muted),
                          ),
                        ),
                      },
                    ),
                  ),
                  Expanded(
                    child: AnimatedDefaultTextStyle(
                      duration: const Duration(milliseconds: 200),
                      style: AppType.sans(
                        size: 13,
                        weight: state == PlanStepState.active
                            ? FontWeight.w500
                            : FontWeight.w400,
                        color: state == PlanStepState.done
                            ? muted
                            : colorScheme.onSurface.withValues(
                                alpha: state == PlanStepState.active ? 1 : 0.75,
                              ),
                      ).copyWith(height: 1.4),
                      child: Text(text),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// The step being worked on: a gold dot that pulses while the agent works,
/// and a half-filled ring once the turn has ended there.
class _ActiveDot extends StatefulWidget {
  final bool live;
  const _ActiveDot({required this.live});

  @override
  State<_ActiveDot> createState() => _ActiveDotState();
}

class _ActiveDotState extends State<_ActiveDot>
    with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );

  @override
  void initState() {
    super.initState();
    _sync();
  }

  @override
  void didUpdateWidget(_ActiveDot oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  void _sync() {
    if (widget.live && !_c.isAnimating) {
      _c.repeat(reverse: true);
    } else if (!widget.live) {
      _c.stop();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const gold = Color(0xFFE2B04A);
    if (!widget.live) {
      return Container(
        width: 9,
        height: 9,
        margin: const EdgeInsets.only(left: 1),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: gold, width: 1.4),
          gradient: const LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: [gold, gold, Color(0x00E2B04A), Color(0x00E2B04A)],
            stops: [0, 0.5, 0.5, 1],
          ),
        ),
      );
    }
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) {
        final t = Curves.easeInOut.transform(_c.value);
        return Container(
          width: 9,
          height: 9,
          margin: const EdgeInsets.only(left: 1),
          decoration: BoxDecoration(
            color: gold,
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: gold.withValues(alpha: 0.25 + 0.35 * t),
                blurRadius: 3 + 5 * t,
              ),
            ],
          ),
        );
      },
    );
  }
}
