import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

enum StatusType { info, success, warning, error }

class EphemeralStatusWidget extends StatelessWidget {
  final String text;
  final StatusType type;

  const EphemeralStatusWidget({
    super.key,
    required this.text,
    this.type = StatusType.info,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    Color color;
    IconData icon;

    switch (type) {
      case StatusType.error:
        color = Colors.red;
        icon = Icons.error_outline_rounded;
      case StatusType.success:
        color = Colors.green;
        icon = Icons.check_circle_outline_rounded;
      case StatusType.warning:
        color = Colors.orange;
        icon = Icons.warning_amber_rounded;
      case StatusType.info:
        color = colorScheme.primary;
        icon = Icons.info_outline_rounded;
    }

    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 4, horizontal: 4),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: color.withValues(alpha: 0.2)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 16,
              color: color.withValues(alpha: 0.9),
            ).animate().scale(duration: 200.ms, curve: Curves.easeOutBack),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                text,
                style: TextStyle(
                  fontFamily: 'PlexSans',
                  fontSize: 13,
                  color: colorScheme.onSurface.withValues(alpha: 0.8),
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class ThinkingIndicator extends StatelessWidget {
  const ThinkingIndicator({super.key});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.3),
          borderRadius: BorderRadius.circular(
            16,
          ).copyWith(topLeft: Radius.zero),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Animated dots
            Row(
              mainAxisSize: MainAxisSize.min,
              children: List.generate(3, (index) {
                return Container(
                      margin: const EdgeInsets.symmetric(horizontal: 2),
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: colorScheme.primary,
                        shape: BoxShape.circle,
                      ),
                    )
                    .animate(onPlay: (controller) => controller.repeat())
                    .scale(
                      delay: (index * 200).ms,
                      duration: 600.ms,
                      begin: const Offset(0.5, 0.5),
                      end: const Offset(1.2, 1.2),
                      curve: Curves.easeInOut,
                    )
                    .then()
                    .scale(
                      duration: 600.ms,
                      begin: const Offset(1.2, 1.2),
                      end: const Offset(0.5, 0.5),
                      curve: Curves.easeInOut,
                    );
              }),
            ),
            const SizedBox(width: 12),
            Text(
                  'Thinking...',
                  style: TextStyle(
                    fontFamily: 'PlexSans',
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: colorScheme.onSurface.withValues(alpha: 0.6),
                  ),
                )
                .animate(onPlay: (c) => c.repeat())
                .shimmer(
                  duration: 2.seconds,
                  color: colorScheme.primary.withValues(alpha: 0.5),
                ),
          ],
        ),
      ),
    );
  }
}
