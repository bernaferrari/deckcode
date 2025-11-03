import 'package:dev_cleaner/app/cubit/favorites_cubit.dart';
import 'package:dev_cleaner/data/home_model.dart';
import 'package:dev_cleaner/theme/design_system.dart';
import 'package:dev_cleaner/widgets/workflow_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

typedef OnWorkflowTapped = void Function(String workflowId);
typedef OnWorkflowRun = void Function(String workflowId);

/// Widget to display recent workflows section
class RecentWorkflowsSection extends StatelessWidget {
  final HomeModel? homeModel;
  final List<String> recentWorkflowIds;
  final VoidCallback onClearRecent;
  final OnWorkflowTapped onWorkflowTapped;
  final OnWorkflowRun onWorkflowRun;

  const RecentWorkflowsSection({
    required this.homeModel,
    required this.recentWorkflowIds,
    required this.onClearRecent,
    required this.onWorkflowTapped,
    required this.onWorkflowRun,
    Key? key,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    if (homeModel == null || recentWorkflowIds.isEmpty) {
      return const SizedBox.shrink();
    }

    // Get workflow objects from IDs
    final recentWorkflows = _getRecentWorkflows();

    if (recentWorkflows.isEmpty) {
      return const SizedBox.shrink();
    }

    return AnimatedOpacity(
      opacity: 1.0,
      duration: const Duration(milliseconds: 300),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
        // Header
        Padding(
          padding: EdgeInsets.symmetric(horizontal: DesignSystem.lg),
          child: Row(
            children: [
              Icon(
                PhosphorIcons.clock(PhosphorIconsStyle.regular),
                size: DesignSystem.iconSmall,
                color: Theme.of(context).colorScheme.primary,
              ),
              SizedBox(width: DesignSystem.md),
              Text(
                'Recently Used',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const Spacer(),
              TextButton.icon(
                onPressed: onClearRecent,
                icon: Icon(
                  PhosphorIcons.x(PhosphorIconsStyle.regular),
                  size: DesignSystem.iconSmall,
                ),
                label: const Text('Clear'),
                style: TextButton.styleFrom(
                  foregroundColor: Theme.of(context).colorScheme.outline,
                ),
              ),
            ],
          ),
        ),
        SizedBox(height: DesignSystem.md),
        // Recent workflows list
        Padding(
          padding: EdgeInsets.symmetric(horizontal: DesignSystem.lg),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: recentWorkflows.asMap().entries.map((entry) {
                final index = entry.key;
                final workflow = entry.value;
                final workflowId = recentWorkflowIds[index];

                return Padding(
                  padding: EdgeInsets.only(right: DesignSystem.md),
                  child: _buildRecentWorkflowChip(
                    context,
                    workflow,
                    workflowId,
                  ),
                );
              }).toList(),
            ),
          ),
        ),
        SizedBox(height: DesignSystem.lg),
        ],
      ),
    );
  }

  Widget _buildRecentWorkflowChip(
    BuildContext context,
    ({String name, Color color}) workflow,
    String workflowId,
  ) {
    return BlocBuilder<FavoritesCubit, FavoritesState>(
      builder: (context, favoritesState) {
        final isFavorite = favoritesState.isFavorite(workflowId);

        return Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () => onWorkflowTapped(workflowId),
            borderRadius: BorderRadius.circular(12),
            child: Container(
              padding: EdgeInsets.symmetric(
                horizontal: DesignSystem.md,
                vertical: DesignSystem.sm,
              ),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: isFavorite
                      ? Colors.amber
                      : Theme.of(context).colorScheme.outlineVariant,
                  width: isFavorite ? 2 : 1,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  InkWell(
                    onTap: () => onWorkflowRun(workflowId),
                    child: Icon(
                      PhosphorIcons.play(PhosphorIconsStyle.fill),
                      size: 14,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                  ),
                  SizedBox(width: DesignSystem.sm),
                  Text(
                    workflow.name,
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
                  if (isFavorite)
                    Padding(
                      padding: EdgeInsets.only(left: DesignSystem.xs),
                      child: Icon(
                        PhosphorIcons.star(PhosphorIconsStyle.fill),
                        size: 12,
                        color: Colors.amber,
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  List<({String name, Color color})> _getRecentWorkflows() {
    if (homeModel == null) return [];

    return recentWorkflowIds
        .take(5)
        .map((id) => _findWorkflowById(id))
        .whereType<({String name, Color color})>()
        .toList();
  }

  ({String name, Color color})? _findWorkflowById(String workflowId) {
    if (homeModel == null) return null;

    for (final group in homeModel!.groups) {
      for (final item in group.items) {
        // Simple ID matching (in real app, would use proper IDs)
        if (item.name == workflowId || item.name.replaceAll(' ', '_') == workflowId) {
          return (name: item.name, color: item.color as Color);
        }
      }
    }

    return null;
  }
}

/// Widget to display favorite workflows section
class FavoriteWorkflowsSection extends StatelessWidget {
  final HomeModel? homeModel;
  final Set<String> favoriteIds;
  final OnWorkflowTapped onWorkflowTapped;
  final OnWorkflowRun onWorkflowRun;

  const FavoriteWorkflowsSection({
    required this.homeModel,
    required this.favoriteIds,
    required this.onWorkflowTapped,
    required this.onWorkflowRun,
    Key? key,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    if (homeModel == null || favoriteIds.isEmpty) {
      return const SizedBox.shrink();
    }

    return AnimatedOpacity(
      opacity: 1.0,
      duration: const Duration(milliseconds: 300),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Padding(
            padding: EdgeInsets.symmetric(horizontal: DesignSystem.lg),
            child: Row(
              children: [
                Icon(
                  PhosphorIcons.star(PhosphorIconsStyle.fill),
                  size: DesignSystem.iconSmall,
                  color: Colors.amber,
                ),
                SizedBox(width: DesignSystem.md),
                Text(
                  'Favorites',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                SizedBox(width: DesignSystem.sm),
                Text(
                  '(${favoriteIds.length})',
                  style: Theme.of(context).textTheme.labelSmall,
                ),
              ],
            ),
          ),
          SizedBox(height: DesignSystem.md),
          // Favorite workflows
          Padding(
            padding: EdgeInsets.symmetric(horizontal: DesignSystem.lg),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: favoriteIds
                    .take(8)
                    .map((workflowId) => _buildFavoriteChip(
                          context,
                          workflowId,
                        ))
                    .toList(),
              ),
            ),
          ),
          SizedBox(height: DesignSystem.lg),
        ],
      ),
    );
  }

  Widget _buildFavoriteChip(BuildContext context, String workflowId) {
    final workflow = _findWorkflowById(workflowId);

    if (workflow == null) {
      return const SizedBox.shrink();
    }

    return Padding(
      padding: EdgeInsets.only(right: DesignSystem.md),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => onWorkflowTapped(workflowId),
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: EdgeInsets.symmetric(
              horizontal: DesignSystem.md,
              vertical: DesignSystem.sm,
            ),
            decoration: BoxDecoration(
              color: Colors.amber.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: Colors.amber,
                width: 2,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                InkWell(
                  onTap: () => onWorkflowRun(workflowId),
                  child: Icon(
                    PhosphorIcons.play(PhosphorIconsStyle.fill),
                    size: 14,
                    color: Colors.amber,
                  ),
                ),
                SizedBox(width: DesignSystem.sm),
                Text(
                  workflow.name,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: Colors.amber[800],
                        fontWeight: FontWeight.w600,
                      ),
                ),
                SizedBox(width: DesignSystem.xs),
                Icon(
                  PhosphorIcons.star(PhosphorIconsStyle.fill),
                  size: 12,
                  color: Colors.amber,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  ({String name, Color color})? _findWorkflowById(String workflowId) {
    if (homeModel == null) return null;

    for (final group in homeModel!.groups) {
      for (final item in group.items) {
        if (item.name == workflowId || item.name.replaceAll(' ', '_') == workflowId) {
          return (name: item.name, color: item.color as Color);
        }
      }
    }

    return null;
  }
}
