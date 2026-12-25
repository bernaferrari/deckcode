import 'card_hand.dart';
import 'package:flutter/foundation.dart';
import 'turn_timeline.dart';
import 'turn_report.dart';
import 'dart:async';
import 'package:deckcode/theme/deck_icons.dart';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:deckcode/terminal/models/chat_message.dart';
import 'package:deckcode/terminal/models/session.dart' as session;
import 'package:deckcode/terminal/widgets/thought_block.dart';
import 'package:deckcode/theme/app_type.dart';

import 'card_visuals.dart';
import 'score_tally.dart';
import 'turn_state.dart';

/// "Read 2 files, ran a command" for a run of tool calls.
String describeToolRun(List<ToolCallMessage> calls) {
  if (calls.length == 1) return calls.single.toolName;
  final counts = <ToolKind, int>{};
  for (final c in calls) {
    counts.update(activityOf(c), (n) => n + 1, ifAbsent: () => 1);
  }
  String phrase(ToolKind kind, int n) => switch (kind) {
    ToolKind.read => n == 1 ? 'read a file' : 'read $n files',
    ToolKind.edit => n == 1 ? 'made an edit' : 'made $n edits',
    ToolKind.run => n == 1 ? 'ran a command' : 'ran $n commands',
    ToolKind.search => n == 1 ? 'searched once' : 'searched $n times',
    ToolKind.other => n == 1 ? 'used a tool' : 'used $n tools',
  };
  final text = [
    for (final kind in ToolKind.values)
      if (counts[kind] case final n?) phrase(kind, n),
  ].join(', ');
  return text[0].toUpperCase() + text.substring(1);
}

DeckGlyph _iconFor(List<ToolCallMessage> calls) {
  final kinds = calls.map((c) => activityOf(c)).toSet();
  if (kinds.contains(ToolKind.edit)) return DeckGlyph.edit;
  if (kinds.contains(ToolKind.run)) return DeckGlyph.terminal;
  if (kinds.contains(ToolKind.search)) return DeckGlyph.search;
  return DeckGlyph.file;
}

/// What you asked, set to the right like a note passed across the table.
class PromptBubble extends StatelessWidget {
  final UserMessage message;
  const PromptBubble({super.key, required this.message});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 18, bottom: 8),
      child: Align(
        alignment: Alignment.centerRight,
        child: FractionallySizedBox(
          widthFactor: 0.78,
          alignment: Alignment.centerRight,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 9,
                ),
                decoration: BoxDecoration(
                  color: CardVisuals.chalk.withValues(alpha: 0.075),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Text(
                  '${message.simulated ? "Demo · " : ""}${session.stripRuleCount(message.text)}',
                  style: AppType.sans(
                    size: 13.5,
                    color: CardVisuals.chalk,
                  ).copyWith(height: 1.45),
                ),
              ),
              if (message.imagePaths.isNotEmpty) ...[
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  children: [
                    for (final p in message.imagePaths)
                      ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: Image.file(
                          File(p),
                          width: 72,
                          height: 72,
                          fit: BoxFit.cover,
                        ),
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// One quiet line for a run of tool calls; opens to show each call.
class ActivityLine extends StatefulWidget {
  final List<ToolCallMessage> calls;
  const ActivityLine({super.key, required this.calls});

  @override
  State<ActivityLine> createState() => _ActivityLineState();
}

class _ActivityLineState extends State<ActivityLine> {
  bool _open = false;
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final calls = widget.calls;
    final running = calls
        .where((c) => c.status == ToolCallStatus.running)
        .lastOrNull;
    final failed = calls.where((c) => c.status == ToolCallStatus.failed).length;
    final label = running != null
        ? running.commandOrTitle
        : describeToolRun(calls);
    final color = running != null || _hovered
        ? CardVisuals.chalk
        : CardVisuals.chalkMuted;

    final text = Text(
      running == null ? label : 'Running · $label',
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: AppType.sans(size: 12.5, color: color),
    );

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          MouseRegion(
            cursor: SystemMouseCursors.click,
            onEnter: (_) => setState(() => _hovered = true),
            onExit: (_) => setState(() => _hovered = false),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => setState(() => _open = !_open),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(
                  children: [
                    DeckIcon(_iconFor(calls), size: 13, color: color),
                    const SizedBox(width: 8),
                    Flexible(child: text),
                    if (failed > 0) ...[
                      const SizedBox(width: 8),
                      Text(
                        failed == 1 ? '1 failed' : '$failed failed',
                        style: AppType.sans(size: 12, color: CardVisuals.alarm),
                      ),
                    ],
                    const SizedBox(width: 4),
                    AnimatedRotation(
                      turns: _open ? 0.25 : 0,
                      duration: const Duration(milliseconds: 150),
                      child: AnimatedOpacity(
                        opacity: _hovered || _open ? 1 : 0,
                        duration: const Duration(milliseconds: 120),
                        child: DeckIcon(
                          DeckGlyph.chevronRight,
                          size: 15,
                          color: color,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topLeft,
            child: _open
                ? Container(
                    width: double.infinity,
                    margin: const EdgeInsets.only(left: 6, top: 2, bottom: 4),
                    padding: const EdgeInsets.only(left: 14),
                    decoration: BoxDecoration(
                      border: Border(
                        left: BorderSide(
                          color: CardVisuals.chalk.withValues(alpha: 0.14),
                          width: 1.5,
                        ),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [for (final c in calls) _CallDetail(call: c)],
                    ),
                  )
                : const SizedBox(width: double.infinity),
          ),
        ],
      ),
    );
  }
}

class _CallDetail extends StatelessWidget {
  final ToolCallMessage call;
  const _CallDetail({required this.call});

  @override
  Widget build(BuildContext context) {
    final output = call.output?.trim();
    final lines = output == null || output.isEmpty
        ? const <String>[]
        : output.split('\n');
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            call.toolName,
            style: AppType.mono(
              size: 11.5,
              color: call.status == ToolCallStatus.failed
                  ? CardVisuals.alarm
                  : CardVisuals.chalkMuted,
            ),
          ),
          if (lines.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 3),
              child: Text(
                [
                  ...lines.take(12),
                  if (lines.length > 12) '… ${lines.length - 12} more lines',
                ].join('\n'),
                style: AppType.mono(
                  size: 11,
                  color: CardVisuals.chalkFaint,
                ).copyWith(height: 1.45),
              ),
            ),
        ],
      ),
    );
  }
}

/// The last line of the transcript: what the agent is doing, or how the turn
/// ended.
class TurnStatusLine extends StatefulWidget {
  final TurnState turn;
  const TurnStatusLine({super.key, required this.turn});

  @override
  State<TurnStatusLine> createState() => _TurnStatusLineState();
}

class _TurnStatusLineState extends State<TurnStatusLine> {
  Timer? _ticker;

  bool get _live =>
      widget.turn.phase == TurnPhase.working ||
      widget.turn.phase == TurnPhase.needsYou;

  @override
  void initState() {
    super.initState();
    _sync();
  }

  @override
  void didUpdateWidget(TurnStatusLine oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  void _sync() {
    if (_live && _ticker == null) {
      _ticker = Timer.periodic(
        const Duration(seconds: 1),
        (_) => setState(() {}),
      );
    } else if (!_live) {
      _ticker?.cancel();
      _ticker = null;
    }
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final turn = widget.turn;
    final elapsed = turn.startedAt == null
        ? ''
        : formatSeconds(DateTime.now().difference(turn.startedAt!));
    final faint = AppType.sans(size: 12.5, color: CardVisuals.chalkFaint);

    final Widget line = switch (turn.phase) {
      TurnPhase.idle => const SizedBox.shrink(),
      TurnPhase.working => Row(
        children: [
          Breathing(
            child: Text(
              turn.detail,
              style: AppType.sans(
                size: 12.5,
                weight: FontWeight.w500,
                color: CardVisuals.chalk,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            elapsed,
            style: AppType.mono(size: 11, color: CardVisuals.chalkFaint),
          ),
        ],
      ),
      TurnPhase.needsYou => Text(
        'Waiting for your answer above  ·  Y allow, N decline',
        style: AppType.sans(size: 12.5, color: CardVisuals.alarm),
      ),
      // A finished turn shows what it scored, then, quietly, how long it
      // took when that is worth saying.
      TurnPhase.done => Row(
        children: [
          if (!turn.stopped)
            HandTally(
              chips: turn.score.chips,
              mult: turn.score.mult,
              chipItems: turn.score.chipItems,
              multItems: turn.score.multItems,
            ),
          if (turn.stopped || (turn.took ?? Duration.zero).inSeconds >= 3) ...[
            if (!turn.stopped) const SizedBox(width: 14),
            Text(
              '${turn.stopped ? 'Stopped after' : 'Worked for'} '
              '${formatSeconds(turn.took ?? Duration.zero)}',
              style: faint,
            ),
          ],
        ],
      ),
    };

    return Padding(
      padding: const EdgeInsets.only(top: 10, bottom: 4),
      child: Align(alignment: Alignment.centerLeft, child: line),
    );
  }
}

class WorkFoldView extends StatefulWidget {
  final WorkFold fold;
  final bool showRewards;
  final bool open;
  final VoidCallback onToggle;
  final Widget Function(Object item) build;

  const WorkFoldView({
    super.key,
    required this.fold,
    this.showRewards = true,
    required this.open,
    required this.onToggle,
    required this.build,
  });

  @override
  State<WorkFoldView> createState() => _WorkFoldViewState();
}

class _WorkFoldViewState extends State<WorkFoldView> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final fold = widget.fold;
    final showScore =
        widget.showRewards && fold.score.total > 0 && fold.score.mult == 1;
    final evidence = fold.evidence;
    final checks = evidence.checks;
    final secs = fold.took.inSeconds;
    final label = secs < 1
        ? 'Worked briefly'
        : 'Worked for ${formatSeconds(fold.took)}';
    final color = CardVisuals.chalk.withValues(alpha: _hovered ? 1 : 0.8);
    return Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (evidence.editedSinceCheck)
            Text(
              checks.isEmpty
                  ? 'No verification recorded'
                  : 'Changes made since the last check',
              style: AppType.sans(size: 13, color: CardVisuals.chalk),
            ),
          for (final check in checks)
            Text(
              '${check.status == ToolCallStatus.failed ? "Failed" : "Passed"} · ${toolCommand(check.commandOrTitle)}',
              style: AppType.mono(
                size: 13,
                color: check.status == ToolCallStatus.failed
                    ? CardVisuals.alarm
                    : CardVisuals.chalk,
              ),
            ),
          MouseRegion(
            cursor: SystemMouseCursors.click,
            onEnter: (_) => setState(() => _hovered = true),
            onExit: (_) => setState(() => _hovered = false),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: widget.onToggle,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(label, style: AppType.sans(size: 13, color: color)),
                    if (fold.tools > 0)
                      Text(
                        '  ·  ${fold.tools == 1 ? '1 tool' : '${fold.tools} tools'}',
                        style: AppType.sans(size: 13, color: color),
                      ),
                    if (showScore) ...[
                      Text(
                        '  ·  ',
                        style: AppType.sans(
                          size: 13,
                          color: CardVisuals.chalk.withValues(alpha: 0.32),
                        ),
                      ),
                      Tooltip(
                        message: fold.score.explanation,
                        child: Opacity(
                          opacity: 0.8,
                          child: ChipBadge(
                            value: fold.score.total,
                            size: 11,
                            gain: true,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(width: 4),
                    AnimatedRotation(
                      turns: widget.open ? 0.25 : 0,
                      duration: const Duration(milliseconds: 160),
                      child: DeckIcon(
                        DeckGlyph.chevronRight,
                        size: 13,
                        color: color,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topLeft,
            child: widget.open
                ? Padding(
                    padding: const EdgeInsets.only(top: 2, bottom: 6),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final item in fold.items) widget.build(item),
                        // Opened, a small hand shows how its chips were
                        // won; a big one already shows that below.
                        if (showScore)
                          Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: HandTally(
                                chips: fold.score.chips,
                                mult: fold.score.mult,
                                chipItems: fold.score.chipItems,
                                multItems: fold.score.multItems,
                              ),
                            ),
                          ),
                      ],
                    ),
                  )
                : const SizedBox(width: double.infinity),
          ),
        ],
      ),
    );
  }
}

/// Fades the transcript out where the hand rests over it, and further while
/// the hand is raised, so text never shows between the cards. The fade is a
/// mask on the text itself, so the table's lighting shows through untouched.
class FeedFade extends StatelessWidget {
  final ValueListenable<bool> raised;
  final bool sunk;
  final Widget child;
  const FeedFade({
    super.key,
    required this.raised,
    required this.sunk,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: raised,
      builder: (context, up, child) => TweenAnimationBuilder<double>(
        tween: Tween(
          end: up
              ? 240
              : sunk
              ? CardHand.sunkReserve
              : CardHand.restReserve,
        ),
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
        builder: (context, fade, child) => ShaderMask(
          blendMode: BlendMode.dstIn,
          shaderCallback: (bounds) {
            final h = bounds.height <= 0 ? 1.0 : bounds.height;
            final top = (14 / h).clamp(0.0, 0.2);
            // A long, gentle fade that ends just where the cards begin.
            final solid = (1 - (fade - 60) / h).clamp(top, 1.0);
            final bottom = (solid - 48 / h).clamp(top, solid);
            return LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: const [
                Color(0x00000000),
                Color(0xFF000000),
                Color(0xFF000000),
                Color(0x00000000),
              ],
              stops: [0, top, bottom, solid],
            ).createShader(bounds);
          },
          child: child,
        ),
        child: child,
      ),
      child: child,
    );
  }
}
