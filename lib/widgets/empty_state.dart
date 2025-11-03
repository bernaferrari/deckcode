import 'package:dev_cleaner/theme/design_system.dart';
import 'package:flutter/material.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

/// Reusable empty state widget for when there's no content to display
class EmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? description;
  final String? actionLabel;
  final VoidCallback? onAction;
  final Color? iconColor;

  const EmptyState({
    required this.icon,
    required this.title,
    this.description,
    this.actionLabel,
    this.onAction,
    this.iconColor,
    Key? key,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Center(
      child: SingleChildScrollView(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // Icon
            Icon(
              icon,
              size: DesignSystem.iconXL,
              color: iconColor ?? colorScheme.primary,
            ),

            SizedBox(height: DesignSystem.lg),

            // Title
            Text(
              title,
              style: textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w600,
              ),
              textAlign: TextAlign.center,
            ),

            // Description
            if (description != null) ...[
              SizedBox(height: DesignSystem.md),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: DesignSystem.lg),
                child: Text(
                  description!,
                  style: textTheme.bodyMedium?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
            ],

            // Action Button
            if (actionLabel != null && onAction != null) ...[
              SizedBox(height: DesignSystem.xl),
              ElevatedButton.icon(
                onPressed: onAction,
                icon: Icon(PhosphorIcons.plus(PhosphorIconsStyle.regular)),
                label: Text(actionLabel!),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Empty state specifically for workflows/groups
class EmptyWorkflowState extends StatelessWidget {
  final VoidCallback onCreateWorkflow;

  const EmptyWorkflowState({
    required this.onCreateWorkflow,
    Key? key,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return EmptyState(
      icon: PhosphorIcons.folderPlus(PhosphorIconsStyle.regular),
      title: 'No workflows yet',
      description: 'Create your first workflow to get started with command automation',
      actionLabel: 'Create Workflow',
      onAction: onCreateWorkflow,
    );
  }
}

/// Empty state for when no actions are in a workflow
class EmptyActionsState extends StatelessWidget {
  final VoidCallback onAddAction;

  const EmptyActionsState({
    required this.onAddAction,
    Key? key,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return EmptyState(
      icon: PhosphorIcons.list(PhosphorIconsStyle.regular),
      title: 'No actions yet',
      description: 'Add your first action to this workflow',
      actionLabel: 'Add Action',
      onAction: onAddAction,
    );
  }
}

/// Loading state with animated skeleton
class LoadingState extends StatelessWidget {
  final String? message;

  const LoadingState({
    this.message,
    Key? key,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          // Animated spinner
          SizedBox(
            width: DesignSystem.iconXL,
            height: DesignSystem.iconXL,
            child: CircularProgressIndicator(
              valueColor: AlwaysStoppedAnimation(colorScheme.primary),
            ),
          ),

          if (message != null) ...[
            SizedBox(height: DesignSystem.md),
            Text(
              message!,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ],
        ],
      ),
    );
  }
}

/// Skeleton loader for list items
class SkeletonLoader extends StatefulWidget {
  final int itemCount;
  final double? height;
  final double? width;

  const SkeletonLoader({
    this.itemCount = 3,
    this.height,
    this.width,
    Key? key,
  }) : super(key: key);

  @override
  State<SkeletonLoader> createState() => _SkeletonLoaderState();
}

class _SkeletonLoaderState extends State<SkeletonLoader>
    with SingleTickerProviderStateMixin {
  late AnimationController _animationController;
  late Animation<double> _animation;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      duration: DesignSystem.durationSlow,
      vsync: this,
    )..repeat(reverse: true);

    _animation = Tween<double>(begin: 0.3, end: 0.7).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return ListView.builder(
      itemCount: widget.itemCount,
      itemBuilder: (context, index) {
        return Padding(
          padding: EdgeInsets.symmetric(
            vertical: DesignSystem.sm,
            horizontal: DesignSystem.md,
          ),
          child: FadeTransition(
            opacity: _animation,
            child: Container(
              height: widget.height ?? 60,
              decoration: BoxDecoration(
                color: colorScheme.surfaceVariant.withValues(alpha: 0.5),
                borderRadius: BorderRadius.circular(DesignSystem.radiusMedium),
              ),
            ),
          ),
        );
      },
    );
  }
}
