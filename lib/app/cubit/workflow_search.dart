import 'package:dev_cleaner/data/home_group.dart';
import 'package:dev_cleaner/data/home_model.dart';

/// Mixin for searching and filtering workflows
mixin WorkflowSearch {
  /// Search workflows by name or description
  List<HomeGroup> searchWorkflows(HomeModel? model, String query) {
    if (model == null || query.isEmpty) {
      return model?.groups ?? [];
    }

    final lowerQuery = (query ?? '').toLowerCase();

    return model.groups.map((group) {
      // Filter items that match the search query
      final matchingItems = group.items.where((item) {
        return item.name.toLowerCase().contains(lowerQuery) ||
            (item.description?.toLowerCase() ?? '').contains(lowerQuery) ||
            item.actions.any((action) =>
                action.value.toLowerCase().contains(lowerQuery));
      }).toList();

      // Only include groups that have matching items
      if (matchingItems.isEmpty) {
        return null;
      }

      // Return modified group with only matching items
      return HomeGroup(
        name: group.name,
        description: group.description,
        items: matchingItems,
      );
    }).whereType<HomeGroup>().toList();
  }

  /// Filter workflows by color
  List<HomeGroup> filterByColor(HomeModel? model, String colorName) {
    if (model == null) {
      return [];
    }

    return model.groups.map((group) {
      final matchingItems = group.items.where((item) {
        return item.color.name.toLowerCase() == colorName.toLowerCase();
      }).toList();

      if (matchingItems.isEmpty) {
        return null;
      }

      return HomeGroup(
        name: group.name,
        description: group.description,
        items: matchingItems,
      );
    }).whereType<HomeGroup>().toList();
  }

  /// Get unique groups (for grouping by category)
  Map<String, List<HomeGroup>> groupWorkflows(HomeModel? model) {
    if (model == null) {
      return {};
    }

    final grouped = <String, List<HomeGroup>>{};

    for (final group in model.groups) {
      grouped.putIfAbsent(group.name, () => []).add(group);
    }

    return grouped;
  }

  /// Get recently modified workflows
  List<HomeGroup> getRecentWorkflows(HomeModel? model, {int limit = 5}) {
    if (model == null) {
      return [];
    }

    // Return groups in reverse order (most recent first)
    return model.groups.take(limit).toList().reversed.toList();
  }

  /// Get favorite workflows (those with specific naming convention or flag)
  List<HomeGroup> getFavoriteWorkflows(HomeModel? model) {
    if (model == null) {
      return [];
    }

    // Filter groups that contain items with "⭐" prefix in name
    return model.groups.where((group) {
      return group.items.any((item) => item.name.startsWith('⭐'));
    }).toList();
  }

  /// Count total workflows
  int countWorkflows(HomeModel? model) {
    if (model == null) {
      return 0;
    }

    return model.groups.fold<int>(
      0,
      (sum, group) => sum + group.items.length,
    );
  }

  /// Get workflow statistics
  WorkflowStats getWorkflowStats(HomeModel? model) {
    if (model == null) {
      return WorkflowStats.empty();
    }

    final totalGroups = model.groups.length;
    final totalWorkflows = countWorkflows(model);
    final groupsWithFavorites = model.groups
        .where((group) => group.items.any((item) => item.name.startsWith('⭐')))
        .length;

    return WorkflowStats(
      totalGroups: totalGroups,
      totalWorkflows: totalWorkflows,
      groupsWithFavorites: groupsWithFavorites,
    );
  }
}

/// Statistics about workflows
class WorkflowStats {
  final int totalGroups;
  final int totalWorkflows;
  final int groupsWithFavorites;

  WorkflowStats({
    required this.totalGroups,
    required this.totalWorkflows,
    required this.groupsWithFavorites,
  });

  factory WorkflowStats.empty() {
    return WorkflowStats(
      totalGroups: 0,
      totalWorkflows: 0,
      groupsWithFavorites: 0,
    );
  }

  bool get hasWorkflows => totalWorkflows > 0;

  double get favoritesPercentage {
    if (totalWorkflows == 0) return 0;
    return (groupsWithFavorites / totalGroups) * 100;
  }
}
