import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import '../terminal/logic/prompt_resolver.dart';
import '../terminal/terminal_provider.dart';
import '../theme/app_type.dart';
import 'card_deck.dart';
import 'card_visuals.dart';
import 'table_provider.dart';

/// The exact requests the picked cards will send. Reusing it never submits a request.
class HandPreview extends ConsumerStatefulWidget {
  final CardTableState table;
  final String note;
  final bool practice;
  const HandPreview({
    super.key,
    required this.table,
    required this.note,
    this.practice = false,
  });

  @override
  ConsumerState<HandPreview> createState() => _HandPreviewState();
}

class _HandPreviewState extends ConsumerState<HandPreview> {
  late final plan = widget.table.plan;
  late final cards = widget.table.selectedCards;
  late final savedName = widget.table.progress.savedHands.entries
      .where(
        (e) =>
            e.value.length == cards.length &&
            cards.indexed.every((item) => e.value[item.$1] == item.$2),
      )
      .firstOrNull
      ?.key;
  late final name = TextEditingController(
    text: savedName ?? cards.map((c) => c.title).join(' → '),
  );
  late final requests = _resolve();

  Future<List<String>> _resolve() async {
    final terminal = ref.read(terminalProvider.notifier);
    final session = terminal.activeSession;
    final local = widget.table.selectedAgentId == 'local';
    final prompts = <String>[];
    for (final step in plan.steps) {
      final input = plan.request(
        step,
        widget.table.activeJokers,
        note: widget.note,
        shell: local,
      );
      if (widget.table.selectedAgentId == 'demo') {
        prompts.add(input);
        continue;
      }
      final resolved = await resolvePrompt(input, session.workingDirectory);
      if (!mounted) return [];
      prompts.add(
        await terminal.decoratePrompt(
          resolved,
          session,
          first: prompts.isEmpty,
          local: local,
        ),
      );
    }
    return prompts;
  }

  @override
  void dispose() {
    name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final progress = ref.watch(cardTableProvider.select((s) => s.progress));
    final controller = ref.read(cardTableControllerProvider);
    final reusable = cards.every(
      (c) => c.source == CardSource.deck || c.source == CardSource.forged,
    );
    final ink = CardVisuals.inkBlack;
    final muted = CardVisuals.inkMutedOnStock;
    final body = AppType.sans(size: 13, color: ink);
    final caption = AppType.sans(size: 12, color: muted);
    final title = AppType.serif(size: 23, color: ink, weight: FontWeight.w600);
    final count = plan.stepCount;
    return Dialog(
      backgroundColor: CardVisuals.stock,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: SizedBox(
        width: 620,
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(child: Text(savedName ?? 'Preview', style: title)),
                  Text(
                    count == 1 ? '1 request' : '$count requests',
                    style: caption,
                  ),
                  const SizedBox(width: 14),
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: Text('Done', style: body),
                  ),
                ],
              ),
              Text(
                widget.table.selectedAgentId == 'demo'
                    ? 'Demo simulates replies without attaching files or Git context.'
                    : count == 1
                    ? 'Files and Git context refresh when you send.'
                    : 'Requests run in order. Questions and failed checks pause the workflow. Files and Git context refresh before each request.',
                style: caption,
              ),
              const SizedBox(height: 16),
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final card in cards)
                        Row(
                          children: [
                            SuitPip(
                              suit: card.suit,
                              size: 13,
                              color: card.suit.isRed ? CardVisuals.alarm : ink,
                            ),
                            const SizedBox(width: 10),
                            Expanded(child: Text(card.title, style: body)),
                            if (!widget.practice &&
                                card.source == CardSource.deck)
                              TextButton(
                                onPressed:
                                    progress.pins.contains(card.id) ||
                                        progress.pins.length < 2
                                    ? () => controller.togglePin(card.id)
                                    : null,
                                child: Text(
                                  progress.pins.contains(card.id)
                                      ? 'Stop keeping'
                                      : progress.pins.length >= 2
                                      ? '2 kept'
                                      : 'Keep in reach',
                                  style: progress.pins.contains(card.id)
                                      ? body
                                      : caption,
                                ),
                              ),
                          ],
                        ),
                      const SizedBox(height: 10),
                      FutureBuilder<List<String>>(
                        future: requests,
                        builder: (context, result) {
                          if (result.hasError) {
                            return Text(
                              'Could not resolve attachments. Close and retry.',
                              style: body,
                            );
                          }
                          if (!result.hasData) {
                            return Text('Reading context…', style: caption);
                          }
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              for (final (i, text)
                                  in result.requireData.indexed)
                                Container(
                                  margin: const EdgeInsets.only(bottom: 10),
                                  padding: const EdgeInsets.all(14),
                                  decoration: BoxDecoration(
                                    color: ink.withValues(alpha: 0.045),
                                    borderRadius: BorderRadius.circular(9),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        '${i + 1}   ${plan.actionCards.isEmpty ? "Inspect context" : plan.steps[i].title}',
                                        style: AppType.sans(
                                          size: 13,
                                          weight: FontWeight.w600,
                                          color: ink,
                                        ),
                                      ),
                                      const SizedBox(height: 8),
                                      _RequestBody(text: text),
                                    ],
                                  ),
                                ),
                            ],
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              if (widget.practice)
                Text(
                  'Git Diff provides context for both requests. Patch Bug runs first, then Add Tests checks the fix.',
                  style: body,
                )
              else if (reusable) ...[
                Text(
                  'Save the cards in this order. Notes and active rules stay separate.',
                  style: caption,
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: name,
                        style: body,
                        cursorColor: ink,
                        decoration: InputDecoration(
                          isDense: true,
                          hintText: 'Workflow name',
                          hintStyle: caption,
                          enabledBorder: UnderlineInputBorder(
                            borderSide: BorderSide(
                              color: CardVisuals.stockEdge,
                            ),
                          ),
                          focusedBorder: UnderlineInputBorder(
                            borderSide: BorderSide(color: ink),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    if (savedName case final key?)
                      TextButton(
                        onPressed: () {
                          controller.forgetHand(key);
                          Navigator.pop(context);
                        },
                        child: Text('Delete', style: caption),
                      ),
                    ValueListenableBuilder(
                      valueListenable: name,
                      builder: (context, value, _) {
                        final key = value.text.trim();
                        return FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: ink,
                            foregroundColor: CardVisuals.stock,
                          ),
                          onPressed: key.isEmpty
                              ? null
                              : () {
                                  controller.saveHand(key, cards);
                                  Navigator.pop(context);
                                },
                          child: Text(
                            progress.savedHands.containsKey(key)
                                ? 'Update workflow'
                                : 'Save workflow',
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ] else
                Text(
                  'Suggestions and skills belong to this project. A saved workflow can use built-in cards and your own.',
                  style: caption,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RequestBody extends StatefulWidget {
  final String text;
  const _RequestBody({required this.text});
  @override
  State<_RequestBody> createState() => _RequestBodyState();
}

class _RequestBodyState extends State<_RequestBody> {
  bool expanded = false;
  @override
  Widget build(BuildContext context) {
    final text = widget.text;
    final split = text.indexOf('\n\nContext:\n');
    final style = AppType.mono(
      size: 12,
      color: CardVisuals.inkBlack,
      height: 1.5,
    );
    if (split < 0) return SelectableText(text, style: style);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SelectableText(text.substring(0, split), style: style),
        TextButton(
          onPressed: () => setState(() => expanded = !expanded),
          child: Text(
            expanded ? 'Hide context' : 'Show attached context',
            style: AppType.sans(
              size: 12,
              color: CardVisuals.inkBlack,
              weight: FontWeight.w600,
            ),
          ),
        ),
        if (expanded)
          SizedBox(
            height: 220,
            child: SelectionArea(
              child: ListView.builder(
                primary: false,
                itemCount: ((text.length - split) / 4096).ceil(),
                itemBuilder: (_, i) {
                  final start = split + i * 4096;
                  return Text(
                    text.substring(
                      start,
                      (start + 4096).clamp(start, text.length),
                    ),
                    style: style,
                  );
                },
              ),
            ),
          ),
      ],
    );
  }
}
