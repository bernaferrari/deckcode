import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';

/// Cubit for managing favorite workflows
class FavoritesCubit extends Cubit<FavoritesState> {
  FavoritesCubit() : super(const FavoritesState(favoriteIds: {}));

  /// Add a workflow to favorites
  void addFavorite(String workflowId) {
    final updated = {...state.favoriteIds, workflowId};
    emit(FavoritesState(favoriteIds: updated));
  }

  /// Remove a workflow from favorites
  void removeFavorite(String workflowId) {
    final updated = {...state.favoriteIds};
    updated.remove(workflowId);
    emit(FavoritesState(favoriteIds: updated));
  }

  /// Toggle favorite status
  void toggleFavorite(String workflowId) {
    if (state.isFavorite(workflowId)) {
      removeFavorite(workflowId);
    } else {
      addFavorite(workflowId);
    }
  }

  /// Check if a workflow is favorited
  bool isFavorite(String workflowId) {
    return state.isFavorite(workflowId);
  }

  /// Clear all favorites
  void clearAll() {
    emit(const FavoritesState(favoriteIds: {}));
  }

  /// Get count of favorites
  int get favoriteCount => state.favoriteIds.length;
}

/// State for favorites
class FavoritesState extends Equatable {
  final Set<String> favoriteIds;

  const FavoritesState({required this.favoriteIds});

  /// Check if a workflow is favorited
  bool isFavorite(String workflowId) => favoriteIds.contains(workflowId);

  /// Get favorited count
  int get count => favoriteIds.length;

  /// Check if there are any favorites
  bool get isEmpty => favoriteIds.isEmpty;

  /// Check if all favorites are cleared
  bool get isNotEmpty => favoriteIds.isNotEmpty;

  @override
  List<Object?> get props => [favoriteIds];
}

/// Recent workflows tracker
class RecentWorkflowsCubit extends Cubit<RecentWorkflowsState> {
  static const maxRecent = 10;

  RecentWorkflowsCubit() : super(const RecentWorkflowsState(workflowIds: []));

  /// Add to recent (moves to front if exists)
  void addRecent(String workflowId) {
    final updated = [...state.workflowIds];

    // Remove if already exists
    updated.removeWhere((id) => id == workflowId);

    // Add to front
    updated.insert(0, workflowId);

    // Keep only recent N
    while (updated.length > maxRecent) {
      updated.removeLast();
    }

    emit(RecentWorkflowsState(workflowIds: updated));
  }

  /// Clear recent history
  void clearAll() {
    emit(const RecentWorkflowsState(workflowIds: []));
  }

  /// Get recent workflows
  List<String> getRecent({int limit = 5}) {
    return state.workflowIds.take(limit).toList();
  }
}

/// State for recent workflows
class RecentWorkflowsState extends Equatable {
  final List<String> workflowIds;

  const RecentWorkflowsState({required this.workflowIds});

  /// Get count of recent workflows
  int get count => workflowIds.length;

  /// Check if there are any recent workflows
  bool get isEmpty => workflowIds.isEmpty;

  bool get isNotEmpty => workflowIds.isNotEmpty;

  @override
  List<Object?> get props => [workflowIds];
}

/// Usage statistics
class WorkflowStatistics {
  final String workflowId;
  final int runCount;
  final DateTime? lastRun;
  final Duration? totalRunTime;

  WorkflowStatistics({
    required this.workflowId,
    this.runCount = 0,
    this.lastRun,
    this.totalRunTime,
  });

  /// Create a copy with modifications
  WorkflowStatistics copyWith({
    String? workflowId,
    int? runCount,
    DateTime? lastRun,
    Duration? totalRunTime,
  }) {
    return WorkflowStatistics(
      workflowId: workflowId ?? this.workflowId,
      runCount: runCount ?? this.runCount,
      lastRun: lastRun ?? this.lastRun,
      totalRunTime: totalRunTime ?? this.totalRunTime,
    );
  }
}

/// Usage tracking cubit
class WorkflowUsageCubit extends Cubit<Map<String, WorkflowStatistics>> {
  WorkflowUsageCubit() : super({});

  /// Record a workflow execution
  void recordExecution(String workflowId, Duration duration) {
    final current = state[workflowId] ??
        WorkflowStatistics(workflowId: workflowId);

    final updated = current.copyWith(
      runCount: current.runCount + 1,
      lastRun: DateTime.now(),
      totalRunTime: (current.totalRunTime ?? Duration.zero) + duration,
    );

    final newState = {...state};
    newState[workflowId] = updated;
    emit(newState);
  }

  /// Get statistics for a workflow
  WorkflowStatistics? getStats(String workflowId) => state[workflowId];

  /// Get most used workflows
  List<WorkflowStatistics> getMostUsed({int limit = 5}) {
    final stats = state.values.toList();
    stats.sort((a, b) => b.runCount.compareTo(a.runCount));
    return stats.take(limit).toList();
  }
}
