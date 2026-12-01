import 'package:material_ui/material_ui.dart';
import 'package:deckcode/theme/deck_icons.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:deckcode/card_mode/card_deck.dart';
import 'package:deckcode/card_mode/card_queue_provider.dart';

/// A dialog/panel showing the card execution queue
class QueueBuilder extends ConsumerWidget {
  final Future<void> Function(PromptCard card) onExecuteCard;
  final VoidCallback? onClose;

  const QueueBuilder({super.key, required this.onExecuteCard, this.onClose});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final queueState = ref.watch(cardQueueProvider);
    final colorScheme = Theme.of(context).colorScheme;

    return Container(
      constraints: const BoxConstraints(maxWidth: 400),
      decoration: BoxDecoration(
        color: colorScheme.surface,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: colorScheme.outline.withValues(alpha: 0.2)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.15),
            blurRadius: 20,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: colorScheme.surfaceContainerHigh,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(6),
              ),
            ),
            child: Row(
              children: [
                const Text('📚', style: TextStyle(fontSize: 24)),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Action Queue',
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.bold),
                      ),
                      if (queueState.items.isNotEmpty)
                        Text(
                          '${queueState.pendingCount} pending',
                          style: TextStyle(
                            fontSize: 12,
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                    ],
                  ),
                ),
                if (queueState.items.isNotEmpty) ...[
                  // Run All button
                  FilledButton.icon(
                    onPressed: queueState.isExecuting
                        ? null
                        : () => _executeQueue(context, ref),
                    icon: queueState.isExecuting
                        ? SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: colorScheme.onPrimary,
                            ),
                          )
                        : const DeckIcon(DeckGlyph.play, size: 18),
                    label: Text(
                      queueState.isExecuting ? 'Running...' : 'Run All',
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    onPressed: () {
                      ref.read(cardQueueProvider.notifier).clear();
                    },
                    icon: const DeckIcon(DeckGlyph.trash, size: 18),
                    tooltip: 'Clear queue',
                  ),
                ],
                if (onClose != null)
                  IconButton(
                    onPressed: onClose,
                    icon: const DeckIcon(DeckGlyph.close, size: 18),
                  ),
              ],
            ),
          ),

          // Queue items
          if (queueState.items.isEmpty)
            Padding(
              padding: const EdgeInsets.all(32),
              child: Column(
                children: [
                  DeckIcon(
                    DeckGlyph.inbox,
                    size: 48,
                    color: colorScheme.outline.withValues(alpha: 0.5),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Queue is empty',
                    style: TextStyle(
                      color: colorScheme.onSurfaceVariant,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Right-click cards to add them',
                    style: TextStyle(color: colorScheme.outline, fontSize: 12),
                  ),
                ],
              ),
            )
          else
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 300),
              child: ReorderableListView.builder(
                shrinkWrap: true,
                buildDefaultDragHandles: false,
                itemCount: queueState.items.length,
                onReorderItem: (oldIndex, newIndex) {
                  ref
                      .read(cardQueueProvider.notifier)
                      .reorder(oldIndex, newIndex);
                },
                itemBuilder: (context, index) {
                  final item = queueState.items[index];
                  return _QueueItem(
                    key: ValueKey(item.id),
                    item: item,
                    index: index,
                    onRemove: () {
                      ref.read(cardQueueProvider.notifier).removeCard(item.id);
                    },
                    onUpdateCount: (count) {
                      ref
                          .read(cardQueueProvider.notifier)
                          .updateRepeatCount(item.id, count);
                    },
                  );
                },
              ),
            ),

          // Footer with options
          if (queueState.items.isNotEmpty)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                border: Border(
                  top: BorderSide(
                    color: colorScheme.outline.withValues(alpha: 0.2),
                  ),
                ),
              ),
              child: Row(
                children: [
                  DeckIcon(
                    DeckGlyph.pause,
                    size: 18,
                    color: colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Pause after each',
                      style: TextStyle(
                        fontSize: 13,
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  Switch(
                    value: queueState.pauseAfterEach,
                    onChanged: (_) {
                      ref
                          .read(cardQueueProvider.notifier)
                          .togglePauseAfterEach();
                    },
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _executeQueue(BuildContext context, WidgetRef ref) async {
    final notifier = ref.read(cardQueueProvider.notifier);
    notifier.startExecution();

    try {
      while (true) {
        final next = notifier.getNextPending();
        if (next == null) break;

        notifier.markRunning(next.id);

        try {
          // Execute the card's prompt for each repeat count
          for (int i = 0; i < next.repeatCount; i++) {
            await onExecuteCard(next.card);

            // Small delay between repeats
            if (i < next.repeatCount - 1) {
              await Future.delayed(const Duration(milliseconds: 500));
            }
          }
          notifier.markCompleted(next.id);

          // Check if we should pause
          final state = ref.read(cardQueueProvider);
          if (state.pauseAfterEach && !notifier.isComplete) {
            notifier.stopExecution();
            if (context.mounted) {
              HapticFeedback.mediumImpact();
              final shouldContinue = await showDialog<bool>(
                context: context,
                builder: (context) => AlertDialog(
                  title: const Text('Continue?'),
                  content: Text(
                    '${state.pendingCount} items remaining in queue',
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(context, false),
                      child: const Text('Stop'),
                    ),
                    FilledButton(
                      onPressed: () => Navigator.pop(context, true),
                      child: const Text('Continue'),
                    ),
                  ],
                ),
              );
              if (shouldContinue != true) break;
              notifier.startExecution();
            }
          }
        } catch (e) {
          notifier.markFailed(next.id);
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('Failed: ${next.card.title}'),
                backgroundColor: Theme.of(context).colorScheme.error,
              ),
            );
          }
          break;
        }
      }
    } finally {
      notifier.stopExecution();
    }
  }
}

/// Individual queue item
class _QueueItem extends StatelessWidget {
  final QueuedCard item;
  final int index;
  final VoidCallback onRemove;
  final ValueChanged<int> onUpdateCount;

  const _QueueItem({
    super.key,
    required this.item,
    required this.index,
    required this.onRemove,
    required this.onUpdateCount,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isRunning = item.status == QueueItemStatus.running;
    final isCompleted = item.status == QueueItemStatus.completed;
    final isFailed = item.status == QueueItemStatus.failed;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: isRunning
            ? colorScheme.primaryContainer.withValues(alpha: 0.3)
            : isCompleted
            ? colorScheme.surfaceContainerLow
            : isFailed
            ? colorScheme.errorContainer.withValues(alpha: 0.3)
            : colorScheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(10),
        border: isRunning
            ? Border.all(color: colorScheme.primary, width: 2)
            : null,
      ),
      child: Row(
        children: [
          // Drag handle
          ReorderableDragStartListener(
            index: index,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: DeckIcon(
                DeckGlyph.grip,
                size: 20,
                color: colorScheme.outline.withValues(alpha: 0.5),
              ),
            ),
          ),

          // Status indicator
          if (isRunning)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: colorScheme.primary,
                ),
              ),
            )
          else if (isCompleted)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: DeckIcon(
                DeckGlyph.check,
                size: 18,
                color: colorScheme.primary,
              ),
            )
          else if (isFailed)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: DeckIcon(
                DeckGlyph.alert,
                size: 18,
                color: colorScheme.error,
              ),
            )
          else
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Text(
                '${index + 1}.',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ),

          // Card info
          Text(item.card.emoji, style: const TextStyle(fontSize: 18)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              item.card.title,
              style: TextStyle(
                fontWeight: FontWeight.w500,
                color: isCompleted
                    ? colorScheme.outline
                    : colorScheme.onSurface,
                decoration: isCompleted ? TextDecoration.lineThrough : null,
              ),
            ),
          ),

          // Repeat count
          if (item.repeatCount > 1) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: colorScheme.secondaryContainer,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                '×${item.repeatCount}',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: colorScheme.onSecondaryContainer,
                ),
              ),
            ),
            const SizedBox(width: 4),
          ],

          // Adjust count buttons
          if (item.status == QueueItemStatus.pending) ...[
            IconButton(
              onPressed: item.repeatCount > 1
                  ? () => onUpdateCount(item.repeatCount - 1)
                  : null,
              icon: const DeckIcon(DeckGlyph.minus, size: 16),
              iconSize: 20,
              visualDensity: VisualDensity.compact,
            ),
            IconButton(
              onPressed: item.repeatCount < 10
                  ? () => onUpdateCount(item.repeatCount + 1)
                  : null,
              icon: const DeckIcon(DeckGlyph.plus, size: 16),
              iconSize: 20,
              visualDensity: VisualDensity.compact,
            ),
          ],

          // Remove button
          IconButton(
            onPressed: onRemove,
            icon: const DeckIcon(DeckGlyph.close, size: 18),
            visualDensity: VisualDensity.compact,
          ),
        ],
      ),
    );
  }
}

/// Show queue builder as a dialog
Future<void> showQueueBuilder(
  BuildContext context, {
  required Future<void> Function(PromptCard card) onExecuteCard,
}) {
  return showDialog(
    context: context,
    builder: (context) => Dialog(
      child: QueueBuilder(
        onExecuteCard: onExecuteCard,
        onClose: () => Navigator.pop(context),
      ),
    ),
  );
}
