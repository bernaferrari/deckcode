import 'package:beamer/beamer.dart';
import 'package:dev_cleaner/app/cubit/detail_cubit.dart';
import 'package:dev_cleaner/app/cubit/favorites_cubit.dart';
import 'package:dev_cleaner/app/cubit/home_cubit.dart';
import 'package:dev_cleaner/app/cubit/workflow_search.dart';
import 'package:dev_cleaner/data/home_group.dart';
import 'package:dev_cleaner/data/home_model.dart';
import 'package:dev_cleaner/data/item_model.dart';
import 'package:dev_cleaner/dialogs/add_group_dialog.dart';
import 'package:dev_cleaner/dialogs/create_workflow_dialog.dart';
import 'package:dev_cleaner/dialogs/edit_workflow_dialog.dart';
import 'package:dev_cleaner/home/templates_browser.dart';
import 'package:dev_cleaner/services/makefile_import_service.dart';
import 'package:dev_cleaner/tailwind_colors.dart';
import 'package:dev_cleaner/theme/design_system.dart';
import 'package:dev_cleaner/widgets/animation_helpers.dart';
import 'package:dev_cleaner/widgets/empty_state.dart';
import 'package:dev_cleaner/widgets/recent_workflows_section.dart';
import 'package:dev_cleaner/widgets/workflow_search_bar.dart';
import 'package:dev_cleaner/widgets/workflow_stats_panel.dart';
import 'package:dotted_border/dotted_border.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../app/app.dart';
import '../app/cubit/process_cubit.dart';

class HomePanel extends StatefulWidget with WorkflowSearch {
  final Color containerColor;

  const HomePanel({
    required this.containerColor,
    Key? key,
  }) : super(key: key);

  @override
  State<HomePanel> createState() => _HomePanelState();
}

class _HomePanelState extends State<HomePanel> with WorkflowSearch {
  String _searchQuery = '';

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<HomeCubit, HomeModel?>(builder: (context, state) {
      if (state == null) {
        return const SizedBox();
      }

      // Show empty state if no groups
      if (state.groups.isEmpty) {
        return Scaffold(
          backgroundColor: Theme.of(context).colorScheme.surface,
          body: Center(
            child: SingleChildScrollView(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  EmptyWorkflowState(
                    onCreateWorkflow: () => _showCreateWorkflowDialog(context),
                  ),
                  SizedBox(height: DesignSystem.xl),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _buildImportButton(context),
                      SizedBox(width: DesignSystem.md),
                      _buildTemplatesButton(context),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      }

      // Get filtered groups based on search query
      final filteredGroups = _searchQuery.isEmpty
          ? state.groups
          : widget.searchWorkflows(state, _searchQuery);

      return Scaffold(
        backgroundColor: Theme.of(context).colorScheme.surface,
        body: Column(
          children: [
            // Stats panel - show quick overview
            if (_searchQuery.isEmpty)
              BlocBuilder<RecentWorkflowsCubit, RecentWorkflowsState>(
                builder: (context, recentState) {
                  return BlocBuilder<FavoritesCubit, FavoritesState>(
                    builder: (context, favoritesState) {
                      return WorkflowStatsPanel(
                        homeModel: state,
                        favoritesState: favoritesState,
                        recentState: recentState,
                        totalExecutions: 0, // TODO: Get from usage cubit
                      );
                    },
                  );
                },
              ),
            // Search bar
            Padding(
              padding: EdgeInsets.all(DesignSystem.lg),
              child: WorkflowSearchBar(
                onSearchChanged: (query) => setState(() => _searchQuery = query),
                onClear: () => setState(() => _searchQuery = ''),
                initialQuery: _searchQuery,
              ),
            ),
            // Recent and Favorite sections - only show when not searching
            if (_searchQuery.isEmpty)
              BlocBuilder<RecentWorkflowsCubit, RecentWorkflowsState>(
                builder: (context, recentState) {
                  return BlocBuilder<FavoritesCubit, FavoritesState>(
                    builder: (context, favoritesState) {
                      return Column(
                        children: [
                          if (recentState.workflowIds.isNotEmpty)
                            RecentWorkflowsSection(
                              homeModel: state,
                              recentWorkflowIds: recentState.workflowIds,
                              onClearRecent: () => context.read<RecentWorkflowsCubit>().clearAll(),
                              onWorkflowTapped: (workflowId) {
                                // Find workflow and navigate to details
                                _navigateToWorkflow(context, state, workflowId);
                              },
                              onWorkflowRun: (workflowId) {
                                _runWorkflow(context, state, workflowId);
                              },
                            ),
                          if (favoritesState.favoriteIds.isNotEmpty)
                            FavoriteWorkflowsSection(
                              homeModel: state,
                              favoriteIds: favoritesState.favoriteIds,
                              onWorkflowTapped: (workflowId) {
                                _navigateToWorkflow(context, state, workflowId);
                              },
                              onWorkflowRun: (workflowId) {
                                _runWorkflow(context, state, workflowId);
                              },
                            ),
                        ],
                      );
                    },
                  );
                },
              ),
            // Results info or empty state
            if (_searchQuery.isNotEmpty && filteredGroups.isEmpty)
              Expanded(
                child: NoSearchResults(
                  query: _searchQuery,
                  onClear: () => setState(() => _searchQuery = ''),
                ),
              )
            else if (_searchQuery.isNotEmpty)
              Padding(
                padding: EdgeInsets.symmetric(horizontal: DesignSystem.lg),
                child: SearchResultsInfo(
                  query: _searchQuery,
                  resultCount: filteredGroups.fold<int>(
                    0,
                    (sum, group) => sum + group.items.length,
                  ),
                  totalCount: widget.countWorkflows(state),
                  onClear: () => setState(() => _searchQuery = ''),
                ),
              ),
            SizedBox(height: DesignSystem.md),
            // Workflows list
            Expanded(
              child: ListView(
                padding: EdgeInsets.symmetric(
                  horizontal: DesignSystem.lg,
                  vertical: DesignSystem.md,
                ),
                children: [
                  StaggeredListBuilder(
                    itemCount: filteredGroups.length + 1,
                    staggerDelay: const Duration(milliseconds: 80),
                    itemBuilder: (context, index, animation) {
                // Show add group button at the end (only if not searching)
                if (index == filteredGroups.length) {
                  if (_searchQuery.isNotEmpty) {
                    return const SizedBox.shrink();
                  }
                  return Padding(
                    padding: EdgeInsets.only(top: DesignSystem.md),
                    child: DottedBorder(
                      options: RoundedRectDottedBorderOptions(
                        radius: Radius.circular(defaultBorderRadius),
                        color: Theme.of(context).colorScheme.primary,
                        strokeCap: StrokeCap.round,
                        padding: EdgeInsets.zero,
                        dashPattern: [8, 8],
                      ),
                      child: TextButton(
                        style: TextButton.styleFrom(
                          foregroundColor: Theme.of(context).colorScheme.primary,
                          padding: EdgeInsets.all(12),
                          elevation: 0,
                          backgroundColor: Colors.transparent,
                        ),
                        onPressed: () => _showAddGroupDialog(context),
                        child: Center(
                          child: Icon(
                            PhosphorIcons.plus(PhosphorIconsStyle.regular),
                            size: 16,
                          ),
                        ),
                      ),
                    ),
                  );
                }

                final group = filteredGroups[index];
                return Padding(
                  padding: EdgeInsets.only(bottom: DesignSystem.md),
                  child: HoverEffect(
                    child: _buildGroupCard(context, group),
                  ),
                );
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    });
  }

  Widget _buildGroupCard(BuildContext context, dynamic group) {
    return Container(
      padding: EdgeInsets.all(DesignSystem.lg),
      decoration: BoxDecoration(
        color: appColorsMap[group.items.first.color]![500]!
            .withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                padding: EdgeInsets.all(DesignSystem.sm),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(DesignSystem.radiusSmall),
                  color: appColorsMap[group.items.first.color]![500]!,
                ),
                child: Icon(
                  PhosphorIcons.wine(PhosphorIconsStyle.regular),
                  size: DesignSystem.iconSmall,
                  color: Colors.white,
                ),
              ),
              SizedBox(width: DesignSystem.md),
              Expanded(
                child: Text(
                  group.name,
                  style: Theme.of(context).textTheme.titleLarge,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          SizedBox(height: DesignSystem.lg),
          // Actions in the group
          for (var item in group.items)
            Row(
              children: [
                TextButton(
                  onPressed: () {
                    context.read<ProcessCubit>().queueActions(item.actions);
                  },
                  child: Icon(
                    PhosphorIcons.playCircle(PhosphorIconsStyle.regular),
                    size: DesignSystem.iconSmall,
                    color: appColorsMap[group.items.first.color]![500]!,
                  ),
                ),
                Expanded(
                  child: TextButton(
                    style: TextButton.styleFrom(
                      foregroundColor: Theme.of(context).colorScheme.onSurface,
                      textStyle: Theme.of(context).textTheme.bodyMedium,
                      alignment: Alignment.centerLeft,
                      padding: EdgeInsets.symmetric(
                        horizontal: DesignSystem.md,
                        vertical: DesignSystem.sm,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20),
                      ),
                    ),
                    onPressed: () {
                      context.read<DetailCubit>().set(item);
                      Beamer.of(context).beamToNamed('/home/details');
                    },
                    child: Text(item.name),
                  ),
                ),
                IconButton(
                  icon: Icon(PhosphorIcons.pencil(PhosphorIconsStyle.regular)),
                  iconSize: 18,
                  onPressed: () => _showEditWorkflowDialog(context, item, group.name),
                  tooltip: 'Edit workflow',
                ),
                IconButton(
                  icon: Icon(PhosphorIcons.trash(PhosphorIconsStyle.regular)),
                  iconSize: 18,
                  onPressed: () => _showDeleteWorkflowDialog(context, item, group.name),
                  tooltip: 'Delete workflow',
                ),
              ],
            ),
          SizedBox(height: DesignSystem.sm),
          Row(
            children: [
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: appColorsMap[group.items.first.color]![500]!,
                  minimumSize: const Size.square(36),
                  padding: EdgeInsets.symmetric(horizontal: DesignSystem.md),
                  textStyle: Theme.of(context).textTheme.bodySmall,
                  side: BorderSide(
                    color: appColorsMap[group.items.first.color]![500]!,
                  ),
                ),
                onPressed: () {
                  // TODO: Show group folder
                },
                label: const Text("actions"),
                icon: Icon(
                  PhosphorIcons.folder(PhosphorIconsStyle.regular),
                  size: DesignSystem.iconSmall,
                ),
              ),
              const Spacer(),
              OutlinedButton(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.square(36),
                  padding: EdgeInsets.zero,
                  side: BorderSide(
                    color: appColorsMap[group.items.first.color]![500]!,
                  ),
                ),
                onPressed: () {
                  // TODO: Show edit group dialog
                },
                child: Icon(
                  PhosphorIcons.pencil(PhosphorIconsStyle.regular),
                  size: DesignSystem.iconSmall,
                  color: appColorsMap[group.items.first.color]![500]!,
                ),
              ),
              SizedBox(width: DesignSystem.sm),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  minimumSize: const Size.square(36),
                  backgroundColor: appColorsMap[group.items.first.color]![500]!,
                  padding: EdgeInsets.zero,
                ),
                onPressed: () {
                  // TODO: Show add action dialog
                },
                child: Icon(
                  PhosphorIcons.plus(PhosphorIconsStyle.regular),
                  size: DesignSystem.iconSmall,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// Build the import Makefile button
  Widget _buildImportButton(BuildContext context) {
    return ElevatedButton.icon(
      onPressed: () => _handleMakefileImport(context),
      icon: Icon(PhosphorIcons.upload(PhosphorIconsStyle.regular)),
      label: Text('Import Makefile'),
      style: ElevatedButton.styleFrom(
        backgroundColor: Theme.of(context).colorScheme.primary,
        foregroundColor: Theme.of(context).colorScheme.onPrimary,
        padding: EdgeInsets.symmetric(
          horizontal: DesignSystem.lg,
          vertical: DesignSystem.md,
        ),
      ),
    );
  }

  /// Build the browse templates button
  Widget _buildTemplatesButton(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: () {
        showDialog(
          context: context,
          builder: (context) => const TemplatesBrowserDialog(),
        );
      },
      icon: Icon(PhosphorIcons.package(PhosphorIconsStyle.regular)),
      label: const Text('Browse Templates'),
      style: OutlinedButton.styleFrom(
        padding: EdgeInsets.symmetric(
          horizontal: DesignSystem.lg,
          vertical: DesignSystem.md,
        ),
      ),
    );
  }

  /// Handle Makefile import with file picker and confirmation
  void _handleMakefileImport(BuildContext context) async {
    try {
      // Show loading dialog
      if (!context.mounted) return;
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (_) => Center(
          child: CircularProgressIndicator(
            color: Theme.of(context).colorScheme.primary,
          ),
        ),
      );

      // Quick import (file picker + parse)
      final result = await MakefileImportService.quickImport();

      // Close loading dialog
      if (!context.mounted) return;
      Navigator.pop(context);

      if (!result.success) {
        // Show error
        if (!context.mounted) return;
        _showImportErrorDialog(context, result.errorMessage ?? 'Unknown error');
        return;
      }

      // Show confirmation dialog
      if (!context.mounted) return;
      _showImportConfirmationDialog(context, result);
    } catch (e) {
      if (!context.mounted) return;
      Navigator.pop(context);
      _showImportErrorDialog(context, 'Unexpected error: $e');
    }
  }

  /// Show import confirmation dialog
  void _showImportConfirmationDialog(
    BuildContext context,
    ImportResult result,
  ) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Import Makefile'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Successfully parsed Makefile:'),
            SizedBox(height: DesignSystem.md),
            Text(
              'File: ${result.fileName}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            Text(
              'Targets: ${result.targetCount}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            SizedBox(height: DesignSystem.lg),
            Text(
              'Import targets as a new workflow group?',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              _performImport(context, result);
            },
            child: Text('Import'),
          ),
        ],
      ),
    );
  }

  /// Show import error dialog
  void _showImportErrorDialog(BuildContext context, String message) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Import Error'),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('OK'),
          ),
        ],
      ),
    );
  }

  /// Perform the actual import - add groups to home cubit
  void _performImport(BuildContext context, ImportResult result) {
    try {
      // Add all imported groups to home
      for (final group in result.groups) {
        context.read<HomeCubit>().addGroup(group);
      }

      // Show success message
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Successfully imported ${result.targetCount} targets',
          ),
          backgroundColor: Theme.of(context).colorScheme.primary,
          duration: Duration(seconds: 3),
        ),
      );
    } catch (e) {
      _showImportErrorDialog(context, 'Failed to import: $e');
    }
  }

  /// Navigate to workflow details
  void _navigateToWorkflow(BuildContext context, HomeModel homeModel, String workflowId) {
    // Find the workflow in the model
    for (final group in homeModel.groups) {
      for (final item in group.items) {
        if (item.name == workflowId || item.name.replaceAll(' ', '_') == workflowId) {
          context.read<DetailCubit>().set(item);
          // Track recent usage
          context.read<RecentWorkflowsCubit>().addRecent(workflowId);
          Beamer.of(context).beamToNamed('/home/details');
          return;
        }
      }
    }
  }

  /// Run a workflow
  void _runWorkflow(BuildContext context, HomeModel homeModel, String workflowId) {
    // Find the workflow in the model
    for (final group in homeModel.groups) {
      for (final item in group.items) {
        if (item.name == workflowId || item.name.replaceAll(' ', '_') == workflowId) {
          // Queue the actions to run
          context.read<ProcessCubit>().queueActions(item.actions);
          // Track recent usage
          context.read<RecentWorkflowsCubit>().addRecent(workflowId);
          // Track execution
          context.read<WorkflowUsageCubit>().recordExecution(workflowId, Duration.zero);
          return;
        }
      }
    }
  }

  /// Show create workflow dialog
  Future<void> _showCreateWorkflowDialog(BuildContext context, [String? groupName]) async {
    // Save cubit reference before async gap
    final homeCubit = context.read<HomeCubit>();
    final scaffoldMessenger = ScaffoldMessenger.of(context);
    final theme = Theme.of(context);

    final workflow = await showDialog<ItemModel>(
      context: context,
      builder: (context) => CreateWorkflowDialog(groupName: groupName),
    );

    if (workflow != null && mounted) {
      // Create a new group for this workflow or add to existing
      final currentState = homeCubit.state;
      if (currentState == null) return;

      // Find existing group or create new "General" group
      HomeGroup? targetGroup;
      if (groupName != null) {
        targetGroup = currentState.groups.firstWhere(
          (g) => g.name == groupName,
          orElse: () => HomeGroup(name: groupName, description: '', items: []),
        );
      }

      if (targetGroup == null) {
        // Create new "General" group
        targetGroup = HomeGroup(
          name: 'General',
          description: 'General workflows',
          items: [workflow],
        );
        homeCubit.addGroup(targetGroup);
      } else {
        // Add to existing group
        final updatedGroup = HomeGroup(
          name: targetGroup.name,
          description: targetGroup.description,
          items: [...targetGroup.items, workflow],
        );

        // Update the home model
        final updatedGroups = currentState.groups.map((g) {
          return g.name == targetGroup!.name ? updatedGroup : g;
        }).toList();

        // If group didn't exist, add it
        if (!currentState.groups.any((g) => g.name == targetGroup!.name)) {
          updatedGroups.add(updatedGroup);
        }

        homeCubit.updateGroups(updatedGroups);
      }

      // Show success message
      scaffoldMessenger.showSnackBar(
        SnackBar(
          content: Text('Workflow "${workflow.name}" created successfully'),
          backgroundColor: theme.colorScheme.primary,
          duration: Duration(seconds: 2),
        ),
      );
    }
  }

  /// Show edit workflow dialog
  Future<void> _showEditWorkflowDialog(BuildContext context, ItemModel workflow, String groupName) async {
    final homeCubit = context.read<HomeCubit>();
    final scaffoldMessenger = ScaffoldMessenger.of(context);
    final theme = Theme.of(context);

    final editedWorkflow = await showDialog<ItemModel>(
      context: context,
      builder: (context) => EditWorkflowDialog(
        workflow: workflow,
        groupName: groupName,
      ),
    );

    if (editedWorkflow != null && mounted) {
      final currentState = homeCubit.state;
      if (currentState == null) return;

      // Find the group and replace the workflow
      final updatedGroups = currentState.groups.map((g) {
        if (g.name == groupName) {
          final updatedItems = g.items.map((item) {
            return item.name == workflow.name ? editedWorkflow : item;
          }).toList();
          return HomeGroup(
            name: g.name,
            description: g.description,
            items: updatedItems,
          );
        }
        return g;
      }).toList();

      homeCubit.updateGroups(updatedGroups);

      scaffoldMessenger.showSnackBar(
        SnackBar(
          content: Text('Workflow "${editedWorkflow.name}" updated successfully'),
          backgroundColor: theme.colorScheme.primary,
          duration: Duration(seconds: 2),
        ),
      );
    }
  }

  /// Show delete workflow confirmation dialog
  Future<void> _showDeleteWorkflowDialog(BuildContext context, ItemModel workflow, String groupName) async {
    final homeCubit = context.read<HomeCubit>();
    final scaffoldMessenger = ScaffoldMessenger.of(context);
    final theme = Theme.of(context);

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Delete Workflow?'),
        content: Text(
          'Are you sure you want to delete "${workflow.name}"? This action cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            child: Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      final currentState = homeCubit.state;
      if (currentState == null) return;

      // Find the group and remove the workflow
      final updatedGroups = currentState.groups.map((g) {
        if (g.name == groupName) {
          final updatedItems = g.items.where((item) => item.name != workflow.name).toList();
          return HomeGroup(
            name: g.name,
            description: g.description,
            items: updatedItems,
          );
        }
        return g;
      }).toList();

      // Remove empty groups
      final filteredGroups = updatedGroups.where((g) => g.items.isNotEmpty).toList();

      homeCubit.updateGroups(filteredGroups);

      scaffoldMessenger.showSnackBar(
        SnackBar(
          content: Text('Workflow "${workflow.name}" deleted'),
          backgroundColor: theme.colorScheme.error,
          duration: Duration(seconds: 2),
        ),
      );
    }
  }

  /// Show add group dialog
  Future<void> _showAddGroupDialog(BuildContext context) async {
    final homeCubit = context.read<HomeCubit>();
    final scaffoldMessenger = ScaffoldMessenger.of(context);
    final theme = Theme.of(context);

    final group = await showDialog<HomeGroup>(
      context: context,
      builder: (context) => AddGroupDialog(),
    );

    if (group != null && mounted) {
      homeCubit.addGroup(group);

      scaffoldMessenger.showSnackBar(
        SnackBar(
          content: Text('Group "${group.name}" created successfully'),
          backgroundColor: theme.colorScheme.primary,
          duration: Duration(seconds: 2),
        ),
      );
    }
  }
}
