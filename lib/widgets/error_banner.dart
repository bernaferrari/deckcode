import 'package:dev_cleaner/theme/design_system.dart';
import 'package:flutter/material.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

/// Error banner displayed at the top of a panel
/// Shows error message with optional actions (retry, dismiss)
class ErrorBanner extends StatelessWidget {
  final String message;
  final String? details;
  final VoidCallback? onRetry;
  final VoidCallback? onDismiss;
  final bool dismissible;

  const ErrorBanner({
    required this.message,
    this.details,
    this.onRetry,
    this.onDismiss,
    this.dismissible = true,
    Key? key,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Container(
      color: colorScheme.errorContainer,
      padding: EdgeInsets.all(DesignSystem.md),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Header row: icon, title, close button
          Row(
            children: [
              // Error icon
              Icon(
                PhosphorIcons.warning(PhosphorIconsStyle.fill),
                color: colorScheme.error,
                size: DesignSystem.iconLarge,
              ),

              SizedBox(width: DesignSystem.md),

              // Message
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      message,
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                            color: colorScheme.error,
                            fontWeight: FontWeight.w600,
                          ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),

              // Close button (if dismissible)
              if (dismissible)
                Semantics(
                  label: 'Dismiss error',
                  button: true,
                  enabled: true,
                  onTap: onDismiss,
                  child: IconButton(
                    icon: Icon(PhosphorIcons.x(PhosphorIconsStyle.regular)),
                    onPressed: onDismiss,
                    constraints: BoxConstraints(
                      minWidth: DesignSystem.iconLarge,
                      minHeight: DesignSystem.iconLarge,
                    ),
                  ),
                ),
            ],
          ),

          // Details row (if present)
          if (details != null) ...[
            SizedBox(height: DesignSystem.sm),
            Row(
              children: [
                SizedBox(width: DesignSystem.iconLarge + DesignSystem.md),
                Expanded(
                  child: Text(
                    details!,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: colorScheme.onErrorContainer,
                        ),
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ],

          // Action buttons row (if present)
          if (onRetry != null || onDismiss != null) ...[
            SizedBox(height: DesignSystem.md),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                if (onRetry != null) ...[
                  TextButton(
                    onPressed: onRetry,
                    child: Row(
                      children: [
                        Icon(
                          PhosphorIcons.arrowClockwise(PhosphorIconsStyle.regular),
                          size: DesignSystem.iconSmall,
                        ),
                        SizedBox(width: DesignSystem.sm),
                        Text('Retry'),
                      ],
                    ),
                  ),
                  SizedBox(width: DesignSystem.sm),
                ],
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// Inline error message for forms
class InlineError extends StatelessWidget {
  final String message;
  final EdgeInsets? padding;

  const InlineError({
    required this.message,
    this.padding,
    Key? key,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Padding(
      padding: padding ?? EdgeInsets.only(top: DesignSystem.sm),
      child: Row(
        children: [
          Icon(
            PhosphorIcons.circle(PhosphorIconsStyle.fill),
            color: colorScheme.error,
            size: DesignSystem.iconSmall,
          ),
          SizedBox(width: DesignSystem.sm),
          Expanded(
            child: Text(
              message,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: colorScheme.error,
                  ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Toast-style notification for temporary messages
class ToastNotification extends StatefulWidget {
  final String message;
  final ToastType type;
  final Duration duration;
  final VoidCallback? onDismiss;

  const ToastNotification({
    required this.message,
    this.type = ToastType.info,
    this.duration = const Duration(seconds: 4),
    this.onDismiss,
    Key? key,
  }) : super(key: key);

  @override
  State<ToastNotification> createState() => _ToastNotificationState();
}

enum ToastType { success, error, warning, info }

class _ToastNotificationState extends State<ToastNotification>
    with SingleTickerProviderStateMixin {
  late AnimationController _animationController;
  late Animation<Offset> _slideAnimation;

  @override
  void initState() {
    super.initState();

    _animationController = AnimationController(
      duration: DesignSystem.durationFast,
      vsync: this,
    );

    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, 2),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeOut),
    );

    _animationController.forward();

    Future.delayed(widget.duration, () {
      if (mounted) {
        _animationController.reverse().then((_) {
          if (mounted) {
            widget.onDismiss?.call();
          }
        });
      }
    });
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  Color _getBackgroundColor(ColorScheme colorScheme) {
    switch (widget.type) {
      case ToastType.success:
        return colorScheme.primaryContainer;
      case ToastType.error:
        return colorScheme.errorContainer;
      case ToastType.warning:
        return const Color(0xFFFEF3C7);
      case ToastType.info:
        return colorScheme.primaryContainer;
    }
  }

  Color _getForegroundColor(ColorScheme colorScheme) {
    switch (widget.type) {
      case ToastType.success:
        return Colors.green[700]!;
      case ToastType.error:
        return colorScheme.error;
      case ToastType.warning:
        return Colors.amber[900]!;
      case ToastType.info:
        return colorScheme.primary;
    }
  }

  IconData _getIcon() {
    switch (widget.type) {
      case ToastType.success:
        return PhosphorIcons.checkCircle(PhosphorIconsStyle.fill);
      case ToastType.error:
        return PhosphorIcons.xCircle(PhosphorIconsStyle.fill);
      case ToastType.warning:
        return PhosphorIcons.warning(PhosphorIconsStyle.fill);
      case ToastType.info:
        return PhosphorIcons.info(PhosphorIconsStyle.fill);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return SlideTransition(
      position: _slideAnimation,
      child: Container(
        margin: EdgeInsets.all(DesignSystem.md),
        padding: EdgeInsets.all(DesignSystem.md),
        decoration: BoxDecoration(
          color: _getBackgroundColor(colorScheme),
          borderRadius: BorderRadius.circular(DesignSystem.radiusMedium),
          border: Border.all(
            color: _getForegroundColor(colorScheme).withValues(alpha: 0.3),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              _getIcon(),
              color: _getForegroundColor(colorScheme),
              size: DesignSystem.iconLarge,
            ),
            SizedBox(width: DesignSystem.md),
            Expanded(
              child: Text(
                widget.message,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: _getForegroundColor(colorScheme),
                      fontWeight: FontWeight.w500,
                    ),
              ),
            ),
            SizedBox(width: DesignSystem.md),
            GestureDetector(
              onTap: () {
                _animationController.reverse().then((_) {
                  if (mounted) {
                    widget.onDismiss?.call();
                  }
                });
              },
              child: Icon(
                PhosphorIcons.x(PhosphorIconsStyle.regular),
                color: _getForegroundColor(colorScheme),
                size: DesignSystem.iconMedium,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
