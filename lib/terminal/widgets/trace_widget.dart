import 'package:dev_cleaner/terminal/models/trace_entry.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';

class TraceWidget extends StatelessWidget {
  final TraceEntry entry;

  const TraceWidget({Key? key, required this.entry}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    if (entry.steps.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(bottom: 16.0, left: 16.0, right: 16.0),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor.withValues(alpha: 0.5),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: Theme.of(context).dividerColor.withValues(alpha: 0.1),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ...entry.steps.map((step) => _buildStep(context, step)).toList(),
          ],
        ),
      ),
    );
  }

  Widget _buildStep(BuildContext context, TraceStep step) {
    IconData icon;
    Color iconColor;
    bool animate = false;

    if (step.isError) {
      icon = Icons.error_outline;
      iconColor = Theme.of(context).colorScheme.error;
    } else if (step.isCompleted) {
      icon = Icons.check_circle_outline;
      iconColor = Colors.green; // Or a success token
    } else {
      icon = Icons.refresh;
      iconColor = Theme.of(context).colorScheme.primary;
      animate = true;
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4.0),
      child: Row(
        children: [
          animate
              ? Icon(
                  icon,
                  size: 16,
                  color: iconColor,
                ).animate(onPlay: (c) => c.repeat()).rotate(duration: 1.seconds)
              : Icon(icon, size: 16, color: iconColor),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  step.title,
                  style: GoogleFonts.ibmPlexMono(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: step.isCompleted
                        ? Theme.of(context).disabledColor
                        : Theme.of(context).textTheme.bodyMedium?.color,
                  ),
                ),
                if (step.detail != null)
                  Text(
                    step.detail!,
                    style: GoogleFonts.ibmPlexMono(
                      fontSize: 11,
                      color: Theme.of(context).disabledColor,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
