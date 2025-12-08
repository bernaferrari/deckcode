import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:simple_cmd/terminal/terminal_provider.dart';
import 'package:simple_cmd/terminal/widgets/rich_message.dart';
import 'package:simple_cmd/terminal/widgets/status_message.dart';
import 'package:simple_cmd/terminal/widgets/tool_call_widget.dart';
import 'package:simple_cmd/terminal/widgets/welcome_screen.dart';

class OutputRenderer extends ConsumerWidget {
  const OutputRenderer({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Select the active history efficiently
    final history = ref.watch(
      terminalProvider.select((s) {
        final active = s.sessions.firstWhere(
          (sess) => sess.id == s.activeSessionId,
        );
        return active.history;
      }),
    );

    // Show welcome screen when no conversation has started
    if (history.isEmpty) {
      return const WelcomeScreen();
    }

    final ScrollController scrollController = ScrollController();

    // Auto-scroll with smooth animation
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (scrollController.hasClients) {
        scrollController.animateTo(
          scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
        );
      }
    });

    // SelectionArea enables drag-to-select across multiple text items
    return SelectionArea(
      child: ListView.builder(
        controller: scrollController,
        padding: const EdgeInsets.all(24),
        itemCount: history.length,
        itemBuilder: (context, index) {
          final item = history[index];
          return _buildHistoryItem(context, item, index, ref);
        },
      ),
    );
  }

  Widget _buildHistoryItem(
    BuildContext context,
    String item,
    int index,
    WidgetRef ref,
  ) {
    final colorScheme = Theme.of(context).colorScheme;

    // User command
    if (item.startsWith('>')) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: MessageBubble(text: item.substring(2).trim(), isUser: true),
      );
    }

    // Tool call running (🔧 ... (running))
    if (item.startsWith('🔧') && item.contains('(running)')) {
      final toolName = item
          .replaceFirst('🔧', '')
          .replaceAll('(running)', '')
          .trim();
      return ToolCallCard(
        toolName: toolName,
        status: 'running',
        subtitle: 'Working...',
      );
    }

    // Tool call completed (🔧 ...: completed)
    if (item.startsWith('🔧') && item.contains('completed')) {
      final parts = item.replaceFirst('🔧', '').split(':');
      final toolName = parts.first.trim();
      return ToolCallCard(toolName: toolName, status: 'completed');
    }

    // Tool call failed
    if (item.startsWith('🔧') && item.contains('failed')) {
      final parts = item.replaceFirst('🔧', '').split(':');
      final toolName = parts.first.trim();
      return ToolCallCard(toolName: toolName, status: 'failed');
    }

    // Processing indicator
    if (item.contains('⏳ Processing')) {
      return const ThinkingIndicator();
    }

    // ... (inside buildHistoryItem)

    // Error message
    if (item.startsWith('❌')) {
      return Align(
        alignment: Alignment.centerLeft,
        child: EphemeralStatusWidget(
          text: item.replaceFirst('❌', '').trim(),
          type: StatusType.error,
        ),
      );
    }

    // Success message
    if (item.startsWith('✅')) {
      return Align(
        alignment: Alignment.centerLeft,
        child: EphemeralStatusWidget(
          text: item.replaceFirst('✅', '').trim(),
          type: StatusType.success,
        ),
      );
    }

    // Warning/reconnecting
    if (item.startsWith('🔄') || item.startsWith('⚠️')) {
      return Align(
        alignment: Alignment.centerLeft,
        child: EphemeralStatusWidget(
          text: item.replaceFirst(RegExp(r'^[🔄⚠️]\s*'), ''),
          type: StatusType.warning,
        ),
      );
    }

    // Info/config messages
    if (item.startsWith('ℹ️') ||
        item.startsWith('⚙️') ||
        item.startsWith('⏳')) {
      return Align(
        alignment: Alignment.centerLeft,
        child: EphemeralStatusWidget(
          text: item.replaceFirst(RegExp(r'^[ℹ️⚙️⏳]\s*'), ''),
          type: StatusType.info,
        ),
      );
    }

    // Thought/reasoning
    if (item.startsWith('💭')) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: colorScheme.outlineVariant.withValues(alpha: 0.3),
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                Icons.psychology_rounded,
                size: 16,
                color: colorScheme.primary,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  item.replaceFirst('💭', '').trim(),
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    fontStyle: FontStyle.italic,
                    color: colorScheme.onSurface.withValues(alpha: 0.7),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    // Regular agent message - use RichMessageBubble with markdown
    return RichMessageBubble(
      content: item,
      isUser: false,
      timestamp: DateTime.now(),
      shouldAnimate:
          index ==
          ref
                  .read(terminalProvider)
                  .sessions
                  .firstWhere(
                    (s) => s.id == ref.read(terminalProvider).activeSessionId,
                  )
                  .history
                  .length -
              1,
    );
  }
}
