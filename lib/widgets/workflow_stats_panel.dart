import 'package:dev_cleaner/app/cubit/favorites_cubit.dart';
import 'package:dev_cleaner/data/home_model.dart';
import 'package:dev_cleaner/theme/design_system.dart';
import 'package:flutter/material.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

/// Widget to display workflow statistics with smooth animations
class WorkflowStatsPanel extends StatefulWidget {
  final HomeModel? homeModel;
  final FavoritesState favoritesState;
  final RecentWorkflowsState recentState;
  final int totalExecutions;

  const WorkflowStatsPanel({
    required this.homeModel,
    required this.favoritesState,
    required this.recentState,
    required this.totalExecutions,
    Key? key,
  }) : super(key: key);

  @override
  State<WorkflowStatsPanel> createState() => _WorkflowStatsPanelState();
}

class _WorkflowStatsPanelState extends State<WorkflowStatsPanel>
    with SingleTickerProviderStateMixin {
  late AnimationController _animationController;
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      duration: const Duration(milliseconds: 500),
      vsync: this,
    );
    _scaleAnimation = Tween<double>(begin: 0.95, end: 1.0).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeOut),
    );
    _animationController.forward();
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ScaleTransition(
      scale: _scaleAnimation,
      child: _buildStatsPanel(context),
    );
  }

  Widget _buildStatsPanel(BuildContext context) {
    if (widget.homeModel == null) {
      return const SizedBox.shrink();
    }

    final stats = _calculateStats();

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          SizedBox(width: DesignSystem.lg),
          _buildStatCard(
            context,
            icon: PhosphorIcons.listMagnifyingGlass(PhosphorIconsStyle.regular),
            label: 'Total Workflows',
            value: stats['total'].toString(),
            color: Colors.blue,
          ),
          SizedBox(width: DesignSystem.md),
          _buildStatCard(
            context,
            icon: PhosphorIcons.star(PhosphorIconsStyle.fill),
            label: 'Favorites',
            value: stats['favorites'].toString(),
            color: Colors.amber,
          ),
          SizedBox(width: DesignSystem.md),
          _buildStatCard(
            context,
            icon: PhosphorIcons.clock(PhosphorIconsStyle.regular),
            label: 'Recent',
            value: stats['recent'].toString(),
            color: Colors.purple,
          ),
          SizedBox(width: DesignSystem.md),
          _buildStatCard(
            context,
            icon: PhosphorIcons.play(PhosphorIconsStyle.fill),
            label: 'Executions',
            value: widget.totalExecutions.toString(),
            color: Colors.green,
          ),
          SizedBox(width: DesignSystem.md),
          _buildStatCard(
            context,
            icon: PhosphorIcons.folders(PhosphorIconsStyle.regular),
            label: 'Groups',
            value: stats['groups'].toString(),
            color: Colors.orange,
          ),
          SizedBox(width: DesignSystem.lg),
        ],
      ),
    );
  }

  Widget _buildStatCard(
    BuildContext context, {
    required IconData icon,
    required String label,
    required String value,
    required Color color,
  }) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: DesignSystem.lg,
        vertical: DesignSystem.md,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: color.withValues(alpha: 0.3),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 24, color: color),
          SizedBox(height: DesignSystem.sm),
          Text(
            value,
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  color: color,
                  fontWeight: FontWeight.bold,
                ),
          ),
          SizedBox(height: DesignSystem.xs),
          Text(
            label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: color,
                ),
          ),
        ],
      ),
    );
  }

  Map<String, int> _calculateStats() {
    if (widget.homeModel == null) {
      return {
        'total': 0,
        'favorites': 0,
        'recent': 0,
        'groups': 0,
      };
    }

    int totalWorkflows = 0;
    for (final group in widget.homeModel!.groups) {
      totalWorkflows += group.items.length;
    }

    return {
      'total': totalWorkflows,
      'favorites': widget.favoritesState.count,
      'recent': widget.recentState.count,
      'groups': widget.homeModel!.groups.length,
    };
  }
}

/// Detailed statistics panel
class DetailedStatsPanel extends StatelessWidget {
  final HomeModel? homeModel;
  final FavoritesState favoritesState;
  final RecentWorkflowsState recentState;

  const DetailedStatsPanel({
    required this.homeModel,
    required this.favoritesState,
    required this.recentState,
    Key? key,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    if (homeModel == null) {
      return _buildEmptyState(context);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsets.all(DesignSystem.lg),
          child: Text(
            'Workflow Statistics',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
        ),
        _buildStatsList(context),
      ],
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    return Center(
      child: Padding(
        padding: EdgeInsets.all(DesignSystem.xxl),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              PhosphorIcons.listMagnifyingGlass(PhosphorIconsStyle.regular),
              size: 48,
              color: Theme.of(context).colorScheme.outline,
            ),
            SizedBox(height: DesignSystem.lg),
            Text(
              'No workflows yet',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            SizedBox(height: DesignSystem.sm),
            Text(
              'Create or import workflows to see statistics',
              style: Theme.of(context).textTheme.bodySmall,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatsList(BuildContext context) {
    final stats = _calculateStats();

    return Padding(
      padding: EdgeInsets.symmetric(horizontal: DesignSystem.lg),
      child: Column(
        children: [
          _buildStatRow(
            context,
            icon: PhosphorIcons.listMagnifyingGlass(PhosphorIconsStyle.regular),
            label: 'Total Workflows',
            value: stats['total'].toString(),
            description: 'Across all groups',
          ),
          _buildDivider(context),
          _buildStatRow(
            context,
            icon: PhosphorIcons.folders(PhosphorIconsStyle.regular),
            label: 'Workflow Groups',
            value: stats['groups'].toString(),
            description: 'Organized categories',
          ),
          _buildDivider(context),
          _buildStatRow(
            context,
            icon: PhosphorIcons.star(PhosphorIconsStyle.fill),
            label: 'Favorited',
            value: favoritesState.count.toString(),
            description: 'Starred workflows',
            color: Colors.amber,
          ),
          _buildDivider(context),
          _buildStatRow(
            context,
            icon: PhosphorIcons.clock(PhosphorIconsStyle.regular),
            label: 'Recently Used',
            value: recentState.count.toString(),
            description: 'Last ${recentState.count} executed',
          ),
          _buildDivider(context),
          _buildAverageStats(context),
        ],
      ),
    );
  }

  Widget _buildStatRow(
    BuildContext context, {
    required IconData icon,
    required String label,
    required String value,
    required String description,
    Color color = const Color(0xFF2196F3),
  }) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: DesignSystem.md),
      child: Row(
        children: [
          Icon(icon, size: 24, color: color),
          SizedBox(width: DesignSystem.lg),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                ),
                SizedBox(height: DesignSystem.xs),
                Text(
                  description,
                  style: Theme.of(context).textTheme.labelSmall,
                ),
              ],
            ),
          ),
          Container(
            padding: EdgeInsets.symmetric(
              horizontal: DesignSystem.md,
              vertical: DesignSystem.sm,
            ),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              value,
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    color: color,
                    fontWeight: FontWeight.bold,
                  ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDivider(BuildContext context) {
    return Divider(
      color: Theme.of(context).colorScheme.outlineVariant.withValues(alpha: 0.3),
    );
  }

  Widget _buildAverageStats(BuildContext context) {
    if (homeModel == null || homeModel!.groups.isEmpty) {
      return const SizedBox.shrink();
    }

    int totalWorkflows = 0;
    for (final group in homeModel!.groups) {
      totalWorkflows += group.items.length;
    }

    final avgPerGroup = totalWorkflows / homeModel!.groups.length;

    return Padding(
      padding: EdgeInsets.only(top: DesignSystem.md),
      child: Container(
        padding: EdgeInsets.all(DesignSystem.lg),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            Icon(
              PhosphorIcons.arrowUpRight(PhosphorIconsStyle.regular),
              size: 24,
              color: Theme.of(context).colorScheme.primary,
            ),
            SizedBox(width: DesignSystem.lg),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Average Workflows per Group',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                  ),
                  SizedBox(height: DesignSystem.xs),
                  Text(
                    'Optimized for ${avgPerGroup.toStringAsFixed(1)} workflows',
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
                ],
              ),
            ),
            Container(
              padding: EdgeInsets.symmetric(
                horizontal: DesignSystem.md,
                vertical: DesignSystem.sm,
              ),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.primary,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                avgPerGroup.toStringAsFixed(1),
                style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Map<String, int> _calculateStats() {
    if (homeModel == null) {
      return {
        'total': 0,
        'groups': 0,
      };
    }

    int totalWorkflows = 0;
    for (final group in homeModel!.groups) {
      totalWorkflows += group.items.length;
    }

    return {
      'total': totalWorkflows,
      'groups': homeModel!.groups.length,
    };
  }
}
