import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:simple_cmd/terminal/models/chat_message.dart';
import 'package:simple_cmd/terminal/terminal_provider.dart';
import 'package:simple_cmd/terminal/widgets/rich_message.dart';
import 'package:simple_cmd/terminal/widgets/status_message.dart';
import 'package:simple_cmd/terminal/widgets/tool_call_widget.dart';
import 'package:simple_cmd/terminal/widgets/plan_widget.dart';
import 'package:simple_cmd/terminal/widgets/welcome_screen.dart';

class OutputRenderer extends ConsumerWidget {
  const OutputRenderer({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // ... no change to build ...
    final sessionData = ref.watch(
      terminalProvider.select((s) {
        final active = s.sessions.firstWhere(
          (sess) => sess.id == s.activeSessionId,
        );
        return (
          history: active.history,
          status: active.statusMessage,
          workingDirectory: active.workingDirectory,
        );
      }),
    );

    final history = sessionData.history;
    final statusMessage = sessionData.status;
    final workingDirectory = sessionData.workingDirectory;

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

    // Determine if we need to show a status row at the end
    final showStatus = statusMessage != null;

    // SelectionArea enables drag-to-select across multiple text items
    return SelectionArea(
      child: ListView.builder(
        controller: scrollController,
        padding: const EdgeInsets.all(24),
        itemCount: history.length + (showStatus ? 1 : 0),
        itemBuilder: (context, index) {
          if (index == history.length && showStatus) {
            // Render ephemeral status (Thinking or other)
            if (statusMessage == 'Processing...') {
              return const ThinkingIndicator();
            }
            return Align(
              alignment: Alignment.centerLeft,
              child: EphemeralStatusWidget(
                text: statusMessage,
                type: StatusType.info,
              ),
            );
          }

          final item = history[index];
          return _buildHistoryItem(
            context,
            item,
            index,
            ref,
            history.length,
            workingDirectory,
          );
        },
      ),
    );
  }

  Widget _buildHistoryItem(
    BuildContext context,
    ChatMessage item,
    int index,
    WidgetRef ref,
    int totalLength,
    String? workingDirectory,
  ) {
    if (item is UserMessage) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: MessageBubble(text: item.text, isUser: true),
      );
    }

    if (item is ToolCallMessage) {
      return ToolCallCard(
        toolName: item.toolName,
        status: item.status,
        output: item.output,
      );
    }

    if (item is PlanMessage) {
      return PlanWidget(items: item.items);
    }

    if (item is SystemMessage) {
      return Align(
        alignment: Alignment.centerLeft,
        child: EphemeralStatusWidget(text: item.text, type: item.type),
      );
    }

    if (item is AgentMessage) {
      return RichMessageBubble(
        content: item.text,
        isUser: false,
        agentName: item.agentName,
        timestamp: item.timestamp,
        shouldAnimate: index == totalLength - 1,
        workingDirectory: workingDirectory,
        thinkingDuration: item.thinkingDuration,
      );
    }

    return const SizedBox.shrink();
  }
}
