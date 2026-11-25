import 'package:flutter/material.dart';
import 'package:simple_cmd/card_mode/permission_slip.dart' show DiffText;
import 'package:simple_cmd/terminal/models/chat_message.dart';

/// Visual widget for displaying tool calls with progress and status
class ToolCallCard extends StatefulWidget {
  final String toolName;
  final ToolCallStatus status;
  final String? output;

  const ToolCallCard({
    super.key,
    required this.toolName,
    required this.status,
    this.output,
  });

  @override
  State<ToolCallCard> createState() => _ToolCallCardState();
}

class _ToolCallCardState extends State<ToolCallCard>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  bool _isExpanded = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );
    _controller.forward();
    _isExpanded = _isDiff;
  }

  bool get _isDiff => DiffText.looksLikeDiff(widget.output ?? '');

  @override
  void didUpdateWidget(ToolCallCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_isDiff && !DiffText.looksLikeDiff(oldWidget.output ?? '')) {
      _isExpanded = true;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isRunning = widget.status == ToolCallStatus.running;
    final isCompleted = widget.status == ToolCallStatus.completed;
    final isFailed = widget.status == ToolCallStatus.failed;

    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 6),
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.9,
        ),
        decoration: BoxDecoration(
          color: colorScheme.surfaceContainer.withValues(alpha: 0.4),
          borderRadius: BorderRadius.circular(5),
          border: Border.all(
            color: colorScheme.outlineVariant.withValues(alpha: 0.15),
          ),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(5),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              // Header Row (Clickable)
              Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: () {
                    if (widget.output != null && widget.output!.isNotEmpty) {
                      setState(() => _isExpanded = !_isExpanded);
                    }
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    child: Row(
                      children: [
                        // Status Icon
                        if (isRunning)
                          SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: colorScheme.primary,
                            ),
                          )
                        else
                          Icon(
                            isCompleted
                                ? Icons.check_circle_outline_rounded
                                : (isFailed
                                      ? Icons.error_outline_rounded
                                      : Icons.circle_outlined),
                            size: 16,
                            color: isFailed
                                ? colorScheme.error
                                : colorScheme.primary.withValues(alpha: 0.8),
                          ),

                        const SizedBox(width: 10),

                        Expanded(
                          child: RichText(
                            text: TextSpan(
                              style: TextStyle(
                                fontFamily: 'PlexSans',
                                fontSize: 13,
                                color: colorScheme.onSurface.withValues(
                                  alpha: 0.8,
                                ),
                              ),
                              children: [
                                TextSpan(
                                  text: widget.toolName,
                                  style: TextStyle(
                                    fontFamily: 'PlexMono',
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                    color: colorScheme.onSurface.withValues(
                                      alpha: 0.95,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),

                        // Status Summary Pill (Ultra Polish)
                        if (!isRunning &&
                            _getSummaryPill(colorScheme) != null) ...[
                          _getSummaryPill(colorScheme)!,
                          const SizedBox(width: 8),
                        ],

                        // Output Indicator / Chevron
                        if (widget.output != null &&
                            widget.output!.isNotEmpty) ...[
                          Icon(
                            _isExpanded
                                ? Icons.keyboard_arrow_down_rounded
                                : Icons.keyboard_arrow_right_rounded,
                            size: 18,
                            color: colorScheme.onSurface.withValues(alpha: 0.4),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),

              // Output / Result Area ... (keep existing)
              if (widget.output != null && widget.output!.isNotEmpty) ...[
                AnimatedCrossFade(
                  firstChild: const SizedBox(width: double.infinity, height: 0),
                  secondChild: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    // ...
                    decoration: BoxDecoration(
                      border: Border(
                        top: BorderSide(
                          color: colorScheme.outlineVariant.withValues(
                            alpha: 0.1,
                          ),
                        ),
                      ),
                      color: Colors.black.withValues(
                        alpha: 0.2,
                      ), // Darker inner block
                    ),
                    child: _isDiff
                        ? DiffText(text: widget.output!.trim(), size: 12)
                        : SelectableText(
                            widget.output!.trim(),
                            style: TextStyle(
                              fontFamily: 'PlexMono',
                              fontSize: 12,
                              height: 1.5,
                              color: colorScheme.onSurface.withValues(
                                alpha: 0.9,
                              ),
                            ),
                          ),
                  ),
                  crossFadeState: _isExpanded
                      ? CrossFadeState.showSecond
                      : CrossFadeState.showFirst,
                  duration: const Duration(milliseconds: 200),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget? _getSummaryPill(ColorScheme colorScheme) {
    final out = widget.output?.trim() ?? '';
    if (out.isEmpty) return null;

    if (_isDiff) {
      final lines = out.split('\n');
      final added = lines.where((l) => l.startsWith('+ ')).length;
      final removed = lines.where((l) => l.startsWith('- ')).length;
      return Text.rich(
        TextSpan(
          children: [
            TextSpan(
              text: '+$added',
              style: const TextStyle(color: Color(0xFF9BD49F)),
            ),
            const TextSpan(text: '  '),
            TextSpan(
              text: '−$removed',
              style: const TextStyle(color: Color(0xFFE8857D)),
            ),
          ],
        ),
        style: const TextStyle(fontFamily: 'PlexMono', fontSize: 11),
      );
    }

    // Test pass cases
    if (out.contains('All tests passed') ||
        out.contains('tests passed') ||
        out.contains('PASSED')) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        decoration: BoxDecoration(
          color: const Color(0xFF10B981).withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(4),
          border: Border.all(
            color: const Color(0xFF10B981).withValues(alpha: 0.38),
          ),
        ),
        child: Text(
          'Passed',
          style: TextStyle(
            fontFamily: 'PlexSans',
            fontSize: 10,
            fontWeight: FontWeight.w600,
            color: const Color(0xFF34D399),
          ),
        ),
      );
    }

    // Success Cases
    if (out.contains('No issues found') ||
        out.contains('0 issues found') ||
        out.contains('Exit code: 0') ||
        out.contains('Build succeeded') ||
        out.contains('Analyzed simple_cmd... No issues found')) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        decoration: BoxDecoration(
          color: Colors.green.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(4),
          border: Border.all(color: Colors.green.withValues(alpha: 0.3)),
        ),
        child: Text(
          'No Issues',
          style: TextStyle(
            fontFamily: 'PlexSans',
            fontSize: 10,
            fontWeight: FontWeight.w600,
            color: Colors.green,
          ),
        ),
      );
    }

    // Special: Lint count
    // "3 issues found"
    final issueMatch = RegExp(r'(\d+) issues? found').firstMatch(out);
    if (issueMatch != null) {
      final count = int.parse(issueMatch.group(1)!);
      if (count > 0) {
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          decoration: BoxDecoration(
            color: Colors.orange.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(4),
            border: Border.all(color: Colors.orange.withValues(alpha: 0.3)),
          ),
          child: Text(
            '$count Issues',
            style: TextStyle(
              fontFamily: 'PlexSans',
              fontSize: 10,
              fontWeight: FontWeight.w600,
              color: Colors.orange,
            ),
          ),
        );
      }
    }

    // Error Cases
    if (out.contains('Error:') || out.contains('Exception:')) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        decoration: BoxDecoration(
          color: Colors.red.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(4),
          border: Border.all(color: Colors.red.withValues(alpha: 0.3)),
        ),
        child: Text(
          'Failed',
          style: TextStyle(
            fontFamily: 'PlexSans',
            fontSize: 10,
            fontWeight: FontWeight.w600,
            color: Colors.red,
          ),
        ),
      );
    }

    return null;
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

    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 8),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
          borderRadius: BorderRadius.circular(5),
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
              style: TextStyle(
                fontFamily: 'PlexSans',
                fontSize: 13,
                color: colorScheme.onSurface.withValues(alpha: 0.6),
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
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

    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.75,
        ),
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: isUser
              ? colorScheme.primaryContainer
              : colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(6),
            topRight: const Radius.circular(6),
            bottomLeft: Radius.circular(isUser ? 16 : 4),
            bottomRight: Radius.circular(isUser ? 4 : 16),
          ),
        ),
        child: Text(
          text,
          style: TextStyle(
            fontFamily: 'PlexSans',
            fontSize: 14,
            height: 1.5,
            color: isUser
                ? colorScheme.onPrimaryContainer
                : colorScheme.onSurface,
          ),
        ),
      ),
    );
  }
}
