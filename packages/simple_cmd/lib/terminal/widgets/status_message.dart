import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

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
        margin: const EdgeInsets.symmetric(vertical: 2, horizontal: 4),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: color.withValues(alpha: 0.15)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: color.withValues(alpha: 0.8)),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                text,
                style: GoogleFonts.inter(
                  fontSize: 12,
                  color: colorScheme.onSurface.withValues(alpha: 0.7),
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
