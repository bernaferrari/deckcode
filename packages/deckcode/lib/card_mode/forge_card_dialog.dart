import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import '../theme/app_type.dart';
import 'card_deck.dart';
import 'card_visuals.dart';
import 'playing_card.dart';

/// The forge preview: a full turn of the card whenever its suit changes,
/// the old face going away as the new one comes round.
class _FlipPreview extends StatefulWidget {
  final PromptCard card;
  const _FlipPreview({required this.card});

  @override
  State<_FlipPreview> createState() => _FlipPreviewState();
}

class _FlipPreviewState extends State<_FlipPreview>
    with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 520),
  );
  late PromptCard _from = widget.card;

  @override
  void didUpdateWidget(_FlipPreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.card.suit != widget.card.suit &&
        !MediaQuery.disableAnimationsOf(context)) {
      // Turn from whatever is showing right now.
      _from = _c.value < 0.5 && _c.isAnimating ? _from : oldWidget.card;
      _c.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) {
        final t = Curves.easeInOutCubic.transform(_c.value);
        final firstHalf = _c.isAnimating && t < 0.5;
        final angle = firstHalf ? t * math.pi : (t - 1) * math.pi;
        final lift = math.sin(t * math.pi);
        return Transform(
          alignment: Alignment.center,
          transform: Matrix4.identity()
            ..setEntry(3, 2, 0.0014)
            ..rotateY(_c.isAnimating ? angle : 0)
            ..scaleByDouble(1 + 0.04 * lift, 1 + 0.04 * lift, 1, 1),
          child: PlayingCard(card: firstHalf ? _from : widget.card),
        );
      },
    );
  }
}

/// Forge a reusable card, with a live preview of the printed face.
class ForgeCardDialog extends StatefulWidget {
  final void Function(String title, String prompt, CardSuit suit, String emoji)
  onForge;
  final String initialPrompt;
  final String initialTitle;

  const ForgeCardDialog({
    super.key,
    required this.onForge,
    this.initialTitle = '',
    this.initialPrompt = '',
  });

  @override
  State<ForgeCardDialog> createState() => _ForgeCardDialogState();
}

class _ForgeCardDialogState extends State<ForgeCardDialog> {
  late final _titleController = TextEditingController(
    text: widget.initialTitle,
  );
  late final _promptController = TextEditingController(
    text: widget.initialPrompt,
  );
  String _emoji = '✨';
  CardSuit _suit = CardSuit.spades;

  @override
  void initState() {
    super.initState();
    _titleController.addListener(_refresh);
    _promptController.addListener(_refresh);
  }

  void _refresh() => setState(() {});

  @override
  void dispose() {
    _titleController.dispose();
    _promptController.dispose();
    super.dispose();
  }

  bool get _canForge =>
      _titleController.text.trim().isNotEmpty &&
      _promptController.text.trim().isNotEmpty;

  void _submit() {
    if (!_canForge) return;
    widget.onForge(
      _titleController.text.trim(),
      _promptController.text.trim(),
      _suit,
      _emoji,
    );
    Navigator.pop(context);
  }

  InputDecoration _field({String? hint}) {
    OutlineInputBorder edge(Color color, [double width = 1]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(CardVisuals.controlRadius),
          borderSide: BorderSide(color: color, width: width),
        );
    return InputDecoration(
      hintText: hint,
      filled: true,
      fillColor: CardVisuals.inkBlack.withValues(alpha: 0.035),
      isDense: true,
      hintStyle: AppType.sans(
        size: 13,
        color: CardVisuals.inkMutedOnStock.withValues(alpha: 0.75),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      border: edge(CardVisuals.stockEdge),
      enabledBorder: edge(CardVisuals.stockEdge),
      focusedBorder: edge(CardVisuals.inkMutedOnStock, 1.4),
    );
  }

  Widget _label(String text, {String? note}) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Row(
      children: [
        Text(
          text,
          style: AppType.sans(
            size: 12,
            weight: FontWeight.w600,
            color: CardVisuals.inkBlack,
          ),
        ),
        if (note != null) ...[
          const SizedBox(width: 8),
          Text(
            note,
            style: AppType.sans(size: 11.5, color: CardVisuals.inkMutedOnStock),
          ),
        ],
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final title = _titleController.text.trim();
    final firstLine = _promptController.text;
    final preview = PromptCard(
      id: 'forge_preview',
      suit: _suit,
      rank: CardRank.queen,
      title: title.isEmpty ? 'Untitled' : title,
      subtitle: forgedSubtitle(firstLine),
      prompt: _promptController.text,
      emoji: _emoji,
      source: CardSource.forged,
    );

    return Dialog(
      backgroundColor: CardVisuals.stock,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(CardVisuals.dialogRadius),
      ),
      child: SizedBox(
        width: 580,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(28, 26, 28, 20),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: _FlipPreview(card: preview),
              ),
              const SizedBox(width: 28),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Forge a card',
                      style: AppType.serif(
                        size: 22,
                        weight: FontWeight.w500,
                        color: CardVisuals.inkBlack,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'It goes straight into your hand, already selected.',
                      style: AppType.sans(
                        size: 12.5,
                        color: CardVisuals.inkMutedOnStock,
                      ),
                    ),
                    const SizedBox(height: 18),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final suit in const [
                          CardSuit.clubs,
                          CardSuit.spades,
                          CardSuit.diamonds,
                          CardSuit.hearts,
                        ])
                          _SuitChoice(
                            suit: suit,
                            selected: suit == _suit,
                            onTap: () => setState(() => _suit = suit),
                          ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    Wrap(
                      spacing: 4,
                      children: [
                        for (final mark in const [
                          '✨',
                          '🦊',
                          '🌵',
                          '🧩',
                          '🪄',
                          '🔍',
                          '🪲',
                          '🛠️',
                        ])
                          ChoiceChip(
                            label: Text(mark),
                            showCheckmark: false,
                            selected: _emoji == mark,
                            onSelected: (_) => setState(() => _emoji = mark),
                            visualDensity: VisualDensity.compact,
                            padding: EdgeInsets.zero,
                            labelPadding: const EdgeInsets.symmetric(
                              horizontal: 5,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    _label('Name', note: 'printed on the card'),
                    TextField(
                      controller: _titleController,
                      autofocus: true,
                      cursorColor: CardVisuals.inkBlack,
                      style: AppType.sans(
                        size: 14,
                        color: CardVisuals.inkBlack,
                      ),
                      decoration: _field(hint: 'Split this PR'),
                      onSubmitted: (_) => _submit(),
                    ),
                    const SizedBox(height: 14),
                    _label('Prompt', note: 'what the agent is told'),
                    TextField(
                      controller: _promptController,
                      minLines: 2,
                      maxLines: 4,
                      cursorColor: CardVisuals.inkBlack,
                      style: AppType.mono(
                        size: 12.5,
                        color: CardVisuals.inkBlack,
                        height: 1.45,
                      ),
                      decoration: _field(
                        hint: 'Split the current diff into reviewable commits.',
                      ),
                    ),
                    const SizedBox(height: 20),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        TextButton(
                          onPressed: () => Navigator.pop(context),
                          style: TextButton.styleFrom(
                            foregroundColor: CardVisuals.inkMutedOnStock,
                          ),
                          child: Text('Cancel', style: AppType.sans(size: 13)),
                        ),
                        const SizedBox(width: 6),
                        FilledButton(
                          onPressed: _canForge ? _submit : null,
                          style: FilledButton.styleFrom(
                            backgroundColor: CardVisuals.inkBlack,
                            foregroundColor: CardVisuals.stock,
                            disabledBackgroundColor: CardVisuals.stockEdge,
                            disabledForegroundColor:
                                CardVisuals.inkMutedOnStock,
                            minimumSize: const Size(0, 38),
                            padding: const EdgeInsets.symmetric(horizontal: 18),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(
                                CardVisuals.controlRadius,
                              ),
                            ),
                          ),
                          child: Text(
                            'Forge',
                            style: AppType.sans(
                              size: 13,
                              weight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SuitChoice extends StatelessWidget {
  final CardSuit suit;
  final bool selected;
  final VoidCallback onTap;

  const _SuitChoice({
    required this.suit,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final ink = CardVisuals.ink(suit);
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap,
        // The same shape language as the deck's filters: the picked suit
        // rounds into a pill, the others stay squarer, and it springs.
        child: TweenAnimationBuilder<double>(
          tween: Tween(end: selected ? 16 : 8),
          duration: const Duration(milliseconds: 420),
          curve: Curves.elasticOut,
          builder: (context, r, child) => AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            padding: EdgeInsets.symmetric(
              horizontal: selected ? 13 : 10,
              vertical: 7,
            ),
            decoration: BoxDecoration(
              color: selected ? Colors.white : Colors.transparent,
              borderRadius: BorderRadius.circular(r.clamp(0.0, 16.0)),
              border: Border.all(
                color: selected ? CardVisuals.inkBlack : CardVisuals.stockEdge,
              ),
            ),
            child: child,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SuitPip(suit: suit, size: 11, color: ink),
              const SizedBox(width: 6),
              Text(
                CardVisuals.suitRole(suit),
                style: AppType.sans(
                  size: 12,
                  weight: selected ? FontWeight.w600 : FontWeight.w400,
                  color: CardVisuals.inkBlack,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// What a forged card prints under its title: its prompt's first line, as
/// the forge's preview shows it.
String forgedSubtitle(String prompt) {
  final line = prompt.trim().split('\n').first;
  if (line.isEmpty) return 'Custom move';
  return line.length > 34 ? '${line.substring(0, 33)}…' : line;
}
