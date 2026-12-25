import '../terminal/widgets/rich_message.dart';
import 'table_dialog.dart';
import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import '../terminal/models/chat_message.dart';
import '../theme/app_type.dart';
import 'card_visuals.dart';
import '../theme/deck_icons.dart';
import 'turn_report.dart';

/// A receipt is derived from one recorded request, including on session restore.
class CardReceipt extends StatelessWidget {
  final UserMessage user;
  final List<ChatMessage> events;
  final TurnReport report;
  final bool animate;
  const CardReceipt({
    super.key,
    required this.user,
    required this.events,
    required this.report,
    required this.animate,
  });

  @override
  Widget build(BuildContext context) {
    final hand = user.hand!;
    final stopped = events.whereType<SystemMessage>().any(
      (e) => e.endsTurnEarly,
    );
    final failed =
        stopped || report.failedTitles.isNotEmpty && !report.verified;
    final title = hand.card ?? hand.name;
    final tools = events.whereType<ToolCallMessage>().toList();
    final reads = tools
        .where(
          (tool) =>
              tool.status == ToolCallStatus.completed &&
              activityOf(tool) == ToolKind.read,
        )
        .length;
    final answer = events
        .whereType<AgentMessage>()
        .map((e) => e.text)
        .join('\n\n');
    final facts = [
      if (hand.demo) 'Simulated',
      if (stopped)
        'Stopped'
      else if (report.checkFailed)
        'Check failed'
      else if (failed)
        'Tool failed',
      if (reads > 0) '$reads ${reads == 1 ? 'read' : 'reads'}',
      if (report.edits > 0)
        '${report.edits} ${report.edits == 1 ? "edit" : "edits"}',
      if (report.verified && !stopped)
        'Checks passed'
      else if (hand.check && !stopped && !report.checkFailed)
        'No check recorded',
      if (report.hasReview)
        'Reviewed ${report.reviewedFiles.length} '
            '${report.reviewedFiles.length == 1 ? "file" : "files"}'
      else if (report.claimedReview)
        'Review not confirmed',
      if (reads == 0 &&
          report.edits == 0 &&
          !report.verified &&
          !report.claimedReview &&
          !hand.check &&
          !failed)
        if (report.answered) 'Answer ready' else 'No result',
    ];
    final accent = failed ? CardVisuals.inkRed : CardVisuals.inkBlack;
    return Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 4),
      child: SizedBox(
        width: double.infinity,
        child: Wrap(
          spacing: 10,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            TweenAnimationBuilder<double>(
              tween: Tween(
                begin: animate && !MediaQuery.disableAnimationsOf(context)
                    ? 0
                    : 1,
                end: 1,
              ),
              duration: const Duration(milliseconds: 260),
              builder: (context, t, child) => Transform(
                alignment: Alignment.center,
                transform: Matrix4.identity()
                  ..setEntry(3, 2, 0.001)
                  ..rotateX((1 - t) * math.pi / 2),
                child: child,
              ),
              child: TextButton.icon(
                style: TextButton.styleFrom(
                  backgroundColor: CardVisuals.stock,
                  foregroundColor: accent,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(7),
                  ),
                ),
                icon: Transform.rotate(
                  angle: failed ? -.15 : 0,
                  child: DeckIcon(
                    failed ? DeckGlyph.close : DeckGlyph.file,
                    size: 17,
                  ),
                ),
                label: Text(
                  '$title   ·   ${facts.join("  ·  ")}',
                  style: AppType.sans(
                    size: 12,
                    weight: FontWeight.w600,
                    color: accent,
                  ),
                ),
                onPressed: () => showDialog<void>(
                  context: context,
                  builder: (ctx) => TableDialog(
                    title: Text(title),
                    content: SizedBox(
                      width: 540,
                      child: SelectionArea(
                        child: ListView(
                          shrinkWrap: true,
                          children: [
                            if (hand.demo)
                              const Text(
                                'Demo agent · No project files changed',
                              ),
                            Text(user.text),
                            if (report.hasReview)
                              Text(
                                'Read and reported on: ${report.reviewedFiles.join(', ')}',
                              )
                            else if (report.claimedReview)
                              const Text(
                                'The agent says it finished a review, but did not name a file it opened. This does not count toward a goal.',
                              ),
                            const Divider(),
                            for (final tool in tools) ...[
                              Text(
                                '${tool.status.name}   ${tool.commandOrTitle}',
                                style: AppType.mono(
                                  size: 12,
                                  color: CardVisuals.gold,
                                ),
                              ),
                              if (tool.output case final text?)
                                Container(
                                  margin: const EdgeInsets.only(top: 4),
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: Colors.black26,
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    text,
                                    style: AppType.mono(
                                      size: 12,
                                      color: CardVisuals.chalk,
                                    ),
                                  ),
                                ),
                              const SizedBox(height: 10),
                            ],
                            if (answer.isNotEmpty)
                              RichMessageBubble(
                                content: answer,
                                showActions: false,
                              ),
                          ],
                        ),
                      ),
                    ),
                    actions: [
                      if (answer.isNotEmpty)
                        TextButton(
                          onPressed: () async {
                            await Clipboard.setData(
                              ClipboardData(text: answer),
                            );
                            if (ctx.mounted) Navigator.pop(ctx);
                          },
                          child: const Text('Copy answer'),
                        ),
                      TextButton(
                        onPressed: () => Navigator.pop(ctx),
                        child: const Text('Done'),
                      ),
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
