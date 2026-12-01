import 'dart:io';
import 'package:deckcode/theme/deck_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:deckcode/terminal/models/chat_message.dart';
import 'package:deckcode/terminal/terminal_provider.dart';
import 'package:deckcode/terminal/widgets/rich_message.dart';
import 'package:deckcode/terminal/widgets/status_message.dart';
import 'package:deckcode/terminal/widgets/tool_call_widget.dart';
import 'package:deckcode/terminal/widgets/plan_widget.dart';
import 'package:deckcode/terminal/widgets/thought_block.dart';
import 'package:deckcode/terminal/widgets/welcome_screen.dart';
import 'package:deckcode/card_mode/card_mode_provider.dart';
import 'package:deckcode/card_mode/card_mode_screen.dart';
import 'package:deckcode/card_mode/permission_slip.dart';
import 'package:deckcode/card_mode/suggestion_provider.dart';
import 'package:deckcode/card_mode/suggestion_tray.dart';
import 'package:deckcode/card_mode/queue_builder.dart';

class OutputRenderer extends ConsumerStatefulWidget {
  const OutputRenderer({super.key});

  @override
  ConsumerState<OutputRenderer> createState() => _OutputRendererState();
}

class _OutputRendererState extends ConsumerState<OutputRenderer> {
  int _lastHistoryLength = 0;
  String? _lastUserPrompt;

  @override
  Widget build(BuildContext context) {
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

    // Track user messages and generate suggestions when agent responds
    _trackMessagesForSuggestions(history);

    // Show welcome screen or card mode when no conversation has started
    if (history.isEmpty) {
      final isCardMode = ref.watch(cardModeProvider);
      if (isCardMode) {
        return CardModeScreen(
          onExitCardMode: () => ref.read(cardModeProvider.notifier).disable(),
        );
      }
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
    final isWorking = statusMessage != null;
    final showStatus = isWorking && history.lastOrNull is! ThoughtMessage;
    final suggestionState = ref.watch(cardSuggestionsProvider);
    final showSuggestions =
        suggestionState.suggestions.isNotEmpty && !showStatus;

    // SelectionArea enables drag-to-select across multiple text items
    return Column(
      children: [
        Expanded(
          child: SelectionArea(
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
                  isWorking: isWorking,
                );
              },
            ),
          ),
        ),

        // Suggestion tray appears after agent responds
        if (showSuggestions)
          SuggestionTray(
            onCardSelected: (card) async {
              // Clear suggestions and submit the card's prompt
              ref.read(cardSuggestionsProvider.notifier).clear();
              await ref
                  .read(terminalProvider.notifier)
                  .submitCommand(card.prompt);
            },
            onOpenQueue: () {
              showQueueBuilder(
                context,
                onExecuteCard: (card) async {
                  await ref
                      .read(terminalProvider.notifier)
                      .submitCommand(card.prompt);
                },
              );
            },
          ),
      ],
    );
  }

  /// Track messages and trigger suggestion generation when agent responds
  void _trackMessagesForSuggestions(List<ChatMessage> history) {
    if (history.length != _lastHistoryLength) {
      // Find the last user message
      for (int i = history.length - 1; i >= 0; i--) {
        if (history[i] is UserMessage) {
          _lastUserPrompt = (history[i] as UserMessage).text;
          break;
        }
      }

      // If the last message is an agent message and we have a user prompt,
      // generate suggestions
      if (history.isNotEmpty &&
          history.last is AgentMessage &&
          _lastUserPrompt != null &&
          history.length > _lastHistoryLength) {
        final agentMessage = history.last as AgentMessage;

        // Only generate suggestions if agent is done (not thinking)
        if (!agentMessage.isThinking && agentMessage.text.isNotEmpty) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            ref
                .read(cardSuggestionsProvider.notifier)
                .generateSuggestions(
                  userPrompt: _lastUserPrompt!,
                  agentResponse: agentMessage.text,
                );
          });
        }
      }

      _lastHistoryLength = history.length;
    }
  }

  Widget _buildHistoryItem(
    BuildContext context,
    ChatMessage item,
    int index,
    WidgetRef ref,
    int totalLength,
    String? workingDirectory, {
    required bool isWorking,
  }) {
    if (item is UserMessage) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            MessageBubble(text: item.text, isUser: true),
            if (item.imagePaths.isNotEmpty) ...[
              const SizedBox(height: 8),
              Wrap(
                alignment: WrapAlignment.end,
                spacing: 8,
                runSpacing: 8,
                children: item.imagePaths.map((path) {
                  return ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: Image.file(
                      File(path),
                      width: 120,
                      height: 120,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) {
                        return Container(
                          width: 120,
                          height: 120,
                          color: Theme.of(context).colorScheme.surfaceContainer,
                          child: DeckIcon(
                            DeckGlyph.image,
                            size: 18,
                            color: Theme.of(
                              context,
                            ).colorScheme.onSurfaceVariant,
                          ),
                        );
                      },
                    ),
                  );
                }).toList(),
              ),
            ],
          ],
        ),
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

    if (item is ThoughtMessage) {
      return ThoughtBlock(
        key: ValueKey(item.id),
        thought: item,
        live: isWorking && index == totalLength - 1,
      );
    }

    if (item is PermissionMessage) {
      return PermissionSlip(
        key: ValueKey(item.id),
        message: item,
        onAnswer: (optionId) => ref
            .read(terminalProvider.notifier)
            .resolvePermission(item.id, optionId),
      );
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
