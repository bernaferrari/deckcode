import 'package:material_ui/material_ui.dart';
import 'package:deckcode/theme/deck_icons.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:deckcode/card_mode/card_deck.dart';
import 'package:deckcode/card_mode/suggestion_provider.dart';
import 'package:deckcode/card_mode/card_queue_provider.dart';

/// A tray of suggested cards that appears after the agent responds
class SuggestionTray extends ConsumerWidget {
  final void Function(PromptCard card) onCardSelected;
  final VoidCallback? onOpenQueue;

  const SuggestionTray({
    super.key,
    required this.onCardSelected,
    this.onOpenQueue,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final suggestionState = ref.watch(cardSuggestionsProvider);
    final queueState = ref.watch(cardQueueProvider);

    if (suggestionState.suggestions.isEmpty && !suggestionState.isAnalyzing) {
      return const SizedBox.shrink();
    }

    return AnimatedSlide(
      offset: suggestionState.isAnalyzing ? const Offset(0, 1) : Offset.zero,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOutCubic,
      child: AnimatedOpacity(
        opacity: suggestionState.isAnalyzing ? 0.0 : 1.0,
        duration: const Duration(milliseconds: 200),
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                // Suggested cards
                for (
                  int i = 0;
                  i < suggestionState.suggestions.length;
                  i++
                ) ...[
                  _SuggestionCard(
                    suggestion: suggestionState.suggestions[i],
                    delay: Duration(milliseconds: i * 50),
                    onTap: () {
                      HapticFeedback.lightImpact();
                      onCardSelected(suggestionState.suggestions[i].card);
                    },
                    onLongPress:
                        suggestionState.suggestions[i].card.type ==
                            CardType.repeat
                        ? () => _showRepeatOptions(
                            context,
                            ref,
                            suggestionState.lastUserPrompt ?? '',
                          )
                        : null,
                    onAddToQueue: () {
                      HapticFeedback.selectionClick();
                      ref
                          .read(cardQueueProvider.notifier)
                          .addCard(suggestionState.suggestions[i].card);
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text('Added to queue'),
                          duration: const Duration(seconds: 1),
                          behavior: SnackBarBehavior.floating,
                        ),
                      );
                    },
                  ),
                  if (i < suggestionState.suggestions.length - 1)
                    const SizedBox(width: 8),
                ],

                // Queue button
                if (onOpenQueue != null) ...[
                  const SizedBox(width: 12),
                  _QueueButton(
                    count: queueState.items.length,
                    onTap: onOpenQueue!,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showRepeatOptions(
    BuildContext context,
    WidgetRef ref,
    String lastPrompt,
  ) {
    HapticFeedback.mediumImpact();
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) => RepeatOptionsSheet(
        lastPrompt: lastPrompt,
        onSelect: (card) {
          Navigator.pop(context);
          onCardSelected(card);
        },
        onAddToQueue: (card, count) {
          Navigator.pop(context);
          ref
              .read(cardQueueProvider.notifier)
              .addCard(card, repeatCount: count);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Added to queue (×$count)'),
              duration: const Duration(seconds: 1),
              behavior: SnackBarBehavior.floating,
            ),
          );
        },
      ),
    );
  }
}

/// Individual suggestion card widget
class _SuggestionCard extends StatefulWidget {
  final CardSuggestion suggestion;
  final Duration delay;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final VoidCallback onAddToQueue;

  const _SuggestionCard({
    required this.suggestion,
    required this.delay,
    required this.onTap,
    this.onLongPress,
    required this.onAddToQueue,
  });

  @override
  State<_SuggestionCard> createState() => _SuggestionCardState();
}

class _SuggestionCardState extends State<_SuggestionCard>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scaleAnimation;
  late Animation<double> _opacityAnimation;
  bool _isHovered = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 400),
      vsync: this,
    );

    _scaleAnimation = Tween<double>(
      begin: 0.8,
      end: 1.0,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.elasticOut));

    _opacityAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOut));

    Future.delayed(widget.delay, () {
      if (mounted) {
        _controller.forward();
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final card = widget.suggestion.card;
    final isRepeat = card.type == CardType.repeat;

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return Transform.scale(
          scale: _scaleAnimation.value,
          child: Opacity(opacity: _opacityAnimation.value, child: child),
        );
      },
      child: MouseRegion(
        onEnter: (_) => setState(() => _isHovered = true),
        onExit: (_) => setState(() => _isHovered = false),
        child: GestureDetector(
          onTap: widget.onTap,
          onLongPress: widget.onLongPress,
          onSecondaryTap: widget.onAddToQueue,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: _isHovered
                  ? colorScheme.primaryContainer
                  : colorScheme.surfaceContainerHigh,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(
                color: isRepeat
                    ? colorScheme.primary.withValues(alpha: 0.5)
                    : colorScheme.outline.withValues(alpha: 0.3),
                width: isRepeat ? 2 : 1,
              ),
              boxShadow: _isHovered
                  ? [
                      BoxShadow(
                        color: colorScheme.primary.withValues(alpha: 0.2),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ]
                  : null,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(card.emoji, style: const TextStyle(fontSize: 18)),
                const SizedBox(width: 6),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      card.title,
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                        color: colorScheme.onSurface,
                      ),
                    ),
                    if (widget.suggestion.reason.isNotEmpty)
                      Text(
                        widget.suggestion.reason,
                        style: TextStyle(
                          fontSize: 10,
                          color: colorScheme.onSurfaceVariant,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                  ],
                ),
                if (isRepeat) ...[
                  const SizedBox(width: 4),
                  DeckIcon(
                    DeckGlyph.chevronDown,
                    size: 16,
                    color: colorScheme.primary,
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

/// Queue button showing count
class _QueueButton extends StatelessWidget {
  final int count;
  final VoidCallback onTap;

  const _QueueButton({required this.count, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Material(
      color: count > 0
          ? colorScheme.primaryContainer
          : colorScheme.surfaceContainerHigh,
      borderRadius: BorderRadius.circular(6),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(6),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('📚', style: TextStyle(fontSize: 18)),
              const SizedBox(width: 6),
              Text(
                'Queue',
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                  color: colorScheme.onSurface,
                ),
              ),
              if (count > 0) ...[
                const SizedBox(width: 4),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: colorScheme.primary,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '$count',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: colorScheme.onPrimary,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Bottom sheet for repeat options
class RepeatOptionsSheet extends StatefulWidget {
  final String lastPrompt;
  final void Function(PromptCard card) onSelect;
  final void Function(PromptCard card, int count) onAddToQueue;

  const RepeatOptionsSheet({
    super.key,
    required this.lastPrompt,
    required this.onSelect,
    required this.onAddToQueue,
  });

  @override
  State<RepeatOptionsSheet> createState() => _RepeatOptionsSheetState();
}

class _RepeatOptionsSheetState extends State<RepeatOptionsSheet> {
  int _repeatCount = 1;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Container(
      decoration: BoxDecoration(
        color: colorScheme.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(8)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Handle
          Container(
            width: 40,
            height: 4,
            margin: const EdgeInsets.only(top: 12, bottom: 16),
            decoration: BoxDecoration(
              color: colorScheme.outline.withValues(alpha: 0.3),
              borderRadius: BorderRadius.circular(2),
            ),
          ),

          // Title
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              children: [
                const Text('🔄', style: TextStyle(fontSize: 24)),
                const SizedBox(width: 12),
                Text(
                  'Repeat Options',
                  style: Theme.of(
                    context,
                  ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // Variation options
          _VariationTile(
            emoji: '🔄',
            title: 'Same prompt',
            subtitle: 'Run exactly the same',
            onTap: () => widget.onSelect(
              PromptCard.repeat(
                lastPrompt: widget.lastPrompt,
                variation: RepeatVariation.same,
              ),
            ),
          ),

          _VariationTile(
            emoji: '🔍',
            title: 'Go deeper',
            subtitle: 'Adds: "Go deeper on this, explain more"',
            onTap: () => widget.onSelect(
              PromptCard.repeat(
                lastPrompt: widget.lastPrompt,
                variation: RepeatVariation.deeper,
              ),
            ),
          ),

          _VariationTile(
            emoji: '🔀',
            title: 'Different approach',
            subtitle: 'Adds: "Try a different approach"',
            onTap: () => widget.onSelect(
              PromptCard.repeat(
                lastPrompt: widget.lastPrompt,
                variation: RepeatVariation.different,
              ),
            ),
          ),

          _VariationTile(
            emoji: '🤔',
            title: 'Critique',
            subtitle: 'Asks agent to critique its response',
            onTap: () => widget.onSelect(
              PromptCard.repeat(
                lastPrompt: widget.lastPrompt,
                variation: RepeatVariation.critique,
              ),
            ),
          ),

          const Divider(height: 32),

          // Repeat count selector
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              children: [
                const Text('🔢', style: TextStyle(fontSize: 20)),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Repeat multiple times',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: colorScheme.onSurface,
                        ),
                      ),
                      Text(
                        'Add to queue and run $_repeatCount times',
                        style: TextStyle(
                          fontSize: 12,
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                _CountSelector(
                  count: _repeatCount,
                  onChanged: (c) => setState(() => _repeatCount = c),
                ),
                const SizedBox(width: 12),
                FilledButton.icon(
                  onPressed: () => widget.onAddToQueue(
                    PromptCard.repeat(
                      lastPrompt: widget.lastPrompt,
                      variation: RepeatVariation.same,
                      repeatCount: _repeatCount,
                    ),
                    _repeatCount,
                  ),
                  icon: const DeckIcon(DeckGlyph.plus, size: 18),
                  label: const Text('Queue'),
                ),
              ],
            ),
          ),

          const SizedBox(height: 24),
        ],
      ),
    );
  }
}

class _VariationTile extends StatelessWidget {
  final String emoji;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _VariationTile({
    required this.emoji,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Text(emoji, style: const TextStyle(fontSize: 24)),
      title: Text(title),
      subtitle: Text(
        subtitle,
        style: TextStyle(
          fontSize: 12,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
      ),
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(horizontal: 20),
    );
  }
}

class _CountSelector extends StatelessWidget {
  final int count;
  final ValueChanged<int> onChanged;

  const _CountSelector({required this.count, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Container(
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _CountButton(
            icon: DeckGlyph.minus,
            onTap: count > 1 ? () => onChanged(count - 1) : null,
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Text(
              '$count',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 16,
                color: colorScheme.onSurface,
              ),
            ),
          ),
          _CountButton(
            icon: DeckGlyph.plus,
            onTap: count < 10 ? () => onChanged(count + 1) : null,
          ),
        ],
      ),
    );
  }
}

class _CountButton extends StatelessWidget {
  final DeckGlyph icon;
  final VoidCallback? onTap;

  const _CountButton({required this.icon, this.onTap});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: DeckIcon(
            icon,
            size: 18,
            color: onTap != null
                ? colorScheme.primary
                : colorScheme.outline.withValues(alpha: 0.5),
          ),
        ),
      ),
    );
  }
}
