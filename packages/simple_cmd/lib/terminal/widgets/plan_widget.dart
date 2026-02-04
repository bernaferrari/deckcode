import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_animate/flutter_animate.dart';

class PlanWidget extends StatelessWidget {
  final List<String> items;

  const PlanWidget({super.key, required this.items});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    if (items.isEmpty) return const SizedBox.shrink();

    // Parse items for status
    int completed = 0;
    final parsedItems = items.map((item) {
      var text = item.trim();
      var isDone = false;
      if (text.startsWith('- [x]') || text.startsWith('[x]')) {
        isDone = true;
        text = text.replaceAll(RegExp(r'^-? ?\[x\] ?'), '');
      } else if (text.startsWith('- [ ]') || text.startsWith('[ ]')) {
        text = text.replaceAll(RegExp(r'^-? ?\[ \] ?'), '');
      } else if (text.startsWith('- ')) {
        text = text.substring(2);
      }
      if (isDone) completed++;
      return (text: text, isDone: isDone);
    }).toList();

    final total = items.length;
    final progress = total > 0 ? completed / total : 0.0;
    final isAllDone = completed == total && total > 0;

    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 8),
        padding: const EdgeInsets.all(16),
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.85,
        ),
        decoration: BoxDecoration(
          color: colorScheme.surfaceContainer.withValues(alpha: 0.5),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: colorScheme.outlineVariant.withValues(alpha: 0.2),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Stack(
                  alignment: Alignment.center,
                  children: [
                    SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        value: progress,
                        strokeWidth: 3,
                        backgroundColor: colorScheme.onSurface.withValues(
                          alpha: 0.1,
                        ),
                        color: isAllDone ? Colors.green : colorScheme.primary,
                      ),
                    ),
                    if (isAllDone)
                      Icon(Icons.check, size: 12, color: Colors.green),
                  ],
                ),
                const SizedBox(width: 10),
                Text(
                  'Plan',
                  style: GoogleFonts.inter(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: colorScheme.onSurface,
                  ),
                ),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: (isAllDone ? Colors.green : colorScheme.primary)
                        .withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '$completed of $total Done',
                    style: GoogleFonts.inter(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: isAllDone ? Colors.green : colorScheme.primary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            ...parsedItems.asMap().entries.map((entry) {
              final item = entry.value;
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                          item.isDone
                              ? Icons.check_circle_rounded
                              : Icons.radio_button_unchecked_rounded,
                          size: 16,
                          color: item.isDone
                              ? Colors.green
                              : colorScheme.onSurface.withValues(alpha: 0.3),
                        )
                        .animate(target: item.isDone ? 1 : 0)
                        .scale(
                          duration: 200.ms,
                          curve: Curves.easeOutBack,
                          begin: const Offset(0.8, 0.8),
                          end: const Offset(1, 1),
                        ),
                    const SizedBox(width: 12),
                    Expanded(
                      child:
                          Text(
                                item.text,
                                style: GoogleFonts.inter(
                                  fontSize: 14,
                                  height: 1.4,
                                  color: item.isDone
                                      ? colorScheme.onSurface.withValues(
                                          alpha: 0.6,
                                        )
                                      : colorScheme.onSurface.withValues(
                                          alpha: 0.9,
                                        ),
                                  decoration: item.isDone
                                      ? TextDecoration.lineThrough
                                      : null,
                                  decorationColor: colorScheme.onSurface
                                      .withValues(alpha: 0.3),
                                ),
                              )
                              .animate(target: item.isDone ? 1 : 0)
                              .tint(
                                color: colorScheme.onSurface.withValues(
                                  alpha: 0.5,
                                ),
                                duration: 300.ms,
                              ),
                    ),
                  ],
                ),
              );
            }),
          ],
        ),
      ),
    );
  }
}
