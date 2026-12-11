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
