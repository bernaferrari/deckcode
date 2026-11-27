import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:deckcode/card_mode/card_deck.dart';

part 'card_queue_provider.g.dart';

/// A card in the execution queue
class QueuedCard {
  final String id;
  final PromptCard card;
  final int repeatCount;
  final bool waitForApproval;
  final QueueItemStatus status;

  const QueuedCard({
    required this.id,
    required this.card,
    this.repeatCount = 1,
    this.waitForApproval = false,
    this.status = QueueItemStatus.pending,
  });

  QueuedCard copyWith({
    PromptCard? card,
    int? repeatCount,
    bool? waitForApproval,
    QueueItemStatus? status,
  }) {
    return QueuedCard(
      id: id,
      card: card ?? this.card,
      repeatCount: repeatCount ?? this.repeatCount,
      waitForApproval: waitForApproval ?? this.waitForApproval,
      status: status ?? this.status,
    );
  }
}

enum QueueItemStatus { pending, running, completed, failed, paused }

/// State for the card queue
class CardQueueState {
  final List<QueuedCard> items;
  final bool isExecuting;
  final int currentIndex;
  final bool pauseAfterEach;

  const CardQueueState({
    this.items = const [],
    this.isExecuting = false,
    this.currentIndex = 0,
    this.pauseAfterEach = false,
  });

  bool get isEmpty => items.isEmpty;
  bool get isNotEmpty => items.isNotEmpty;
  int get pendingCount =>
      items.where((i) => i.status == QueueItemStatus.pending).length;

  CardQueueState copyWith({
    List<QueuedCard>? items,
    bool? isExecuting,
    int? currentIndex,
    bool? pauseAfterEach,
  }) {
    return CardQueueState(
      items: items ?? this.items,
      isExecuting: isExecuting ?? this.isExecuting,
      currentIndex: currentIndex ?? this.currentIndex,
      pauseAfterEach: pauseAfterEach ?? this.pauseAfterEach,
    );
  }
}

@riverpod
class CardQueue extends _$CardQueue {
  @override
  CardQueueState build() {
    return const CardQueueState();
  }

  /// Add a card to the queue
  void addCard(
    PromptCard card, {
    int repeatCount = 1,
    bool waitForApproval = false,
  }) {
    final id = '${card.id}_${DateTime.now().millisecondsSinceEpoch}';
    final queuedCard = QueuedCard(
      id: id,
      card: card,
      repeatCount: repeatCount,
      waitForApproval: waitForApproval,
    );
    state = state.copyWith(items: [...state.items, queuedCard]);
  }

  /// Remove a card from the queue
  void removeCard(String id) {
    state = state.copyWith(
      items: state.items.where((i) => i.id != id).toList(),
    );
  }

  /// Reorder cards in the queue
  /// [newIndex] is where the item ends up once removed from [oldIndex].
  void reorder(int oldIndex, int newIndex) {
    final items = List<QueuedCard>.from(state.items);
    final item = items.removeAt(oldIndex);
    items.insert(newIndex, item);
    state = state.copyWith(items: items);
  }

  /// Update repeat count for a card
  void updateRepeatCount(String id, int count) {
    state = state.copyWith(
      items: state.items.map((i) {
        if (i.id == id) {
          return i.copyWith(repeatCount: count);
        }
        return i;
      }).toList(),
    );
  }

  /// Toggle pause after each item
  void togglePauseAfterEach() {
    state = state.copyWith(pauseAfterEach: !state.pauseAfterEach);
  }

  /// Clear the queue
  void clear() {
    state = const CardQueueState();
  }

  /// Mark queue as executing
  void startExecution() {
    state = state.copyWith(isExecuting: true, currentIndex: 0);
  }

  /// Stop execution
  void stopExecution() {
    state = state.copyWith(isExecuting: false);
  }

  /// Mark an item as running
  void markRunning(String id) {
    state = state.copyWith(
      items: state.items.map((i) {
        if (i.id == id) {
          return i.copyWith(status: QueueItemStatus.running);
        }
        return i;
      }).toList(),
    );
  }

  /// Mark an item as completed
  void markCompleted(String id) {
    state = state.copyWith(
      items: state.items.map((i) {
        if (i.id == id) {
          return i.copyWith(status: QueueItemStatus.completed);
        }
        return i;
      }).toList(),
      currentIndex: state.currentIndex + 1,
    );
  }

  /// Mark an item as failed
  void markFailed(String id) {
    state = state.copyWith(
      items: state.items.map((i) {
        if (i.id == id) {
          return i.copyWith(status: QueueItemStatus.failed);
        }
        return i;
      }).toList(),
      isExecuting: false, // Stop on failure
    );
  }

  /// Get next pending item
  QueuedCard? getNextPending() {
    try {
      return state.items.firstWhere((i) => i.status == QueueItemStatus.pending);
    } catch (_) {
      return null;
    }
  }

  /// Check if queue is complete
  bool get isComplete {
    return state.items.every(
      (i) =>
          i.status == QueueItemStatus.completed ||
          i.status == QueueItemStatus.failed,
    );
  }
}
