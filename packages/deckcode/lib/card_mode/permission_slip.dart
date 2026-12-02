import 'package:deckcode/theme/deck_button.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:deckcode/terminal/models/chat_message.dart';
import 'package:deckcode/theme/app_type.dart';

import 'card_visuals.dart';

/// A paper slip the agent slides across the table when it wants to do
/// something that needs a yes. Once answered it folds down to one line.
class PermissionSlip extends StatelessWidget {
  final PermissionMessage message;
  final void Function(String? optionId) onAnswer;

  const PermissionSlip({
    super.key,
    required this.message,
    required this.onAnswer,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: AnimatedSize(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        alignment: Alignment.topLeft,
        child: message.isPending ? _open() : _answered(),
      ),
    );
  }

  Widget _answered() {
    final selected = message.selected;
    final allowed = selected?.allows ?? false;
    final verb = switch (selected?.kind) {
      'allow_always' => 'Always allowed',
      'allow_once' => 'Allowed',
      'reject_always' => 'Never allowed',
      'reject_once' => 'Declined',
      _ => selected == null ? 'Dismissed' : selected.name,
    };
    return Row(
      children: [
        Container(
          width: 6,
          height: 6,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: allowed ? CardVisuals.chalkMuted : CardVisuals.chalkFaint,
          ),
        ),
        const SizedBox(width: 10),
        Flexible(
          child: Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: '$verb  ',
                  style: AppType.sans(size: 12, color: CardVisuals.chalkMuted),
                ),
                TextSpan(
                  text: message.title,
                  style: AppType.mono(
                    size: 11.5,
                    color: CardVisuals.chalkFaint,
                  ),
                ),
              ],
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }

  Widget _open() {
    final primary = message.options.where((o) => o.kind == 'allow_once');
    final detail = message.detail?.trim();

    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutBack,
      builder: (context, t, child) => Opacity(
        opacity: t.clamp(0.0, 1.0),
        child: Transform.translate(
          offset: Offset(0, (1 - t) * 14),
          child: Transform.rotate(angle: (1 - t) * -0.012, child: child),
        ),
      ),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Container(
          constraints: const BoxConstraints(maxWidth: 580),
          decoration: BoxDecoration(
            color: CardVisuals.stock,
            borderRadius: BorderRadius.circular(CardVisuals.controlRadius),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.32),
                blurRadius: 14,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          padding: const EdgeInsets.fromLTRB(18, 14, 14, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Agent permission request',
                style: AppType.serif(
                  size: 12.5,
                  italic: true,
                  color: CardVisuals.inkMutedOnStock,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                message.title,
                style: AppType.mono(
                  size: 13,
                  weight: FontWeight.w600,
                  color: CardVisuals.inkBlack,
                ),
              ),
              if (detail != null && detail.isNotEmpty) ...[
                const SizedBox(height: 10),
                Container(
                  width: double.infinity,
                  constraints: const BoxConstraints(maxHeight: 180),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    border: Border.all(color: CardVisuals.stockEdge),
                    borderRadius: BorderRadius.circular(2),
                  ),
                  child: SingleChildScrollView(
                    child: DiffText(text: detail, onPaper: true),
                  ),
                ),
              ],
              const SizedBox(height: 12),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  for (final option in message.options)
                    _SlipButton(
                      option: option,
                      isPrimary: primary.isNotEmpty && option == primary.first,
                      onTap: () {
                        HapticFeedback.selectionClick();
                        onAnswer(option.id);
                      },
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SlipButton extends StatefulWidget {
  final PermissionOption option;
  final bool isPrimary;
  final VoidCallback onTap;

  const _SlipButton({
    required this.option,
    required this.isPrimary,
    required this.onTap,
  });

  @override
  State<_SlipButton> createState() => _SlipButtonState();
}

class _SlipButtonState extends State<_SlipButton> {
  bool _hovered = false;
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final option = widget.option;
    final ink = option.allows ? CardVisuals.inkBlack : CardVisuals.inkRed;
    final filled = widget.isPrimary;
    final fg = filled ? CardVisuals.stock : ink;
    final bg = filled
        ? (_hovered ? const Color(0xFF34302A) : CardVisuals.inkBlack)
        : (_hovered ? ink.withValues(alpha: 0.07) : Colors.transparent);

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() {
        _hovered = false;
        _pressed = false;
      }),
      child: DeckButton(
        label: option.name,
        onTapDown: (_) => setState(() => _pressed = true),
        onTapCancel: () => setState(() => _pressed = false),
        onTapUp: (_) => setState(() => _pressed = false),
        onTap: widget.onTap,
        child: AnimatedScale(
          scale: _pressed ? 0.96 : 1,
          duration: const Duration(milliseconds: 90),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(CardVisuals.controlRadius),
              border: Border.all(
                color: filled
                    ? CardVisuals.inkBlack
                    : ink.withValues(alpha: 0.28),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  option.name,
                  style: AppType.sans(
                    size: 12.5,
                    weight: filled ? FontWeight.w600 : FontWeight.w500,
                    color: fg,
                  ),
                ),
                if (option.shortcut case final key?) ...[
                  const SizedBox(width: 8),
                  Text(
                    key,
                    style: AppType.mono(
                      size: 10.5,
                      color: fg.withValues(alpha: 0.55),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Monospace text that colours `+`/`-` lines when it looks like a diff.
class DiffText extends StatelessWidget {
  final String text;
  final bool onPaper;
  final double size;

  const DiffText({
    super.key,
    required this.text,
    this.onPaper = false,
    this.size = 11.5,
  });

  static bool looksLikeDiff(String text) =>
      text.startsWith('--- ') || text.startsWith('+++ ');

  @override
  Widget build(BuildContext context) {
    final base = onPaper ? CardVisuals.inkBlack : CardVisuals.chalk;
    final muted = onPaper
        ? CardVisuals.inkMutedOnStock
        : CardVisuals.chalkFaint;
    final added = onPaper ? const Color(0xFF2F6B3A) : const Color(0xFF9BD49F);
    final removed = onPaper ? CardVisuals.inkRed : const Color(0xFFE8857D);
    final style = AppType.mono(size: size, color: base).copyWith(height: 1.45);

    if (!looksLikeDiff(text)) return Text(text, style: style);

    return Text.rich(
      TextSpan(
        children: [
          for (final (i, line) in text.split('\n').indexed)
            TextSpan(
              text: i == 0 ? line : '\n$line',
              style: style.copyWith(
                color: i == 0 || line.startsWith('… ')
                    ? muted
                    : line.startsWith('+ ')
                    ? added
                    : line.startsWith('- ')
                    ? removed
                    : muted,
                fontWeight: i == 0 ? FontWeight.w600 : null,
              ),
            ),
        ],
      ),
    );
  }
}
