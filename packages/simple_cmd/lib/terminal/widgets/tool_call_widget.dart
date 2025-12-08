import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:simple_cmd/terminal/widgets/status_message.dart';

/// Visual widget for displaying tool calls with progress and status
class ToolCallCard extends StatefulWidget {
  final String toolName;
  final String status; // 'running', 'completed', 'failed'
  final String? subtitle;

  const ToolCallCard({
    super.key,
    required this.toolName,
    required this.status,
    this.subtitle,
  });

  @override
  State<ToolCallCard> createState() => _ToolCallCardState();
}

class _ToolCallCardState extends State<ToolCallCard>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );
    _scaleAnimation = Tween<double>(
      begin: 0.8,
      end: 1.0,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.elasticOut));
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isRunning = widget.status == 'running';
    final isCompleted = widget.status == 'completed';
    final isFailed = widget.status == 'failed';

    final statusColor = isCompleted
        ? Colors.green
        : isFailed
        ? Colors.red
        : colorScheme.primary;

    return ScaleTransition(
      scale: _scaleAnimation,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: statusColor.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: statusColor.withValues(alpha: 0.3)),
        ),
        child: Row(
          children: [
            // Status Icon
            _buildStatusIcon(statusColor, isRunning, isCompleted, isFailed),
            const SizedBox(width: 12),

            // Tool Info
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _getDisplayName(widget.toolName),
                    style: GoogleFonts.inter(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: colorScheme.onSurface,
                    ),
                  ),
                  if (widget.subtitle != null || isRunning)
                    const SizedBox(height: 4),
                  if (isRunning)
                    Text(
                      widget.subtitle ?? 'Working...',
                      style: GoogleFonts.inter(
                        fontSize: 11,
                        color: colorScheme.onSurface.withValues(alpha: 0.6),
                      ),
                    ),
                ],
              ),
            ),

            // Progress indicator or checkmark
            if (isRunning)
              SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: statusColor,
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusIcon(
    Color color,
    bool isRunning,
    bool isCompleted,
    bool isFailed,
  ) {
    IconData icon;

    if (isCompleted) {
      icon = Icons.check_circle_rounded;
    } else if (isFailed) {
      icon = Icons.error_rounded;
    } else {
      icon = _getToolIcon(widget.toolName);
    }

    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Icon(icon, size: 16, color: color),
    );
  }

  IconData _getToolIcon(String toolName) {
    final lower = toolName.toLowerCase();
    if (lower.contains('search')) return Icons.search_rounded;
    if (lower.contains('web')) return Icons.language_rounded;
    if (lower.contains('file') || lower.contains('read'))
      return Icons.description_rounded;
    if (lower.contains('write') || lower.contains('edit'))
      return Icons.edit_rounded;
    if (lower.contains('bash') || lower.contains('terminal'))
      return Icons.terminal_rounded;
    if (lower.contains('code')) return Icons.code_rounded;
    return Icons.build_rounded;
  }

  String _getDisplayName(String toolName) {
    // Convert tool_name to friendly format
    final formatted = toolName
        .replaceAll('_', ' ')
        .replaceAll('google', 'Google')
        .replaceAll('web', 'Web')
        .split(' ')
        .map(
          (word) => word.isNotEmpty
              ? '${word[0].toUpperCase()}${word.substring(1)}'
              : '',
        )
        .join(' ');

    return formatted;
  }
}

/// Widget for displaying the typing/thinking indicator
class ThinkingIndicator extends StatefulWidget {
  const ThinkingIndicator({super.key});

  @override
  State<ThinkingIndicator> createState() => _ThinkingIndicatorState();
}

class _ThinkingIndicatorState extends State<ThinkingIndicator>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 8),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildDot(0),
          const SizedBox(width: 4),
          _buildDot(0.2),
          const SizedBox(width: 4),
          _buildDot(0.4),
          const SizedBox(width: 10),
          Text(
            'Thinking',
            style: GoogleFonts.inter(
              fontSize: 13,
              color: colorScheme.onSurface.withValues(alpha: 0.6),
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDot(double delay) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        final progress = (_controller.value - delay) % 1.0;
        final bounce = progress < 0.5
            ? Curves.easeOut.transform(progress * 2)
            : Curves.easeIn.transform(1 - (progress - 0.5) * 2);

        return Transform.translate(
          offset: Offset(0, -3 * bounce),
          child: Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(
              color: Theme.of(
                context,
              ).colorScheme.primary.withValues(alpha: 0.5 + 0.5 * bounce),
              shape: BoxShape.circle,
            ),
          ),
        );
      },
    );
  }
}

/// Message bubble for agent responses
class MessageBubble extends StatelessWidget {
  final String text;
  final bool isUser;

  const MessageBubble({super.key, required this.text, this.isUser = false});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 4),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isUser
            ? colorScheme.primaryContainer
            : colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.only(
          topLeft: const Radius.circular(16),
          topRight: const Radius.circular(16),
          bottomLeft: Radius.circular(isUser ? 16 : 4),
          bottomRight: Radius.circular(isUser ? 4 : 16),
        ),
      ),
      child: Text(
        text,
        style: GoogleFonts.inter(
          fontSize: 14,
          height: 1.5,
          color: isUser
              ? colorScheme.onPrimaryContainer
              : colorScheme.onSurface,
        ),
      ),
    );
  }
}

/// Status message (connecting, errors, etc.)
class StatusMessage extends StatelessWidget {
  final String text;
  final StatusType type;

  const StatusMessage({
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

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Icon(icon, size: 14, color: color.withValues(alpha: 0.8)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: GoogleFonts.inter(
                fontSize: 12,
                color: colorScheme.onSurface.withValues(alpha: 0.6),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
