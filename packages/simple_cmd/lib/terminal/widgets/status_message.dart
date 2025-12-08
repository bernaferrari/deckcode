import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

enum StatusType { info, success, warning, error }

class EphemeralStatusWidget extends StatefulWidget {
  final String text;
  final StatusType type;

  const EphemeralStatusWidget({
    super.key,
    required this.text,
    this.type = StatusType.info,
  });

  @override
  State<EphemeralStatusWidget> createState() => _EphemeralStatusWidgetState();
}

class _EphemeralStatusWidgetState extends State<EphemeralStatusWidget> {
  bool _isHovered = false;
  bool _isExpanded = false;

  @override
  void initState() {
    super.initState();
    // Auto-collapse after 3 seconds unless it's an error
    if (widget.type != StatusType.error) {
      Future.delayed(const Duration(seconds: 3), () {
        if (mounted) setState(() => _isExpanded = false);
      });
      // Start expanded briefly to show update
      _isExpanded = true;
    } else {
      _isExpanded = true;
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    Color color;
    IconData icon;

    switch (widget.type) {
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

    return MouseRegion(
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: GestureDetector(
        onTap: () => setState(() => _isExpanded = !_isExpanded),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeInOut,
          margin: const EdgeInsets.symmetric(vertical: 2),
          padding: EdgeInsets.symmetric(
            horizontal: 12,
            vertical: _isExpanded ? 8 : 4,
          ),
          decoration: BoxDecoration(
            color: _isHovered || _isExpanded
                ? color.withValues(alpha: 0.1)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: _isHovered || _isExpanded
                  ? color.withValues(alpha: 0.3)
                  : Colors.transparent,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: _isExpanded ? 16 : 14,
                color: color.withValues(alpha: _isExpanded ? 1.0 : 0.7),
              ),
              if (_isExpanded) ...[
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    widget.text,
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      color: colorScheme.onSurface.withValues(alpha: 0.8),
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
