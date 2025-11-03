import 'package:dev_cleaner/app/cubit/favorites_cubit.dart';
import 'package:dev_cleaner/data/item_model.dart';
import 'package:dev_cleaner/tailwind_colors.dart';
import 'package:dev_cleaner/theme/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

typedef OnWorkflowPressed = void Function();
typedef OnWorkflowDetailsPressed = void Function();

/// Reusable workflow card widget with favorites support
class WorkflowCard extends StatelessWidget {
  final ItemModel workflow;
  final Color backgroundColor;
  final Color accentColor;
  final VoidCallback onRun;
  final VoidCallback onEdit;
  final VoidCallback? onDelete;
  final String workflowId;

  const WorkflowCard({
    required this.workflow,
    required this.backgroundColor,
    required this.accentColor,
    required this.onRun,
    required this.onEdit,
    required this.workflowId,
    this.onDelete,
    Key? key,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<FavoritesCubit, FavoritesState>(
      builder: (context, favoritesState) {
        final isFavorite = favoritesState.isFavorite(workflowId);

        return Container(
          decoration: BoxDecoration(
            color: backgroundColor,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isFavorite
                  ? accentColor
                  : Theme.of(context).colorScheme.outlineVariant.withValues(
                        alpha: 0.3,
                      ),
              width: isFavorite ? 2 : 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header with title and favorite button
              Padding(
                padding: EdgeInsets.all(DesignSystem.lg),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            workflow.name,
                            style: Theme.of(context).textTheme.titleSmall,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          if ((workflow.description ?? '').isNotEmpty)
                            Padding(
                              padding: EdgeInsets.only(top: DesignSystem.xs),
                              child: Text(
                                workflow.description ?? '',
                                style: Theme.of(context).textTheme.labelSmall,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                        ],
                      ),
                    ),
                    SizedBox(width: DesignSystem.md),
                    // Favorite button
                    Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: () {
                          context
                              .read<FavoritesCubit>()
                              .toggleFavorite(workflowId);
                        },
                        borderRadius: BorderRadius.circular(8),
                        child: Padding(
                          padding: EdgeInsets.all(DesignSystem.sm),
                          child: Icon(
                            isFavorite
                                ? PhosphorIcons.star(PhosphorIconsStyle.fill)
                                : PhosphorIcons.star(PhosphorIconsStyle.regular),
                            size: DesignSystem.iconSmall,
                            color: isFavorite ? Colors.amber : accentColor,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              // Action buttons
              Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: DesignSystem.lg,
                  vertical: DesignSystem.md,
                ),
                child: Row(
                  children: [
                    // Play button
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: onRun,
                        icon: Icon(
                          PhosphorIcons.playCircle(PhosphorIconsStyle.regular),
                          size: DesignSystem.iconSmall,
                        ),
                        label: const Text('Run'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: accentColor,
                          foregroundColor: Colors.white,
                        ),
                      ),
                    ),
                    SizedBox(width: DesignSystem.sm),
                    // Edit button
                    OutlinedButton.icon(
                      onPressed: onEdit,
                      icon: Icon(
                        PhosphorIcons.pencil(PhosphorIconsStyle.regular),
                        size: DesignSystem.iconSmall,
                      ),
                      label: const Text('Edit'),
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(color: accentColor),
                        foregroundColor: accentColor,
                      ),
                    ),
                    if (onDelete != null) ...[
                      SizedBox(width: DesignSystem.sm),
                      // Delete button
                      IconButton(
                        onPressed: onDelete,
                        icon: Icon(
                          PhosphorIcons.trash(PhosphorIconsStyle.regular),
                          size: DesignSystem.iconSmall,
                          color: Colors.red,
                        ),
                        tooltip: 'Delete workflow',
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Compact workflow card for lists
class CompactWorkflowCard extends StatelessWidget {
  final ItemModel workflow;
  final Color accentColor;
  final VoidCallback onTap;
  final VoidCallback onRun;
  final String workflowId;
  final bool showFavorite;

  const CompactWorkflowCard({
    required this.workflow,
    required this.accentColor,
    required this.onTap,
    required this.onRun,
    required this.workflowId,
    this.showFavorite = true,
    Key? key,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<FavoritesCubit, FavoritesState>(
      builder: (context, favoritesState) {
        final isFavorite = showFavorite && favoritesState.isFavorite(workflowId);

        return Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(12),
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: DesignSystem.md,
                vertical: DesignSystem.sm,
              ),
              child: Row(
                children: [
                  // Play icon
                  InkWell(
                    onTap: onRun,
                    borderRadius: BorderRadius.circular(6),
                    child: Padding(
                      padding: EdgeInsets.all(DesignSystem.xs),
                      child: Icon(
                        PhosphorIcons.playCircle(PhosphorIconsStyle.regular),
                        size: DesignSystem.iconSmall,
                        color: accentColor,
                      ),
                    ),
                  ),
                  SizedBox(width: DesignSystem.md),
                  // Name and description
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          workflow.name,
                          style: Theme.of(context).textTheme.bodyMedium,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        if ((workflow.description ?? '').isNotEmpty)
                          Text(
                            workflow.description ?? '',
                            style: Theme.of(context).textTheme.labelSmall,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                      ],
                    ),
                  ),
                  // Favorite indicator
                  if (showFavorite && isFavorite)
                    Padding(
                      padding: EdgeInsets.only(left: DesignSystem.sm),
                      child: Icon(
                        PhosphorIcons.star(PhosphorIconsStyle.fill),
                        size: 16,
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
}
